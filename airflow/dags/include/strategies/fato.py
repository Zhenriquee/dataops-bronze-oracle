"""Estratégia Fato: extração incremental com lookback e fatiamento por janelas de data."""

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
        include_row_hash = bool(config.get("incluir_row_hash", False))

        dt_start_naive = data_interval_start.replace(tzinfo=None)
        dt_end_naive = data_interval_end.replace(tzinfo=None)
        if dt_end_naive <= dt_start_naive:
            dt_end_naive = dt_start_naive + timedelta(days=1)

        effective_start = dt_start_naive - timedelta(days=lookback_dias, hours=lookback_horas)
        sub_windows = build_time_windows(effective_start, dt_end_naive, chunk_days=chunk_days)

        colunas = ", ".join(c.strip().upper() for c in config["colunas"])
        select_sql = (
            f"SELECT {colunas} FROM {schema_origem}.{tabela_origem} "
            f"WHERE {col_dt} >= :dt_inicio AND {col_dt} < :dt_fim"
        )

        total_rows = 0
        total_batches = 0

        for sub_start, sub_end in sub_windows:
            rows_chunk, batches_chunk = self.execute_stream_insert(
                src_conn=src_conn,
                dst_conn=dst_conn,
                select_sql=select_sql,
                bind_params={"dt_inicio": sub_start, "dt_fim": sub_end},
                sistema_origem=sistema,
                schema_destino=schema_destino,
                tabela_destino=tabela_destino,
                batch_id=batch_id,
                batch_size=batch_size,
                include_row_hash=include_row_hash,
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
            "batches": total_batches,
        }
