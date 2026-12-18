"""Loader modular da camada Bronze (airflow DAG): 1 DAG isolada por YAML de extração."""

import logging
from pathlib import Path

from include.bronze_dag_factory import BronzeDagFactory

logger = logging.getLogger(__name__)
EXTRACTIONS_DIR = Path(__file__).resolve().parent / "config" / "extractions"

for yaml_file in sorted(EXTRACTIONS_DIR.rglob("*.yaml")):
    try:
        spec = BronzeDagFactory.spec_from_yaml(yaml_file)
        if spec is not None:
            globals()[spec.dag_id] = BronzeDagFactory.create_dag(spec)
    except Exception as exc:  # noqa: BLE001
        logger.error("Falha ao carregar YAML Bronze %s: %s", yaml_file, exc)
