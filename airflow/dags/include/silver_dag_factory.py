"""Factory modular para geração de DAGs da camada Prata orientadas a Datasets."""

from __future__ import annotations

import logging
import os
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

import yaml
from airflow.datasets import Dataset
from airflow.decorators import dag, task
from airflow.operators.bash import BashOperator
from airflow.timetables.datasets import DatasetOrTimeSchedule
from airflow.timetables.trigger import CronTriggerTimetable

from include.datasets import silver_dataset, silver_dataset_uri

logger = logging.getLogger(__name__)

_REQUIRED_FIELDS = (
    "dominio",
    "ativo",
    "dbt_target",
    "dbt_selector",
    "datasets_gatilho",
    "outlet_silver",
)


@dataclass(frozen=True)
class SilverDomainSpec:
    """Contrato validado de um domínio da camada Prata."""

    dominio: str
    descricao: str
    config_path: str
    owner: str = "dataops"
    tags: list[str] = field(default_factory=lambda: ["silver", "prata"])
    pool: str = "dbcau_prata_pool"
    dbt_target: str = "dbcau_prata"
    dbt_threads: int = 2
    dbt_selector: str = ""
    sources_bronze: list[str] = field(default_factory=list)
    datasets_gatilho: list[str] = field(default_factory=list)
    datasets_referencia: list[str] = field(default_factory=list)
    dependencias_dominio: list[str] = field(default_factory=list)
    agendamento_fallback: str | None = None
    execution_timeout_minutos: int = 30
    outlet_silver: str = ""


def _log_silver_failure(context: dict[str, Any]) -> None:
    """Callback estruturado de falha sem expor credenciais ou dados pessoais."""
    ti = context.get("task_instance")
    dag_id = getattr(ti, "dag_id", "unknown")
    task_id = getattr(ti, "task_id", "unknown")
    run_id = context.get("run_id", "unknown")
    exc = context.get("exception")
    logger.error(
        "Falha na camada Prata | dag_id=%s task_id=%s run_id=%s erro=%s",
        dag_id,
        task_id,
        run_id,
        type(exc).__name__ if exc else "UnknownError",
    )


def load_silver_domain_spec(config_path: str | Path) -> SilverDomainSpec | None:
    """Carrega e valida o contrato YAML de um domínio Prata (fail-fast)."""
    path = Path(config_path)
    with open(path, "r", encoding="utf-8") as fp:
        data = yaml.safe_load(fp) or {}

    for req in _REQUIRED_FIELDS:
        if req not in data or data[req] in (None, ""):
            raise ValueError(f"Campo obrigatório '{req}' ausente em {path}")

    if not data.get("ativo", False):
        return None

    dominio = str(data["dominio"]).strip().lower()
    selector = str(data["dbt_selector"]).strip()
    if "+" in selector:
        raise ValueError(
            f"Seletor dbt '{selector}' em {path} não pode conter '+' para evitar reconstrução cross-domain."
        )

    expected_outlet = silver_dataset_uri(dominio)
    if str(data["outlet_silver"]).strip() != expected_outlet:
        raise ValueError(
            f"outlet_silver inválido em {path}: esperado '{expected_outlet}', obtido '{data['outlet_silver']}'."
        )

    gatilhos = [str(u).strip() for u in (data.get("datasets_gatilho") or [])]
    if not gatilhos:
        raise ValueError(f"Domínio '{dominio}' deve declarar ao menos 1 URI em 'datasets_gatilho'.")

    return SilverDomainSpec(
        dominio=dominio,
        descricao=str(data.get("descricao", f"Camada Prata do domínio {dominio}.")),
        config_path=str(path),
        owner=str(data.get("owner", "dataops")),
        tags=list(data.get("tags", ["silver", "prata", f"dominio_{dominio}"])),
        pool=str(data.get("pool", "dbcau_prata_pool")),
        dbt_target=str(data["dbt_target"]).strip(),
        dbt_threads=int(data.get("dbt_threads", 2)),
        dbt_selector=selector,
        sources_bronze=list(data.get("sources_bronze") or []),
        datasets_gatilho=gatilhos,
        datasets_referencia=list(data.get("datasets_referencia") or []),
        dependencias_dominio=[str(d).strip().lower() for d in (data.get("dependencias_dominio") or [])],
        agendamento_fallback=data.get("agendamento_fallback"),
        execution_timeout_minutos=int(data.get("execution_timeout_minutos", 30)),
        outlet_silver=expected_outlet,
    )


def validate_silver_domain_graph(config_dir: str | Path) -> dict[str, SilverDomainSpec]:
    """Valida todos os YAMLs de domínio e garante grafo acíclico (sem deadlock de Datasets)."""
    dir_path = Path(config_dir)
    specs: dict[str, SilverDomainSpec] = {}
    for yaml_path in sorted(dir_path.glob("*.yaml")):
        spec = load_silver_domain_spec(yaml_path)
        if spec is not None:
            if spec.dominio in specs:
                raise ValueError(f"Domínio duplicado encontrado: {spec.dominio}")
            specs[spec.dominio] = spec

    state: dict[str, int] = {}  # 0=unvisited, 1=visiting, 2=visited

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
    """Constrói DAGs TaskFlow da camada Prata a partir de SilverDomainSpec."""

    @staticmethod
    def _build_schedule(spec: SilverDomainSpec):
        trigger_datasets = [Dataset(uri) for uri in spec.datasets_gatilho]
        if spec.agendamento_fallback:
            return DatasetOrTimeSchedule(
                timetable=CronTriggerTimetable(spec.agendamento_fallback, timezone="UTC"),
                datasets=trigger_datasets,
            )
        return trigger_datasets

    @staticmethod
    def create_dag(spec: SilverDomainSpec):
        dag_id = f"silver_{spec.dominio}"
        default_args = {
            "owner": spec.owner,
            "depends_on_past": False,
            "retries": 1,
            "retry_delay": timedelta(minutes=2),
            "execution_timeout": timedelta(minutes=spec.execution_timeout_minutos),
            "on_failure_callback": _log_silver_failure,
        }

        dbt_env_prefix = (
            'export DBT_TARGET_PATH="/tmp/dbt_target/{{ dag.dag_id }}/{{ run_id | replace(\':\', \'_\') }}" && '
            'export DBT_LOG_PATH="/tmp/dbt_logs/{{ dag.dag_id }}/{{ run_id | replace(\':\', \'_\') }}" && '
            'mkdir -p "$DBT_TARGET_PATH" "$DBT_LOG_PATH" && '
            "cd /opt/airflow/dbt && "
        )

        sources_select = " ".join(spec.sources_bronze)
        freshness_cmd = (
            f"dbt source freshness --select {sources_select} --target {spec.dbt_target}"
            if sources_select
            else "echo 'Sem sources Bronze declaradas para freshness'"
        )

        @dag(
            dag_id=dag_id,
            description=spec.descricao,
            start_date=datetime(2026, 12, 8),
            schedule=SilverDagFactory._build_schedule(spec),
            catchup=False,
            max_active_runs=1,
            max_active_tasks=spec.dbt_threads,
            default_args=default_args,
            tags=spec.tags,
        )
        def _generated_silver_dag():
            @task(pool=spec.pool)
            def validar_ambiente_prata() -> str:
                missing = [
                    var
                    for var in ("LAKE_PRATA_USER", "LAKE_PRATA_PASSWORD", "ORACLE_DBCAU_HOST", "ORACLE_DBCAU_SERVICE")
                    if not os.getenv(var)
                ]
                if missing:
                    raise EnvironmentError(f"Variáveis obrigatórias ausentes para camada Prata: {missing}")
                if os.getenv("ORA_PYTHON_DRIVER_TYPE", "").lower() != "thick":
                    raise EnvironmentError("ORA_PYTHON_DRIVER_TYPE deve estar configurado como 'thick'.")
                return spec.dominio

            preflight_freshness = BashOperator(
                task_id="preflight_freshness_bronze",
                pool=spec.pool,
                bash_command=f"{dbt_env_prefix}{freshness_cmd}",
            )

            executar_modelos = BashOperator(
                task_id="executar_modelos_dominio",
                pool=spec.pool,
                bash_command=(
                    f"{dbt_env_prefix}"
                    f"dbt run --select {spec.dbt_selector} --target {spec.dbt_target} --threads {spec.dbt_threads}"
                ),
            )

            validar_testes = BashOperator(
                task_id="validar_testes_dominio",
                pool=spec.pool,
                bash_command=(
                    f"{dbt_env_prefix}"
                    f"dbt test --select {spec.dbt_selector} --target {spec.dbt_target} --threads {spec.dbt_threads}"
                ),
            )

            publicar_dataset = BashOperator(
                task_id="publicar_dataset_silver",
                pool=spec.pool,
                bash_command=(
                    'rm -rf "/tmp/dbt_target/{{ dag.dag_id }}/{{ run_id | replace(\':\', \'_\') }}" '
                    '"/tmp/dbt_logs/{{ dag.dag_id }}/{{ run_id | replace(\':\', \'_\') }}" && '
                    f"echo 'Dataset {spec.outlet_silver} publicado com sucesso.'"
                ),
                outlets=[silver_dataset(spec.dominio)],
            )

            validar_ambiente_prata() >> preflight_freshness >> executar_modelos >> validar_testes >> publicar_dataset

        return _generated_silver_dag()
