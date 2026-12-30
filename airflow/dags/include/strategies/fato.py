"""Estratégia Fato: extração incremental com lookback, fatiamento (DATE/YYYYMM) e MERGE/DELETE+INSERT."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import Any

from include.strategies.base import ExtractionStrategy


def build_time_windows(
    window_start: datetime,
    window_end: datetime,
    chunk_days: int = 1,
) -> list[tuple[datetime, datetime]]:
    """Fatia o intervalo [window_start, window_end) em sub-janelas para evitar sobrecarga."""
    if chunk_days <= 0:
        raise ValueError("janela_chunk_dias deve ser maior que zero.")
    if window_end <= window_start:
        return []

    windows: list[tuple[datetime, datetime]] = []
    cursor = window_start
    delta = timedelta(days=chunk_days)

    while cursor < window_end:
        next_cursor = min(cursor + delta, window_end)
        windows.append((cursor, next_cursor))
        cursor = next_cursor

    return windows


def build_month_windows(window_start: datetime, window_end: datetime) -> list[tuple[str, str]]:
    """Fatia o intervalo em competências mensais exatas ('YYYYMM', 'YYYYMM_prox')."""
    if window_end <= window_start:
        return []

    windows: list[tuple[str, str]] = []
    year, month = window_start.year, window_start.month
    end_ym = window_end.strftime("%Y%m")

    while True:
        cur_ym = f"{year:04d}{month:02d}"
        if month == 12:
            nxt_year, nxt_month = year + 1, 1
        else:
            nxt_year, nxt_month = year, month + 1
        nxt_ym = f"{nxt_year:04d}{nxt_month:02d}"
        windows.append((cur_ym, nxt_ym))
        if cur_ym >= end_ym:
            break
        year, month = nxt_year, nxt_month

    return windows


class FatoStrategy(ExtractionStrategy):
    """Extrai tabelas transacionais de alto volume via watermark, lookback e chunking."""

    def extract(
        self,
        src_conn: Any,
        dst_conn: Any,
        config: dict[str, Any],
        schema_destino: str,
        batch_id: str,
        data_interval_start: datetime | None = None,
        data_interval_end: datetime | None = None,
    ) -> dict[str, Any]:
        coluna_incremental = config.get("coluna_incremental")
        if not coluna_incremental:
            raise ValueError(f"Extração fato '{config['id']}' requer 'coluna_incremental'.")

        if data_interval_start is None or data_interval_end is None:
            raise ValueError("Estratégia fato requer data_interval_start e data_interval_end.")

        origem = config["origem"]
        destino = config["destino"]

        sistema = origem["sistema"].strip().upper()
        schema_origem = origem["schema"].strip().upper()
        tabela_origem = origem["tabela"].strip().upper()
        tabela_destino = destino["tabela"].strip().upper()
        col_dt = coluna_incremental.strip().upper()

        lookback_dias = int(config.get("lookback_dias", 3))
        lookback_horas = int(config.get("lookback_horas", 0))
        chunk_days = int(config.get("janela_chunk_dias", 1))
        batch_size = int(config.get("batch_size", 10000))
        pk_cols = [c.strip().upper() for c in (config.get("primary_key") or [])]
        formato_janela = str(config.get("formato_janela", "date")).strip().lower()
        estrategia_escrita = str(config.get("estrategia_escrita", "auto")).strip().lower()

        dt_start_naive = data_interval_start.replace(tzinfo=None)
        dt_end_naive = data_interval_end.replace(tzinfo=None)
        if dt_end_naive <= dt_start_naive:
            dt_end_naive = dt_start_naive + timedelta(days=1)

        effective_start = dt_start_naive - timedelta(days=lookback_dias, hours=lookback_horas)
        data_inicio_carga = config.get("data_inicio_carga")
        if data_inicio_carga:
            floor_dt = datetime.fromisoformat(str(data_inicio_carga)).replace(tzinfo=None)
            effective_start = max(effective_start, floor_dt)

        if formato_janela == "yyyymm":
            sub_windows: list[tuple[Any, Any]] = build_month_windows(effective_start, dt_end_naive)
        else:
            sub_windows = build_time_windows(effective_start, dt_end_naive, chunk_days=chunk_days)

        filtro_janela = config.get("filtro_janela_sql")
        if filtro_janela:
            colunas = ", ".join(f"T.{c.strip().upper()}" for c in config["colunas"])
            select_sql = f"SELECT {colunas} FROM {schema_origem}.{tabela_origem} T WHERE {filtro_janela}"
        else:
            colunas = ", ".join(c.strip().upper() for c in config["colunas"])
            select_sql = (
                f"SELECT {colunas} FROM {schema_origem}.{tabela_origem} "
                f"WHERE {col_dt} >= :dt_inicio AND {col_dt} < :dt_fim"
            )

        total_rows = 0
        total_affected = 0
        total_batches = 0

        for idx, (sub_start, sub_end) in enumerate(sub_windows):
            bind_params = {"dt_inicio": sub_start, "dt_fim": sub_end}
            ensure_tbl = idx == 0
            if estrategia_escrita == "delete_insert_janela":
                rows_chunk, batches_chunk = self.execute_stream_delete_insert(
                    src_conn=src_conn,
                    dst_conn=dst_conn,
                    select_sql=select_sql,
                    bind_params=bind_params,
                    delete_col=col_dt,
                    sistema_origem=sistema,
                    schema_destino=schema_destino,
                    tabela_destino=tabela_destino,
                    batch_size=batch_size,
                    ensure_table=ensure_tbl,
                )
            elif estrategia_escrita == "merge" or (estrategia_escrita == "auto" and pk_cols):
                rows_chunk, affected_chunk, batches_chunk = self.execute_stream_merge(
                    src_conn=src_conn,
                    dst_conn=dst_conn,
                    select_sql=select_sql,
                    bind_params=bind_params,
                    sistema_origem=sistema,
                    schema_destino=schema_destino,
                    tabela_destino=tabela_destino,
                    pk_cols=pk_cols,
                    batch_size=batch_size,
                    ensure_table=ensure_tbl,
                )
                total_affected += affected_chunk
            else:
                rows_chunk, batches_chunk = self.execute_stream_insert(
                    src_conn=src_conn,
                    dst_conn=dst_conn,
                    select_sql=select_sql,
                    bind_params=bind_params,
                    sistema_origem=sistema,
                    schema_destino=schema_destino,
                    tabela_destino=tabela_destino,
                    batch_size=batch_size,
                    ensure_table=ensure_tbl,
                )
            total_rows += rows_chunk
            total_batches += batches_chunk

        return {
            "id": config["id"],
            "tipo_carga": "fato",
            "destino": f"{schema_destino}.{tabela_destino}",
            "batch_id": batch_id,
            "windows": len(sub_windows),
            "rows": total_rows,
            "rows_affected": total_affected,
            "batches": total_batches,
        }
