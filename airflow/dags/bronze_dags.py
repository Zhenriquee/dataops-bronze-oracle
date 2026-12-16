"""Ponto único de registro dinâmico das DAGs Bronze a partir de config/extractions/*.yaml."""

from __future__ import annotations

from pathlib import Path

from airflow import DAG  # noqa: F401 - exigido pelo scanner DagBag do Airflow
from include.bronze_dag_factory import BronzeDagFactory

EXTRACTIONS_DIR = Path(__file__).resolve().parent / "config" / "extractions"

for yaml_file in sorted(EXTRACTIONS_DIR.rglob("*.yaml")):
    spec = BronzeDagFactory.spec_from_yaml(yaml_file)
    if spec is not None:
        globals()[spec.dag_id] = BronzeDagFactory.create_dag(spec)
