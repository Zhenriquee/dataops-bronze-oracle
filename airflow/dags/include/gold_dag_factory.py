"""Factory modular da camada Ouro (Gold) consumindo include.core."""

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
from include.core.config_models import GoldMartConfig, load_yaml_model
from include.core.datasets import gold_dataset
from include.core.dbt_runner import run_dbt_command, validate_layer_env


def load_gold_mart_spec(config_path: str | Path) -> GoldMartConfig | None:
    """Carrega e valida o contrato YAML de um data mart Ouro."""
    cfg: GoldMartConfig = load_yaml_model(config_path, GoldMartConfig)
    return cfg if cfg.ativo else None


class GoldDagFactory:
    """Constrói DAGs TaskFlow da camada Ouro a partir de GoldMartConfig."""

    @staticmethod
    def _build_schedule(spec: GoldMartConfig):
        trigger_datasets = [Dataset(uri) for uri in spec.datasets_gatilho]
        if spec.agendamento_fallback:
            return DatasetOrTimeSchedule(
                timetable=CronTriggerTimetable(spec.agendamento_fallback, timezone="UTC"),
                datasets=trigger_datasets,
            )
        return trigger_datasets

    @staticmethod
    def create_dag(spec: GoldMartConfig):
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
                ["camada:gold", f"dominio:{spec.produto}", "tipo:mart", *spec.tags]
            )
        )
        doc_md = build_dag_doc_md(
            camada="gold",
            titulo=spec.dag_id,
            owner=spec.owner,
            descricao=spec.descricao,
            seletor_dbt=f"{spec.dbt_selector_dimensoes} | {spec.dbt_selector_fatos}",
            datasets_entrada=[*spec.datasets_gatilho, *spec.datasets_referencia],
            dataset_saida=spec.outlet_gold,
            lgpd="nao",
        )

        @dag(
            dag_id=spec.dag_id,
            description=spec.descricao,
            doc_md=doc_md,
            start_date=datetime(2026, 12, 8),
            schedule=GoldDagFactory._build_schedule(spec),
            catchup=False,
            is_paused_upon_creation=True,
            max_active_runs=1,
            max_active_tasks=spec.dbt_threads,
            dagrun_timeout=timedelta(minutes=spec.execution_timeout_minutos * 2),
            default_args=default_args,
            on_success_callback=on_dag_success_callback,
            on_failure_callback=on_dag_failure_callback,
            params={"full_refresh_fatos": False},
            tags=tags,
        )
        def _generated_gold_dag():
            def _resolved_vars(ctx: dict[str, Any]) -> dict[str, Any] | None:
                merged = dict(spec.dbt_vars or {})
                conf = (ctx.get("dag_run").conf if ctx.get("dag_run") else None) or {}
                if isinstance(conf.get("dbt_vars"), dict):
                    merged.update(conf["dbt_vars"])
                if conf.get("ano_inicio_movimentacao") is not None:
                    merged["ano_inicio_movimentacao"] = conf["ano_inicio_movimentacao"]
                return merged or None

            @task(pool=spec.pool)
            def preflight_dbt() -> str:
                validate_layer_env("gold")
                return spec.produto

            @task(pool=spec.pool)
            def dbt_run_dimensoes() -> dict[str, Any]:
                ctx = get_current_context()
                return run_dbt_command(
                    layer="gold",
                    entity=spec.produto,
                    run_id=f"{ctx['run_id']}_dims",
                    subcommand=["run"],
                    target=spec.dbt_target,
                    selector=spec.dbt_selector_dimensoes,
                    threads=spec.dbt_threads,
                    dbt_vars=_resolved_vars(ctx),
                )

            @task(pool=spec.pool)
            def dbt_run_fatos() -> dict[str, Any]:
                ctx = get_current_context()
                conf = (ctx.get("dag_run").conf if ctx.get("dag_run") else None) or {}
                params = ctx.get("params") or {}
                full_refresh = bool(conf.get("full_refresh_fatos", params.get("full_refresh_fatos", False)))
                subcommand = ["run", "--full-refresh"] if full_refresh else ["run"]
                return run_dbt_command(
                    layer="gold",
                    entity=spec.produto,
                    run_id=f"{ctx['run_id']}_fatos",
                    subcommand=subcommand,
                    target=spec.dbt_target,
                    selector=spec.dbt_selector_fatos,
                    threads=spec.dbt_threads,
                    dbt_vars=_resolved_vars(ctx),
                )

            @task(pool=spec.pool)
            def dbt_test_conciliacao() -> dict[str, Any]:
                ctx = get_current_context()
                return run_dbt_command(
                    layer="gold",
                    entity=spec.produto,
                    run_id=f"{ctx['run_id']}_test",
                    subcommand=["test"],
                    target=spec.dbt_target,
                    selector=spec.dbt_selector_testes,
                    threads=spec.dbt_threads,
                    dbt_vars=_resolved_vars(ctx),
                )

            @task(pool=spec.pool, outlets=[gold_dataset(spec.produto)])
            def publicar_dataset_gold() -> str:
                return spec.outlet_gold

            preflight_dbt() >> dbt_run_dimensoes() >> dbt_run_fatos() >> dbt_test_conciliacao() >> publicar_dataset_gold()

        return _generated_gold_dag()
