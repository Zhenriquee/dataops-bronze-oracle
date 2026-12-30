"""Factory modular da camada Bronze consumindo include.core."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

from airflow.decorators import dag, task
from airflow.operators.python import get_current_context

from include.core.callbacks import (
    build_dag_doc_md,
    on_dag_failure_callback,
    on_dag_success_callback,
    on_failure_callback,
    on_retry_callback,
)
from include.core.config_models import BronzeExtractionConfig, load_yaml_model
from include.core.datasets import bronze_dataset, bronze_dataset_uri
from include.core.dbt_runner import run_dbt_command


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
    pool: str = "erp_mvprd_ro_pool"
    tipo_carga: str = "dimensional"
    retries: int = 1
    retry_delay_minutes: int = 2
    execution_timeout_minutes: int = 30


class BronzeDagFactory:
    """Constrói DAGs TaskFlow independentes para a camada Bronze."""

    @staticmethod
    def spec_from_yaml(config_path: str | Path) -> BronzeDagSpec | None:
        path = Path(config_path)
        cfg: BronzeExtractionConfig = load_yaml_model(path, BronzeExtractionConfig)
        if not cfg.enabled:
            return None

        sistema = cfg.origem.sistema.strip().lower()
        tabela_dest = cfg.destino.tabela.strip().lower()
        default_tags = [
            "camada:bronze",
            f"sistema:{sistema}",
            f"tipo:{cfg.tipo_carga}",
            *cfg.tags,
        ]
        # Preserva tags únicas mantendo ordem
        tags = list(dict.fromkeys(default_tags))

        return BronzeDagSpec(
            dag_id=cfg.dag_id,
            description=cfg.description
            or f"Extração {cfg.tipo_carga} {cfg.origem.sistema}.{cfg.origem.schema_origem}.{cfg.origem.tabela} -> DBCAU ({tabela_dest}).",
            config_path=str(path),
            schedule=cfg.schedule,
            owner=cfg.owner,
            tags=tags,
            source_dbt=cfg.destino.source_dbt,
            sistema=sistema,
            tabela_destino=tabela_dest,
            pool=cfg.pool,
            tipo_carga=cfg.tipo_carga,
            retries=cfg.retries,
            retry_delay_minutes=cfg.retry_delay_minutes,
            execution_timeout_minutes=cfg.execution_timeout_minutes,
        )

    @staticmethod
    def create_dag(spec: BronzeDagSpec):
        default_args = {
            "owner": spec.owner,
            "depends_on_past": False,
            "retries": spec.retries,
            "retry_delay": timedelta(minutes=spec.retry_delay_minutes),
            "execution_timeout": timedelta(minutes=spec.execution_timeout_minutes),
            "priority_weight": 10 if spec.tipo_carga == "dimensional" else 1,
            "on_failure_callback": on_failure_callback,
            "on_retry_callback": on_retry_callback,
        }

        outlet_uri = bronze_dataset_uri(spec.sistema, spec.tabela_destino)
        doc_md = build_dag_doc_md(
            camada="bronze",
            titulo=spec.dag_id,
            owner=spec.owner,
            descricao=spec.description,
            seletor_dbt=f"source:{spec.source_dbt}.{spec.tabela_destino}",
            dataset_saida=outlet_uri,
        )

        @dag(
            dag_id=spec.dag_id,
            description=spec.description,
            doc_md=doc_md,
            start_date=datetime(2026, 12, 8),
            schedule=spec.schedule,
            catchup=False,
            is_paused_upon_creation=True,
            max_active_runs=1,
            dagrun_timeout=timedelta(minutes=spec.execution_timeout_minutes * 2),
            default_args=default_args,
            on_success_callback=on_dag_success_callback,
            on_failure_callback=on_dag_failure_callback,
            tags=spec.tags,
        )
        def _generated_bronze_dag():
            @task(pool=spec.pool)
            def extrair_para_dbcau() -> dict[str, Any]:
                import yaml
                from include.oracle_to_datalake import run_extraction

                ctx = get_current_context()
                conf = (ctx.get("dag_run").conf if ctx.get("dag_run") else None) or {}
                dt_start = ctx.get("data_interval_start")
                dt_end = ctx.get("data_interval_end")

                if conf.get("dt_inicio"):
                    dt_start = datetime.fromisoformat(str(conf["dt_inicio"]))
                elif conf.get("backfill_completo"):
                    raw_cfg = yaml.safe_load(Path(spec.config_path).read_text(encoding="utf-8")) or {}
                    if raw_cfg.get("data_inicio_carga"):
                        dt_start = datetime.fromisoformat(str(raw_cfg["data_inicio_carga"]))

                if conf.get("dt_fim"):
                    dt_end = datetime.fromisoformat(str(conf["dt_fim"]))

                return run_extraction(
                    config_path=spec.config_path,
                    batch_id=str(ctx["run_id"]),
                    data_interval_start=dt_start,
                    data_interval_end=dt_end,
                )

            @task(
                task_id="validar_dbt_source",
                pool="dbcau_bronze_pool",
                outlets=[bronze_dataset(spec.sistema, spec.tabela_destino)],
            )
            def validar_dbt_source() -> dict[str, Any]:
                ctx = get_current_context()
                run_id = str(ctx["run_id"])
                sel = f"source:{spec.source_dbt}.{spec.tabela_destino}"
                run_dbt_command(
                    layer="bronze",
                    entity=spec.tabela_destino,
                    run_id=run_id,
                    subcommand=["source", "freshness"],
                    target="dbcau",
                    selector=sel,
                )
                return run_dbt_command(
                    layer="bronze",
                    entity=spec.tabela_destino,
                    run_id=f"{run_id}_test",
                    subcommand=["test"],
                    target="dbcau",
                    selector=sel,
                    threads=4,
                )

            extrair_para_dbcau() >> validar_dbt_source()

        return _generated_bronze_dag()
