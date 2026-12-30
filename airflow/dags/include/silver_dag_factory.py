"""Factory modular da camada Prata (Silver) consumindo include.core."""

from __future__ import annotations

from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

from airflow.datasets import Dataset
from airflow.decorators import dag, task
from airflow.operators.python import get_current_context
from airflow.timetables.datasets import DatasetOrTimeSchedule
from airflow.timetables.trigger import CronTriggerTimetable

from include.core.callbacks import (
    build_dag_doc_md,
    on_dag_failure_callback,
    on_dag_success_callback,
    on_failure_callback,
    on_retry_callback,
)
from include.core.config_models import SilverDomainConfig, load_yaml_model
from include.core.datasets import silver_dataset
from include.core.dbt_runner import run_dbt_command, validate_layer_env

SilverDomainSpec = SilverDomainConfig


def load_silver_domain_spec(config_path: str | Path) -> SilverDomainConfig | None:
    """Carrega e valida o contrato YAML de um domínio Prata."""
    cfg: SilverDomainConfig = load_yaml_model(config_path, SilverDomainConfig)
    return cfg if cfg.ativo else None


def validate_silver_domain_graph(config_dir: str | Path) -> dict[str, SilverDomainConfig]:
    """Valida todos os YAMLs de domínio Prata e garante grafo acíclico."""
    dir_path = Path(config_dir)
    specs: dict[str, SilverDomainConfig] = {}
    for yaml_path in sorted(dir_path.glob("*.yaml")):
        spec = load_silver_domain_spec(yaml_path)
        if spec is not None:
            if spec.dominio in specs:
                raise ValueError(f"Domínio duplicado encontrado: {spec.dominio}")
            specs[spec.dominio] = spec

    state: dict[str, int] = {}

    def _dfs(node: str) -> None:
        st = state.get(node, 0)
        if st == 1:
            raise ValueError(f"Ciclo detectado nas dependências de domínios Prata envolvendo '{node}'.")
        if st == 2:
            return
        state[node] = 1
        for dep in specs[node].dependencias_dominio:
            if dep not in specs:
                raise ValueError(f"Domínio '{node}' referencia dependência inexistente ou inativa: '{dep}'.")
            _dfs(dep)
        state[node] = 2

    for dom in specs:
        _dfs(dom)

    return specs


class SilverDagFactory:
    """Constrói DAGs TaskFlow da camada Prata a partir de SilverDomainConfig."""

    @staticmethod
    def _build_schedule(spec: SilverDomainConfig):
        trigger_datasets = [Dataset(uri) for uri in spec.datasets_gatilho]
        if spec.agendamento_fallback:
            return DatasetOrTimeSchedule(
                timetable=CronTriggerTimetable(spec.agendamento_fallback, timezone="UTC"),
                datasets=trigger_datasets,
            )
        return trigger_datasets

    @staticmethod
    def create_dag(spec: SilverDomainConfig):
        default_args = {
            "owner": spec.owner,
            "depends_on_past": False,
            "retries": 1,
            "retry_delay": timedelta(minutes=2),
            "execution_timeout": timedelta(minutes=spec.execution_timeout_minutos),
            "on_failure_callback": on_failure_callback,
            "on_retry_callback": on_retry_callback,
        }

        tags = list(
            dict.fromkeys(
                ["camada:silver", f"dominio:{spec.dominio}", "tipo:dominio", *spec.tags]
            )
        )
        doc_md = build_dag_doc_md(
            camada="silver",
            titulo=spec.dag_id,
            owner=spec.owner,
            descricao=spec.descricao,
            seletor_dbt=spec.dbt_selector,
            datasets_entrada=[*spec.datasets_gatilho, *spec.datasets_referencia],
            dataset_saida=spec.outlet_silver,
            lgpd="pii" if any("lgpd" in t for t in spec.tags) else "nao",
        )

        @dag(
            dag_id=spec.dag_id,
            description=spec.descricao,
            doc_md=doc_md,
            start_date=datetime(2026, 12, 8),
            schedule=SilverDagFactory._build_schedule(spec),
            catchup=False,
            is_paused_upon_creation=True,
            max_active_runs=1,
            max_active_tasks=spec.dbt_threads,
            dagrun_timeout=timedelta(minutes=spec.execution_timeout_minutos * 2),
            default_args=default_args,
            on_success_callback=on_dag_success_callback,
            on_failure_callback=on_dag_failure_callback,
            tags=tags,
        )
        def _generated_silver_dag():
            @task(pool=spec.pool)
            def preflight_dbt() -> dict[str, Any]:
                validate_layer_env("silver")
                if not spec.sources_bronze:
                    return {"status": "skipped"}
                ctx = get_current_context()
                return run_dbt_command(
                    layer="silver",
                    entity=spec.dominio,
                    run_id=f"{ctx['run_id']}_fresh",
                    subcommand=["source", "freshness"],
                    target=spec.dbt_target,
                    selector=" ".join(spec.sources_bronze),
                )

            @task(pool=spec.pool)
            def dbt_run_dominio() -> dict[str, Any]:
                ctx = get_current_context()
                return run_dbt_command(
                    layer="silver",
                    entity=spec.dominio,
                    run_id=f"{ctx['run_id']}_run",
                    subcommand=["run"],
                    target=spec.dbt_target,
                    selector=spec.dbt_selector,
                    threads=spec.dbt_threads,
                )

            @task(pool=spec.pool)
            def dbt_test_dominio() -> dict[str, Any]:
                ctx = get_current_context()
                return run_dbt_command(
                    layer="silver",
                    entity=spec.dominio,
                    run_id=f"{ctx['run_id']}_test",
                    subcommand=["test"],
                    target=spec.dbt_target,
                    selector=spec.dbt_selector,
                    exclude="tag:camada_ouro",
                    threads=spec.dbt_threads,
                )

            @task(pool=spec.pool, outlets=[silver_dataset(spec.dominio)])
            def publicar_dataset_silver() -> str:
                return spec.outlet_silver

            preflight_dbt() >> dbt_run_dominio() >> dbt_test_dominio() >> publicar_dataset_silver()

        return _generated_silver_dag()
