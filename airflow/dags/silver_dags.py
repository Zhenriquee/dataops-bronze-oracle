"""Loader modular da camada Silver (airflow DAG): 1 DAG por YAML de domínio."""

import logging
from pathlib import Path

from include.silver_dag_factory import SilverDagFactory, load_silver_domain_spec

logger = logging.getLogger(__name__)
SILVER_DOMAINS_DIR = Path(__file__).resolve().parent / "config" / "silver_domains"

for yaml_file in sorted(SILVER_DOMAINS_DIR.glob("*.yaml")):
    try:
        spec = load_silver_domain_spec(yaml_file)
        if spec is not None:
            globals()[spec.dag_id] = SilverDagFactory.create_dag(spec)
    except Exception as exc:  # noqa: BLE001
        logger.error("Falha ao carregar YAML Silver %s: %s", yaml_file, exc)
