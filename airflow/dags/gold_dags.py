"""Loader modular da camada Gold (airflow DAG): 1 DAG por YAML de data mart."""

import logging
from pathlib import Path

from include.gold_dag_factory import GoldDagFactory, load_gold_mart_spec

logger = logging.getLogger(__name__)
GOLD_MARTS_DIR = Path(__file__).resolve().parent / "config" / "gold_marts"

for yaml_file in sorted(GOLD_MARTS_DIR.glob("*.yaml")):
    try:
        spec = load_gold_mart_spec(yaml_file)
        if spec is not None:
            globals()[spec.dag_id] = GoldDagFactory.create_dag(spec)
    except Exception as exc:  # noqa: BLE001
        logger.error("Falha ao carregar YAML Gold %s: %s", yaml_file, exc)
