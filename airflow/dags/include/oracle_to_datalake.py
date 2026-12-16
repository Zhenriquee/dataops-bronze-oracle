"""Dispatcher modular de extrações Bronze (Oracle ERP READ ONLY -> DBCAU)."""

from __future__ import annotations

import os
from datetime import datetime
from pathlib import Path
from typing import Any

import oracledb
import yaml

from include.oracle_client import configure_oracle_driver
from include.strategies import DimensionalStrategy, FatoStrategy

STRATEGIES = {
    "dimensional": DimensionalStrategy(),
    "fato": FatoStrategy(),
}


def load_extraction_config(config_path: str | Path) -> dict[str, Any]:
    """Carrega o contrato YAML individual de uma extração."""
    with open(config_path, "r", encoding="utf-8") as fp:
        data = yaml.safe_load(fp) or {}
    if not data.get("id") or not data.get("origem") or not data.get("destino"):
        raise ValueError(f"Configuração YAML inválida em {config_path}")
    return data


def get_oracle_params(prefix: str, account: str = "AIRFLOW_ERP_RO") -> dict[str, Any]:
    """Lê endereço ORACLE_<PREFIX>_* e credenciais segregadas (AIRFLOW_ERP_RO ou LAKE_BRONZE)."""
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


def run_extraction(
    config_path: str | Path,
    batch_id: str,
    data_interval_start: datetime | None = None,
    data_interval_end: datetime | None = None,
) -> dict[str, Any]:
    """Despacha a extração para a estratégia configurada no YAML da tabela."""
    config = load_extraction_config(config_path)
    tipo_carga = config.get("tipo_carga", "dimensional").strip().lower()
    strategy = STRATEGIES.get(tipo_carga)
    if strategy is None:
        raise ValueError(f"tipo_carga inválido '{tipo_carga}'. Opções: {list(STRATEGIES)}")

    sistema = config["origem"]["sistema"].strip().upper()
    schema_destino = os.getenv(config["destino"].get("schema_env", "DBT_ORACLE_SCHEMA"), "LAKE_BRONZE").strip().upper()

    src_params = get_oracle_params(sistema, account="AIRFLOW_ERP_RO")
    dst_params = get_oracle_params("DBCAU", account="LAKE_BRONZE")

    configure_oracle_driver()

    with oracledb.connect(**src_params) as src_conn, oracledb.connect(**dst_params) as dst_conn:
        return strategy.extract(
            src_conn=src_conn,
            dst_conn=dst_conn,
            config=config,
            schema_destino=schema_destino,
            batch_id=batch_id,
            data_interval_start=data_interval_start,
            data_interval_end=data_interval_end,
        )
