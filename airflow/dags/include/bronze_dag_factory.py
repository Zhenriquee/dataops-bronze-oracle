"""Factory modular para geração de DAGs individuais (1 DAG por tabela Bronze)."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

import yaml
from airflow.decorators import dag, task
from airflow.operators.bash import BashOperator
from airflow.operators.python import get_current_context

from include.datasets import bronze_dataset


@dataclass(frozen=True)
class BronzeDagSpec:
    """Metadados necessários para instanciar uma DAG Bronze isolada."""

    dag_id: str
    description: str
    config_path: str
    schedule: str | None = "@daily"
    owner: str = "dataops"
    tags: list[str] = field(default_factory=lambda: ["bronze", "oracle"])
    source_dbt: str = "bronze_mvprd"
    sistema: str = "mvprd"
    tabela_destino: str = ""
    retries: int = 1
    retry_delay_minutes: int = 2
    execution_timeout_minutes: int = 30


class BronzeDagFactory:
    """Constrói DAGs TaskFlow independentes a partir de metadados BronzeDagSpec ou YAMLs."""

    @staticmethod
    def spec_from_yaml(config_path: str | Path) -> BronzeDagSpec | None:
        path = Path(config_path)
        with open(path, "r", encoding="utf-8") as fp:
            data = yaml.safe_load(fp) or {}

        if not data.get("enabled", False):
            return None

        destino = data["destino"]
        origem = data["origem"]
        tipo_carga = data.get("tipo_carga", "dimensional")
        tabela_dest = destino["tabela"].strip().lower()

        return BronzeDagSpec(
            dag_id=data["dag_id"],
            description=data.get(
                "description",
                f"Extração {tipo_carga} {origem['sistema']}.{origem['schema']}.{origem['tabela']} -> DBCAU ({tabela_dest}).",
            ),
            config_path=str(path),
            schedule=data.get("schedule", "@daily"),
            owner=data.get("owner", "dataops"),
            tags=data.get("tags", ["bronze", origem["sistema"].lower(), tipo_carga]),
            source_dbt=destino.get("source_dbt", "bronze_mvprd"),
            sistema=origem["sistema"].strip().lower(),
            tabela_destino=tabela_dest,
            retries=int(data.get("retries", 1)),
            retry_delay_minutes=int(data.get("retry_delay_minutes", 2)),
            execution_timeout_minutes=int(data.get("execution_timeout_minutes", 30)),
        )

    @staticmethod
    def create_dag(spec: BronzeDagSpec):
        default_args = {
            "owner": spec.owner,
            "depends_on_past": False,
            "retries": spec.retries,
            "retry_delay": timedelta(minutes=spec.retry_delay_minutes),
            "execution_timeout": timedelta(minutes=spec.execution_timeout_minutes),
        }

        @dag(
            dag_id=spec.dag_id,
            description=spec.description,
            start_date=datetime(2026, 12, 8),
            schedule=spec.schedule,
            catchup=False,
            max_active_runs=1,
            default_args=default_args,
            tags=spec.tags,
        )
        def _generated_bronze_dag():
            @task
            def extrair_para_dbcau() -> dict[str, Any]:
                from include.oracle_to_datalake import run_extraction

                ctx = get_current_context()
                return run_extraction(
                    config_path=spec.config_path,
                    batch_id=str(ctx["run_id"]),
                    data_interval_start=ctx.get("data_interval_start"),
                    data_interval_end=ctx.get("data_interval_end"),
                )

            validar_dbt_source = BashOperator(
                task_id="validar_dbt_source",
                bash_command=(
                    "cd /opt/airflow/dbt && "
                    f"dbt source freshness --select source:{spec.source_dbt}.{spec.tabela_destino} --target dbcau && "
                    f"dbt test --select source:{spec.source_dbt}.{spec.tabela_destino} --target dbcau --threads 4"
                ),
                outlets=[bronze_dataset(spec.sistema, spec.tabela_destino)],
            )

            extrair_para_dbcau() >> validar_dbt_source

        return _generated_bronze_dag()
