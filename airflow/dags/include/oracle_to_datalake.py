"""Extrator streaming somente leitura (Oracle origem -> Oracle DBCAU Bronze append-only)."""

from __future__ import annotations

import gc
import os
import re
from pathlib import Path
from typing import Any

import oracledb
import yaml

from include.oracle_client import configure_oracle_driver

DAGS_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_MANIFEST = DAGS_ROOT / "config" / "extractions.yaml"

_ALLOWED_START_PATTERN = re.compile(r"^\s*(SELECT|WITH)\b", re.IGNORECASE)
_FORBIDDEN_SQL_PATTERN = re.compile(
    r"\b(INSERT|UPDATE|DELETE|TRUNCATE|DROP|ALTER|MERGE|CREATE|GRANT|REVOKE)\b",
    re.IGNORECASE,
)


def load_extractions_manifest(manifest_path: str | Path = DEFAULT_MANIFEST) -> list[dict[str, Any]]:
    """Carrega extrações habilitadas do arquivo config/extractions.yaml."""
    with open(manifest_path, "r", encoding="utf-8") as fp:
        data = yaml.safe_load(fp) or {}
    return [item for item in data.get("extractions", []) if item.get("enabled", False)]


def validate_readonly_sql(sql_text: str) -> str:
    """Garante que a consulta na origem seja estritamente SELECT/WITH."""
    cleaned = re.sub(r"^\s*(--[^\n]*\n|/\*.*?\*/\s*)*", "", sql_text, flags=re.DOTALL).strip().rstrip(";")
    if not _ALLOWED_START_PATTERN.match(cleaned):
        raise ValueError("Bloqueio de segurança: apenas SELECT ou WITH são permitidos na origem.")
    if _FORBIDDEN_SQL_PATTERN.search(cleaned):
        raise ValueError("Bloqueio de segurança: comando de escrita/DDL detectado na origem.")
    return cleaned


def get_oracle_params(prefix: str, account: str = "LAKE_BRONZE") -> dict[str, Any]:
    """Lê endereço ORACLE_<PREFIX>_* e credenciais segregadas LAKE_<CAMADA>_*."""
    p = prefix.strip().upper()
    acc = account.strip().upper()
    host = os.getenv(f"ORACLE_{p}_HOST")
    port = int(os.getenv(f"ORACLE_{p}_PORT", "1521"))
    service = os.getenv(f"ORACLE_{p}_SERVICE")
    user = os.getenv(f"{acc}_USER")
    password = os.getenv(f"{acc}_PASSWORD")

    if not all([host, service, user, password]):
        raise ValueError(f"Variáveis ORACLE_{p}_* ou {acc}_* incompletas no ambiente.")

    return {
        "user": user,
        "password": password,
        "dsn": oracledb.makedsn(host, port, service_name=service),
    }


def _oracle_ddl_type(desc: Any) -> str:
    """Mapeia tipo da coluna do cursor oracledb para DDL Oracle na Bronze."""
    col_type = desc.type
    if col_type == oracledb.DB_TYPE_NUMBER:
        if desc.precision and desc.scale is not None and desc.scale >= 0:
            return f"NUMBER({desc.precision},{desc.scale})"
        if desc.precision:
            return f"NUMBER({desc.precision})"
        return "NUMBER"
    if col_type in (oracledb.DB_TYPE_DATE,):
        return "DATE"
    if col_type in (oracledb.DB_TYPE_TIMESTAMP, oracledb.DB_TYPE_TIMESTAMP_TZ, oracledb.DB_TYPE_TIMESTAMP_LTZ):
        return "TIMESTAMP"
    if col_type in (oracledb.DB_TYPE_CLOB, oracledb.DB_TYPE_NCLOB):
        return "CLOB"
    size = desc.internal_size or desc.display_size or 4000
    size = max(1, min(int(size), 4000))
    return f"VARCHAR2({size})"


def _ensure_bronze_table(dest_cur: Any, schema: str, table: str, description: Any) -> None:
    """Cria a tabela destino no schema Bronze caso ainda não exista (sem sobrescrever)."""
    cols_ddl = [f"{d.name.upper()} {_oracle_ddl_type(d)}" for d in description]
    cols_ddl.append("CARREGADO_EM TIMESTAMP NOT NULL")
    cols_ddl.append("SISTEMA_ORIGEM VARCHAR2(20) NOT NULL")
    ddl = f"CREATE TABLE {schema}.{table} ({', '.join(cols_ddl)})"
    try:
        dest_cur.execute(ddl)
    except oracledb.DatabaseError as exc:
        err_obj, = exc.args
        if err_obj.code != 955:  # ORA-00955: tabela já existe
            raise


def extract_oracle_to_dbcau(item: dict[str, Any]) -> dict[str, Any]:
    """Extrai dados da origem (READ ONLY) em lotes e grava append-only no DBCAU."""
    origem = item["origem"].strip().upper()
    schema_origem = item["schema_origem"].strip().upper()
    tabela_origem = item["tabela_origem"].strip().upper()
    tabela_bronze = item["tabela_bronze"].strip().upper()
    schema_destino = os.getenv("DBT_ORACLE_SCHEMA", "LAKE_BRONZE").strip().upper()
    chunk_size = int(item.get("chunk_size", 10000))

    colunas = ", ".join(c.strip().upper() for c in item["colunas"])
    select_sql = validate_readonly_sql(f"SELECT {colunas} FROM {schema_origem}.{tabela_origem}")

    src_params = get_oracle_params(origem, account="AIRFLOW_ERP_RO")
    dst_params = get_oracle_params("DBCAU", account="LAKE_BRONZE")

    total_rows = 0
    batches = 0

    configure_oracle_driver()

    with oracledb.connect(**src_params) as src_conn, oracledb.connect(**dst_params) as dst_conn:
        with src_conn.cursor() as src_cur, dst_conn.cursor() as dst_cur:
            src_cur.execute("SET TRANSACTION READ ONLY")
            src_cur.arraysize = chunk_size
            src_cur.execute(select_sql)

            _ensure_bronze_table(dst_cur, schema_destino, tabela_bronze, src_cur.description)

            col_names = [d.name.upper() for d in src_cur.description]
            placeholders = ", ".join(f":{i + 1}" for i in range(len(col_names)))
            sistema_idx = len(col_names) + 1
            insert_sql = (
                f"INSERT INTO {schema_destino}.{tabela_bronze} "
                f"({', '.join(col_names)}, CARREGADO_EM, SISTEMA_ORIGEM) "
                f"VALUES ({placeholders}, SYSTIMESTAMP, :{sistema_idx})"
            )

            while True:
                rows = src_cur.fetchmany(chunk_size)
                if not rows:
                    break

                payload = [(*row, origem) for row in rows]
                dst_cur.executemany(insert_sql, payload)
                dst_conn.commit()

                total_rows += len(payload)
                batches += 1

                del rows, payload
                gc.collect()

    return {
        "id": item["id"],
        "destino": f"{schema_destino}.{tabela_bronze}",
        "rows": total_rows,
        "batches": batches,
    }
