"""DAG Bronze: MVPRD (somente leitura) -> DBCAU (schema Bronze) -> validação dbt-oracle."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import Any

from airflow.decorators import dag, task
from airflow.operators.bash import BashOperator

DEFAULT_ARGS = {
    "owner": "dataops",
    "depends_on_past": False,
    "retries": 2,
    "retry_delay": timedelta(minutes=2),
    "retry_exponential_backoff": True,
    "execution_timeout": timedelta(minutes=30),
}


@dag(
    dag_id="bronze_mvprd_para_dbcau",
    description="Extrai de MVPRD (READ ONLY) para DBCAU (schema DBT_ORACLE_SCHEMA) e valida via dbt-oracle.",
    start_date=datetime(2026, 12, 8),
    schedule="@daily",
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULT_ARGS,
    tags=["bronze", "mvprd", "dbcau", "dbt-oracle"],
)
def bronze_mvprd_para_dbcau():
    @task
    def carregar_manifesto() -> list[dict[str, Any]]:
        """Carrega as tabelas habilitadas em config/extractions.yaml."""
        from include.oracle_to_datalake import load_extractions_manifest

        items = load_extractions_manifest()
        if not items:
            raise ValueError("Nenhuma extração habilitada encontrada em config/extractions.yaml.")
        return items

    @task(max_active_tis_per_dag=2)
    def extrair_para_dbcau(item: dict[str, Any]) -> dict[str, Any]:
        """Extrai do Oracle de origem (READ ONLY) e insere append-only no DBCAU."""
        from include.oracle_to_datalake import extract_oracle_to_dbcau

        return extract_oracle_to_dbcau(item)

    validar_dbt = BashOperator(
        task_id="dbt_validar_bronze_dbcau",
        bash_command=(
            "cd /opt/airflow/dbt && "
            "dbt source freshness --select source:bronze_mvprd --target dbcau && "
            "dbt test --select source:bronze_mvprd --target dbcau --threads 4"
        ),
    )

    manifesto = carregar_manifesto()
    extracoes = extrair_para_dbcau.expand(item=manifesto)
    extracoes >> validar_dbt


bronze_mvprd_para_dbcau()
