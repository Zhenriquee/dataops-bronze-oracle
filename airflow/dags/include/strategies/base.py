"""Classe base e utilitários compartilhados para estratégias de extração Oracle -> DBCAU."""

from __future__ import annotations

import gc
import hashlib
import re
from abc import ABC, abstractmethod
from datetime import datetime
from typing import Any

import oracledb

_ALLOWED_START_PATTERN = re.compile(r"^\s*(SELECT|WITH)\b", re.IGNORECASE)
_FORBIDDEN_SQL_PATTERN = re.compile(
    r"\b(INSERT|UPDATE|DELETE|TRUNCATE|DROP|ALTER|MERGE|CREATE|GRANT|REVOKE)\b",
    re.IGNORECASE,
)


def validate_readonly_sql(sql_text: str) -> str:
    """Garante que a consulta na origem seja estritamente SELECT ou WITH."""
    cleaned = re.sub(r"^\s*(--[^\n]*\n|/\*.*?\*/\s*)*", "", sql_text, flags=re.DOTALL).strip().rstrip(";")
    if not _ALLOWED_START_PATTERN.match(cleaned):
        raise ValueError("Bloqueio de segurança: apenas SELECT ou WITH são permitidos na origem.")
    if _FORBIDDEN_SQL_PATTERN.search(cleaned):
        raise ValueError("Bloqueio de segurança: comando de escrita/DDL detectado na origem.")
    return cleaned


def compute_row_hash(row: tuple[Any, ...]) -> str:
    """Gera hash SHA-256 determinístico para rastreabilidade da linha extraída."""
    normalized = "|".join("" if val is None else str(val) for val in row)
    return hashlib.sha256(normalized.encode("utf-8")).hexdigest()


def oracle_ddl_type(desc: Any) -> str:
    """Mapeia tipo da coluna do cursor oracledb para DDL Oracle na Bronze."""
    col_type = getattr(desc, "type", None)
    if col_type == oracledb.DB_TYPE_NUMBER:
        precision = getattr(desc, "precision", None)
        scale = getattr(desc, "scale", None)
        if precision and scale is not None and scale >= 0:
            return f"NUMBER({precision},{scale})"
        if precision:
            return f"NUMBER({precision})"
        return "NUMBER"
    if col_type == oracledb.DB_TYPE_DATE:
        return "DATE"
    if col_type in (oracledb.DB_TYPE_TIMESTAMP, oracledb.DB_TYPE_TIMESTAMP_TZ, oracledb.DB_TYPE_TIMESTAMP_LTZ):
        return "TIMESTAMP"
    if col_type in (oracledb.DB_TYPE_CLOB, oracledb.DB_TYPE_NCLOB):
        return "CLOB"
    size = getattr(desc, "internal_size", None) or getattr(desc, "display_size", None) or 4000
    size = max(1, min(int(size), 4000))
    return f"VARCHAR2({size})"


def ensure_bronze_table(
    dest_cur: Any,
    schema: str,
    table: str,
    description: Any,
    include_row_hash: bool = False,
) -> None:
    """Cria a tabela destino na Bronze se não existir e garante colunas de controle."""
    cols_ddl = [f"{d.name.upper()} {oracle_ddl_type(d)}" for d in description]
    cols_ddl.append("CARREGADO_EM TIMESTAMP NOT NULL")
    cols_ddl.append("SISTEMA_ORIGEM VARCHAR2(20) NOT NULL")
    cols_ddl.append("BATCH_ID VARCHAR2(128) NOT NULL")
    if include_row_hash:
        cols_ddl.append("ROW_HASH VARCHAR2(64)")

    ddl = f"CREATE TABLE {schema}.{table} ({', '.join(cols_ddl)})"
    try:
        dest_cur.execute(ddl)
        return
    except oracledb.DatabaseError as exc:
        (err_obj,) = exc.args
        if err_obj.code != 955:  # ORA-00955: tabela já existe
            raise

    extra_cols = [("BATCH_ID", "VARCHAR2(128) DEFAULT 'LEGACY'")]
    if include_row_hash:
        extra_cols.append(("ROW_HASH", "VARCHAR2(64)"))

    for col_name, col_type in extra_cols:
        try:
            dest_cur.execute(f"ALTER TABLE {schema}.{table} ADD ({col_name} {col_type})")
        except oracledb.DatabaseError as exc:
            (err_obj,) = exc.args
            if err_obj.code != 1430:  # ORA-01430: coluna já existe
                raise


class ExtractionStrategy(ABC):
    """Interface base para estratégias de extração da camada Bronze."""

    @abstractmethod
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
        """Executa a extração da origem para o destino DBCAU."""

    def execute_stream_insert(
        self,
        src_conn: Any,
        dst_conn: Any,
        select_sql: str,
        bind_params: dict[str, Any],
        sistema_origem: str,
        schema_destino: str,
        tabela_destino: str,
        batch_id: str,
        batch_size: int,
        include_row_hash: bool,
    ) -> tuple[int, int]:
        """Executa SELECT READ ONLY em lotes (fetchmany) e insere append-only (executemany)."""
        validated_sql = validate_readonly_sql(select_sql)
        total_rows = 0
        batches = 0

        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = batch_size
            src_cur.execute(validated_sql, bind_params)

            ensure_bronze_table(
                dst_cur,
                schema_destino,
                tabela_destino,
                src_cur.description,
                include_row_hash=include_row_hash,
            )

            col_names = [d.name.upper() for d in src_cur.description]
            placeholders = ", ".join(f":{i + 1}" for i in range(len(col_names)))
            idx_sys = len(col_names) + 1
            idx_batch = len(col_names) + 2

            extra_cols_sql = "CARREGADO_EM, SISTEMA_ORIGEM, BATCH_ID"
            extra_vals_sql = f"SYSTIMESTAMP, :{idx_sys}, :{idx_batch}"
            if include_row_hash:
                idx_hash = len(col_names) + 3
                extra_cols_sql += ", ROW_HASH"
                extra_vals_sql += f", :{idx_hash}"

            insert_sql = (
                f"INSERT INTO {schema_destino}.{tabela_destino} "
                f"({', '.join(col_names)}, {extra_cols_sql}) "
                f"VALUES ({placeholders}, {extra_vals_sql})"
            )

            while True:
                rows = src_cur.fetchmany(batch_size)
                if not rows:
                    break

                if include_row_hash:
                    payload = [(*row, sistema_origem, batch_id, compute_row_hash(row)) for row in rows]
                else:
                    payload = [(*row, sistema_origem, batch_id) for row in rows]

                dst_cur.executemany(insert_sql, payload)
                dst_conn.commit()

                total_rows += len(payload)
                batches += 1

                del rows, payload
                gc.collect()

        return total_rows, batches
