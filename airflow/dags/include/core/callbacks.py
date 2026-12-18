"""Callbacks estruturados e gerador padronizado de doc_md para DAGs."""

from __future__ import annotations

import logging
from typing import Any

logger = logging.getLogger(__name__)


def on_failure_callback(context: dict[str, Any]) -> None:
    """Registra falha de task sem expor credenciais ou dados pessoais."""
    ti = context.get("task_instance")
    exc = context.get("exception")
    logger.error(
        "Falha de execução | dag_id=%s task_id=%s run_id=%s erro=%s",
        getattr(ti, "dag_id", "unknown"),
        getattr(ti, "task_id", "unknown"),
        context.get("run_id", "unknown"),
        type(exc).__name__ if exc else "UnknownError",
    )


def on_retry_callback(context: dict[str, Any]) -> None:
    """Registra retry de task sem expor credenciais ou dados pessoais."""
    ti = context.get("task_instance")
    logger.warning(
        "Retry agendado | dag_id=%s task_id=%s try=%s run_id=%s",
        getattr(ti, "dag_id", "unknown"),
        getattr(ti, "task_id", "unknown"),
        getattr(ti, "try_number", 0),
        context.get("run_id", "unknown"),
    )


def build_dag_doc_md(
    camada: str,
    titulo: str,
    owner: str,
    descricao: str,
    seletor_dbt: str,
    datasets_entrada: list[str] | None = None,
    dataset_saida: str | None = None,
    lgpd: str = "nao",
) -> str:
    """Gera documentação padronizada em Markdown para exibição na UI do Airflow."""
    entradas = ", ".join(f"`{d}`" for d in (datasets_entrada or [])) or "Agendamento temporal"
    saida = f"`{dataset_saida}`" if dataset_saida else "N/A"
    return (
        f"### {titulo}\n"
        f"- **Camada:** `{camada}`\n"
        f"- **Owner:** `{owner}`\n"
        f"- **LGPD:** `{lgpd}`\n"
        f"- **Descrição:** {descricao}\n"
        f"- **Seletor dbt:** `{seletor_dbt}`\n"
        f"- **Datasets de entrada:** {entradas}\n"
        f"- **Dataset de saída:** {saida}\n"
        f"- **Runbook:** em caso de falha, validar logs do `dbt_runner` e permissões `LAKE_*` no `DBCAU`.\n"
    )
