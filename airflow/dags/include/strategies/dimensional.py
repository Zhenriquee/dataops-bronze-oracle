"""Estratégia Dimensional: Upsert idempotente (MERGE INTO) com detecção de alteração."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from include.strategies.base import ExtractionStrategy


class DimensionalStrategy(ExtractionStrategy):
    """Extrai cadastros/referências via staging em lote e MERGE INTO set-based na PK."""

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
        pk_cols = [c.strip().upper() for c in (config.get("primary_key") or config.get("chave_primaria") or [])]
        if not pk_cols:
            raise ValueError(f"Extração dimensional '{config['id']}' requer 'primary_key'.")

        origem = config["origem"]
        destino = config["destino"]

        sistema = origem["sistema"].strip().upper()
        schema_origem = origem["schema"].strip().upper()
        tabela_origem = origem["tabela"].strip().upper()
        tabela_destino = destino["tabela"].strip().upper()

        colunas = ", ".join(c.strip().upper() for c in config["colunas"])
        select_sql = f"SELECT {colunas} FROM {schema_origem}.{tabela_origem}"
        batch_size = int(config.get("batch_size", 10000))

        rows_read, rows_affected, batches = self.execute_stream_merge(
            src_conn=src_conn,
            dst_conn=dst_conn,
            select_sql=select_sql,
            bind_params=None,
            sistema_origem=sistema,
            schema_destino=schema_destino,
            tabela_destino=tabela_destino,
            pk_cols=pk_cols,
            batch_size=batch_size,
        )

        return {
            "id": config["id"],
            "tipo_carga": "dimensional",
            "destino": f"{schema_destino}.{tabela_destino}",
            "rows_read": rows_read,
            "rows_affected": rows_affected,
            "batches": batches,
        }
