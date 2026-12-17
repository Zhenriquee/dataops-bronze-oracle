"""Estratégia Dimensional: Upsert idempotente (MERGE INTO) com detecção de alteração."""

from __future__ import annotations

import gc
from datetime import datetime
from typing import Any

import oracledb

from include.strategies.base import (
    ExtractionStrategy,
    build_input_sizes,
    build_oracle_merge_sql,
    ensure_bronze_table,
    oracle_ddl_type,
    validate_readonly_sql,
)


def _drop_table_if_exists(dest_cur: Any, schema: str, table: str) -> None:
    """Remove tabela temporária de staging ignorando ORA-00942 caso não exista."""
    try:
        dest_cur.execute(f"DROP TABLE {schema}.{table} PURGE")
    except oracledb.DatabaseError as exc:
        (err_obj,) = exc.args
        if err_obj.code != 942:
            raise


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
        stg_table = f"STG_{tabela_destino[:26]}"

        colunas = ", ".join(c.strip().upper() for c in config["colunas"])
        select_sql = validate_readonly_sql(f"SELECT {colunas} FROM {schema_origem}.{tabela_origem}")
        batch_size = int(config.get("batch_size", 10000))

        rows_read = 0
        rows_affected = 0
        batches = 0

        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = batch_size
            src_cur.execute(select_sql)

            ensure_bronze_table(dst_cur, schema_destino, tabela_destino, src_cur.description, pk_cols=pk_cols)

            col_names = [d.name.upper() for d in src_cur.description]
            stg_cols_ddl = ", ".join(f"{d.name.upper()} {oracle_ddl_type(d)}" for d in src_cur.description)
            input_sizes = build_input_sizes(src_cur.description, include_sistema=False)
            lob_cols = {
                d.name.upper()
                for d in src_cur.description
                if getattr(d, "type", None) in (oracledb.DB_TYPE_CLOB, oracledb.DB_TYPE_NCLOB, oracledb.DB_TYPE_BLOB)
            }

            placeholders = ", ".join(f":{i + 1}" for i in range(len(col_names)))
            insert_stg_sql = (
                f"INSERT INTO {schema_destino}.{stg_table} ({', '.join(col_names)}) "
                f"VALUES ({placeholders})"
            )
            merge_sql = build_oracle_merge_sql(
                schema=schema_destino,
                table=tabela_destino,
                col_names=col_names,
                pk_cols=pk_cols,
                lob_cols=lob_cols,
                source_table=stg_table,
            )

            _drop_table_if_exists(dst_cur, schema_destino, stg_table)
            dst_cur.execute(f"CREATE TABLE {schema_destino}.{stg_table} ({stg_cols_ddl})")
            try:
                while True:
                    rows = src_cur.fetchmany(batch_size)
                    if not rows:
                        break

                    rows_read += len(rows)
                    if input_sizes:
                        dst_cur.setinputsizes(*input_sizes)
                    dst_cur.executemany(insert_stg_sql, rows)
                    dst_conn.commit()
                    batches += 1

                    del rows
                    gc.collect()

                if rows_read > 0:
                    dst_cur.execute(merge_sql, {"sistema_origem": sistema})
                    rows_affected = max(int(dst_cur.rowcount or 0), 0)
                    dst_conn.commit()
            finally:
                _drop_table_if_exists(dst_cur, schema_destino, stg_table)

        return {
            "id": config["id"],
            "tipo_carga": "dimensional",
            "destino": f"{schema_destino}.{tabela_destino}",
            "rows_read": rows_read,
            "rows_affected": rows_affected,
            "batches": batches,
        }
