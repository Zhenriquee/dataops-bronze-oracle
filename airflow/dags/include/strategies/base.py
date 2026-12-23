"""Classe base e utilitários compartilhados para estratégias de extração Oracle -> DBCAU."""

from __future__ import annotations

import gc
import os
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
    if col_type == oracledb.DB_TYPE_BLOB:
        return "BLOB"
    size = getattr(desc, "internal_size", None) or getattr(desc, "display_size", None) or 4000
    size = max(1, min(int(size), 4000))
    return f"VARCHAR2({size})"


def build_input_sizes(description: Any, include_sistema: bool = True) -> list[Any]:
    """Retorna tipos Oracle para cursor.setinputsizes, evitando DPY-3013 com lotes contendo NULL."""
    sizes = [getattr(d, "type", None) for d in description]
    if not sizes or any(t is None for t in sizes):
        return []
    return [*sizes, oracledb.DB_TYPE_VARCHAR] if include_sistema else sizes


def _ensure_pk_index(
    dest_cur: Any,
    schema: str,
    table: str,
    pk_cols: list[str],
    *,
    unique: bool = True,
    suffix: str = "PK",
) -> None:
    """Garante índice na tabela destino para evitar Full Table Scan no MERGE/DELETE."""
    idx_name = f"IX_{table[:22]}_{suffix}"
    pk_list = ", ".join(c.strip().upper() for c in pk_cols)
    attempts = ("UNIQUE ", "") if unique else ("",)
    for unique_kw in attempts:
        try:
            dest_cur.execute(f"CREATE {unique_kw}INDEX {schema}.{idx_name} ON {schema}.{table} ({pk_list})")
            return
        except oracledb.DatabaseError as exc:
            (err_obj,) = exc.args
            if err_obj.code in (955, 1408):  # já existe ou colunas já indexadas
                return
            if err_obj.code == 1452 and unique_kw:  # duplicados pré-existentes: tenta índice não-único
                continue
            raise


def _grant_select_to_prata(dest_cur: Any, schema: str, table: str) -> None:
    """Concede SELECT automático na tabela Bronze para a conta LAKE_PRATA."""
    prata_user = os.getenv("LAKE_PRATA_USER", "").strip().upper()
    if not prata_user or prata_user == schema.strip().upper():
        return
    try:
        dest_cur.execute(f"GRANT SELECT ON {schema}.{table} TO {prata_user}")
    except oracledb.DatabaseError as exc:
        (err_obj,) = exc.args
        if err_obj.code not in (1917, 1749):  # usuário inexistente ou grant para si mesmo
            raise


def ensure_bronze_table(
    dest_cur: Any,
    schema: str,
    table: str,
    description: Any,
    pk_cols: list[str] | None = None,
) -> list[str]:
    """Cria a tabela na Bronze, evolui schema via ALTER TABLE e garante índice na PK."""
    source_cols = [(d.name.upper(), oracle_ddl_type(d)) for d in description]
    cols_ddl = [f"{name} {dtype}" for name, dtype in source_cols]
    cols_ddl.append("CARREGADO_EM TIMESTAMP NOT NULL")
    cols_ddl.append("SISTEMA_ORIGEM VARCHAR2(20) NOT NULL")

    ddl = f"CREATE TABLE {schema}.{table} ({', '.join(cols_ddl)})"
    added_cols: list[str] = []
    try:
        dest_cur.execute(ddl)
    except oracledb.DatabaseError as exc:
        (err_obj,) = exc.args
        if err_obj.code != 955:  # ORA-00955: tabela já existe
            raise

        dest_cur.execute(
            "SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS WHERE OWNER = :1 AND TABLE_NAME = :2",
            [schema.upper(), table.upper()],
        )
        existing_cols = {row[0].upper() for row in dest_cur.fetchall()}

        expected_cols = [*source_cols, ("CARREGADO_EM", "TIMESTAMP"), ("SISTEMA_ORIGEM", "VARCHAR2(20)")]
        for col_name, col_type in expected_cols:
            if col_name not in existing_cols:
                try:
                    dest_cur.execute(f"ALTER TABLE {schema}.{table} ADD ({col_name} {col_type})")
                    added_cols.append(col_name)
                except oracledb.DatabaseError as add_exc:
                    (add_err,) = add_exc.args
                    if add_err.code != 1430:  # ORA-01430: coluna já existe
                        raise

    if pk_cols:
        _ensure_pk_index(dest_cur, schema, table, pk_cols)

    _grant_select_to_prata(dest_cur, schema, table)

    return added_cols


def deduplicate_rows_by_pk(
    rows: list[tuple[Any, ...]],
    col_names: list[str],
    pk_cols: list[str],
    seen_pks: set[tuple[Any, ...]] | None = None,
) -> list[tuple[Any, ...]]:
    """Remove chaves duplicadas no lote (e entre lotes) evitando ORA-30926 no MERGE."""
    col_index = {name.upper(): idx for idx, name in enumerate(col_names)}
    pk_indices = [col_index[pk.upper()] for pk in pk_cols]

    deduped_map: dict[tuple[Any, ...], tuple[Any, ...]] = {}
    for row in rows:
        pk_key = tuple(row[idx] for idx in pk_indices)
        if seen_pks is not None and pk_key in seen_pks:
            continue
        deduped_map[pk_key] = row

    if seen_pks is not None:
        seen_pks.update(deduped_map.keys())

    return list(deduped_map.values())


def build_oracle_merge_sql(
    schema: str,
    table: str,
    col_names: list[str],
    pk_cols: list[str],
    lob_cols: set[str] | None = None,
    source_table: str | None = None,
) -> str:
    """Gera MERGE INTO idempotente com atualização apenas quando há alteração de valor."""
    lobs = {c.upper() for c in (lob_cols or set())}
    pk_set = {pk.upper() for pk in pk_cols}
    non_pk_cols = [c for c in col_names if c.upper() not in pk_set]

    if source_table:
        col_list = ", ".join(col_names)
        pk_list = ", ".join(pk_cols)
        using_clause = (
            f"SELECT {col_list}, :sistema_origem AS SISTEMA_ORIGEM FROM ("
            f"SELECT s.*, ROW_NUMBER() OVER (PARTITION BY {pk_list} ORDER BY ROWID DESC) AS rn_dedup "
            f"FROM {schema}.{source_table} s) WHERE rn_dedup = 1"
        )
    else:
        select_binds = [f":{i + 1} AS {col}" for i, col in enumerate(col_names)]
        select_binds.append(f":{len(col_names) + 1} AS SISTEMA_ORIGEM")
        using_clause = f"SELECT {', '.join(select_binds)} FROM DUAL"

    on_clause = " AND ".join(f"dst.{pk} = src.{pk}" for pk in pk_cols)

    insert_cols = ", ".join([*col_names, "CARREGADO_EM", "SISTEMA_ORIGEM"])
    insert_vals = ", ".join([*[f"src.{c}" for c in col_names], "SYSTIMESTAMP", "src.SISTEMA_ORIGEM"])

    if not non_pk_cols:
        return (
            f"MERGE INTO {schema}.{table} dst "
            f"USING ({using_clause}) src ON ({on_clause}) "
            f"WHEN NOT MATCHED THEN INSERT ({insert_cols}) VALUES ({insert_vals})"
        )

    set_clauses = [f"dst.{c} = src.{c}" for c in non_pk_cols]
    set_clauses.extend(["dst.CARREGADO_EM = SYSTIMESTAMP", "dst.SISTEMA_ORIGEM = src.SISTEMA_ORIGEM"])

    diff_conditions: list[str] = []
    for col in non_pk_cols:
        if col.upper() in lobs:
            diff_conditions.append(
                f"((dst.{col} IS NULL AND src.{col} IS NOT NULL) "
                f"OR (dst.{col} IS NOT NULL AND src.{col} IS NULL) "
                f"OR (dst.{col} IS NOT NULL AND src.{col} IS NOT NULL AND DBMS_LOB.COMPARE(dst.{col}, src.{col}) != 0))"
            )
        else:
            diff_conditions.append(f"DECODE(dst.{col}, src.{col}, 1, 0) = 0")

    return (
        f"MERGE INTO {schema}.{table} dst "
        f"USING ({using_clause}) src ON ({on_clause}) "
        f"WHEN MATCHED THEN UPDATE SET {', '.join(set_clauses)} "
        f"WHERE ({' OR '.join(diff_conditions)}) "
        f"WHEN NOT MATCHED THEN INSERT ({insert_cols}) VALUES ({insert_vals})"
    )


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
        batch_size: int,
    ) -> tuple[int, int]:
        """Executa SELECT READ ONLY em lotes (fetchmany) e insere append-only (executemany)."""
        validated_sql = validate_readonly_sql(select_sql)
        total_rows = 0
        batches = 0

        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_conn.rollback()
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = batch_size
            src_cur.execute(validated_sql, bind_params)

            ensure_bronze_table(dst_cur, schema_destino, tabela_destino, src_cur.description)

            col_names = [d.name.upper() for d in src_cur.description]
            input_sizes = build_input_sizes(src_cur.description)
            placeholders = ", ".join(f":{i + 1}" for i in range(len(col_names)))
            idx_sys = len(col_names) + 1

            insert_sql = (
                f"INSERT INTO {schema_destino}.{tabela_destino} "
                f"({', '.join(col_names)}, CARREGADO_EM, SISTEMA_ORIGEM) "
                f"VALUES ({placeholders}, SYSTIMESTAMP, :{idx_sys})"
            )

            while True:
                rows = src_cur.fetchmany(batch_size)
                if not rows:
                    break

                payload = [(*row, sistema_origem) for row in rows]
                if input_sizes:
                    dst_cur.setinputsizes(*input_sizes)
                dst_cur.executemany(insert_sql, payload)
                dst_conn.commit()

                total_rows += len(payload)
                batches += 1

                del rows, payload
                gc.collect()

        return total_rows, batches

    @staticmethod
    def _drop_table_if_exists(dest_cur: Any, schema: str, table: str) -> None:
        """Remove tabela temporária de staging ignorando ORA-00942 caso não exista."""
        try:
            dest_cur.execute(f"DROP TABLE {schema}.{table} PURGE")
        except oracledb.DatabaseError as exc:
            (err_obj,) = exc.args
            if err_obj.code != 942:
                raise

    def execute_stream_merge(
        self,
        src_conn: Any,
        dst_conn: Any,
        select_sql: str,
        bind_params: dict[str, Any] | None,
        sistema_origem: str,
        schema_destino: str,
        tabela_destino: str,
        pk_cols: list[str],
        batch_size: int,
    ) -> tuple[int, int, int]:
        """Executa SELECT READ ONLY em lotes via staging e aplica MERGE INTO idempotente por PK."""
        validated_sql = validate_readonly_sql(select_sql)
        pk_upper = [c.strip().upper() for c in pk_cols]
        stg_table = f"STG_{tabela_destino[:26]}"
        rows_read = 0
        rows_affected = 0
        batches = 0

        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_conn.rollback()
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = batch_size
            if bind_params:
                src_cur.execute(validated_sql, bind_params)
            else:
                src_cur.execute(validated_sql)

            ensure_bronze_table(dst_cur, schema_destino, tabela_destino, src_cur.description, pk_cols=pk_upper)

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
                pk_cols=pk_upper,
                lob_cols=lob_cols,
                source_table=stg_table,
            )

            self._drop_table_if_exists(dst_cur, schema_destino, stg_table)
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
                    dst_cur.execute(merge_sql, {"sistema_origem": sistema_origem})
                    rows_affected = max(int(dst_cur.rowcount or 0), 0)
                    dst_conn.commit()
            finally:
                self._drop_table_if_exists(dst_cur, schema_destino, stg_table)

        return rows_read, rows_affected, batches

    def execute_stream_delete_insert(
        self,
        src_conn: Any,
        dst_conn: Any,
        select_sql: str,
        bind_params: dict[str, Any],
        delete_col: str,
        sistema_origem: str,
        schema_destino: str,
        tabela_destino: str,
        batch_size: int,
    ) -> tuple[int, int]:
        """Remove a janela no destino DBCAU e insere os dados lidos em READ ONLY da origem."""
        validated_sql = validate_readonly_sql(select_sql)
        col_del = delete_col.strip().upper()
        total_rows = 0
        batches = 0

        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_conn.rollback()
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = batch_size
            src_cur.execute(validated_sql, bind_params)

            ensure_bronze_table(dst_cur, schema_destino, tabela_destino, src_cur.description)
            # Remove índice UNIQUE legado caso tenha sido criado por engano na coluna de janela
            try:
                dst_cur.execute(f"DROP INDEX {schema_destino}.IX_{tabela_destino[:22]}_PK")
            except oracledb.DatabaseError as exc:
                (err_obj,) = exc.args
                if err_obj.code != 1418:  # ORA-01418: índice não existe
                    raise
            _ensure_pk_index(dst_cur, schema_destino, tabela_destino, [col_del], unique=False, suffix="DT")

            dst_cur.execute(
                f"DELETE FROM {schema_destino}.{tabela_destino} "
                f"WHERE {col_del} >= :dt_inicio AND {col_del} < :dt_fim",
                bind_params,
            )

            col_names = [d.name.upper() for d in src_cur.description]
            input_sizes = build_input_sizes(src_cur.description)
            placeholders = ", ".join(f":{i + 1}" for i in range(len(col_names)))
            idx_sys = len(col_names) + 1
            insert_sql = (
                f"INSERT INTO {schema_destino}.{tabela_destino} "
                f"({', '.join(col_names)}, CARREGADO_EM, SISTEMA_ORIGEM) "
                f"VALUES ({placeholders}, SYSTIMESTAMP, :{idx_sys})"
            )

            while True:
                rows = src_cur.fetchmany(batch_size)
                if not rows:
                    break

                payload = [(*row, sistema_origem) for row in rows]
                if input_sizes:
                    dst_cur.setinputsizes(*input_sizes)
                dst_cur.executemany(insert_sql, payload)
                total_rows += len(payload)
                batches += 1

                del rows, payload
                gc.collect()

            dst_conn.commit()

        return total_rows, batches
