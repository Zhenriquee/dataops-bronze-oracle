"""Estratégia Dimensional: extração completa controlada com histórico append-only."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from include.strategies.base import ExtractionStrategy


class DimensionalStrategy(ExtractionStrategy):
    """Extrai cadastros/referências em lotes preservando foto histórica na Bronze."""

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
        origem = config["origem"]
        destino = config["destino"]

        sistema = origem["sistema"].strip().upper()
        schema_origem = origem["schema"].strip().upper()
        tabela_origem = origem["tabela"].strip().upper()
        tabela_destino = destino["tabela"].strip().upper()

        colunas = ", ".join(c.strip().upper() for c in config["colunas"])
        select_sql = f"SELECT {colunas} FROM {schema_origem}.{tabela_origem}"

        batch_size = int(config.get("batch_size", 10000))
        include_row_hash = bool(config.get("incluir_row_hash", True))

        total_rows, batches = self.execute_stream_insert(
            src_conn=src_conn,
            dst_conn=dst_conn,
            select_sql=select_sql,
            bind_params={},
            sistema_origem=sistema,
            schema_destino=schema_destino,
            tabela_destino=tabela_destino,
            batch_id=batch_id,
            batch_size=batch_size,
            include_row_hash=include_row_hash,
        )

        return {
            "id": config["id"],
            "tipo_carga": "dimensional",
            "destino": f"{schema_destino}.{tabela_destino}",
            "batch_id": batch_id,
            "rows": total_rows,
            "batches": batches,
        }
