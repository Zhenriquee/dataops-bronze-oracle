"""Callbacks estruturados e gerador padronizado de doc_md para DAGs."""

from __future__ import annotations

import logging
import os
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from include.core.dbt_runner import DbtExecutionError
from include.core.google_chat import notify_dag_run, sanitize_text

logger = logging.getLogger(__name__)


def _read_physical_log_tail(ti: Any, max_lines: int = 25) -> list[str]:
    """Lê as últimas linhas do log físico da tentativa da task no Airflow, quando disponível."""
    if ti is None:
        return []
    base = Path(os.getenv("AIRFLOW__LOGGING__BASE_LOG_FOLDER", "/opt/airflow/logs"))
    dag_id = getattr(ti, "dag_id", "")
    run_id = getattr(ti, "run_id", "")
    task_id = getattr(ti, "task_id", "")
    try_number = getattr(ti, "try_number", 1) or 1
    log_path = base / f"dag_id={dag_id}" / f"run_id={run_id}" / f"task_id={task_id}" / f"attempt={try_number}.log"
    if not log_path.is_file():
        return []
    try:
        lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()
        return lines[-max_lines:]
    except Exception:
        return []


def on_failure_callback(context: dict[str, Any]) -> None:
    """Registra falha de task e salva diagnóstico sanitizado no XCom sem expor PII/segredos."""
    ti = context.get("task_instance")
    exc = context.get("exception")
    dag_id = getattr(ti, "dag_id", "unknown")
    task_id = getattr(ti, "task_id", "unknown")
    run_id = context.get("run_id", "unknown")
    err_type = type(exc).__name__ if exc else "UnknownError"

    logger.error(
        "Falha de execução | dag_id=%s task_id=%s run_id=%s erro=%s",
        dag_id,
        task_id,
        run_id,
        err_type,
    )

    if ti is None:
        return

    diagnostic: dict[str, Any] = {
        "task_id": task_id,
        "error_type": err_type,
        "error_message": sanitize_text(str(exc)) if exc else "",
        "log_url": getattr(ti, "log_url", None),
        "error_lines": [],
        "tail_lines": [],
    }
    if isinstance(exc, DbtExecutionError):
        diagnostic["error_lines"] = exc.error_lines[:20]
        diagnostic["tail_lines"] = exc.tail_lines[-25:]
        if exc.summary:
            diagnostic["summary"] = exc.summary
    else:
        diagnostic["tail_lines"] = _read_physical_log_tail(ti, max_lines=25)

    try:
        ti.xcom_push(key="_failure_diagnostic", value=diagnostic)
    except Exception:
        logger.debug("Não foi possível gravar _failure_diagnostic no XCom para %s.%s", dag_id, task_id)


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


def _infer_layer(dag: Any, dag_id: str) -> str:
    tags = getattr(dag, "tags", None) or []
    for tag in tags:
        if isinstance(tag, str) and tag.startswith("camada:"):
            return tag.split(":", 1)[1].strip().lower()
    prefix = (dag_id or "").split("_", 1)[0].lower()
    if prefix in {"bronze", "silver", "gold"}:
        return prefix
    return "geral"


def _dispatch_dag_notification(context: dict[str, Any], *, success: bool) -> None:
    try:
        dag_run = context.get("dag_run")
        dag = context.get("dag")
        dag_id = getattr(dag_run, "dag_id", None) or getattr(dag, "dag_id", "unknown")
        run_id = getattr(dag_run, "run_id", None) or context.get("run_id", "unknown")
        run_type = str(getattr(dag_run, "run_type", "scheduled"))
        if hasattr(dag_run, "run_type") and hasattr(dag_run.run_type, "value"):
            run_type = str(dag_run.run_type.value)

        start_date = getattr(dag_run, "start_date", None)
        end_date = getattr(dag_run, "end_date", None) or datetime.now(timezone.utc)
        duration_s = None
        if start_date and end_date:
            s_dt = start_date if start_date.tzinfo else start_date.replace(tzinfo=timezone.utc)
            e_dt = end_date if end_date.tzinfo else end_date.replace(tzinfo=timezone.utc)
            duration_s = max(0.0, round((e_dt - s_dt).total_seconds(), 2))

        tis = dag_run.get_task_instances() if dag_run and hasattr(dag_run, "get_task_instances") else []
        tasks_summary: list[dict[str, Any]] = []
        metrics: dict[str, Any] = {}
        dataset_uri: str | None = None
        failure_diag: dict[str, Any] | None = None
        failed_log_url: str | None = None

        for ti in tis:
            t_id = getattr(ti, "task_id", "unknown")
            t_state = str(getattr(ti, "state", "unknown"))
            t_dur = getattr(ti, "duration", None)
            tasks_summary.append(
                {
                    "task_id": t_id,
                    "state": t_state,
                    "try_number": getattr(ti, "try_number", 1),
                    "duration_s": round(float(t_dur), 2) if isinstance(t_dur, (int, float)) else "-",
                }
            )
            if t_state.lower() == "failed" and not failed_log_url:
                failed_log_url = getattr(ti, "log_url", None)

            if hasattr(ti, "xcom_pull"):
                try:
                    val = ti.xcom_pull(task_ids=t_id, key="return_value")
                except Exception:
                    val = None
                if isinstance(val, dict):
                    for k in ("rows_extracted", "linhas_extraidas", "rows_affected"):
                        if k in val and val[k] is not None:
                            metrics[k] = val[k]
                    if val.get("summary"):
                        metrics[f"{t_id}"] = val["summary"]
                    if val.get("dataset_uri"):
                        dataset_uri = str(val["dataset_uri"])
                elif isinstance(val, str) and t_id.startswith("publicar_dataset"):
                    dataset_uri = val

                if not success and failure_diag is None:
                    try:
                        diag = ti.xcom_pull(task_ids=t_id, key="_failure_diagnostic")
                    except Exception:
                        diag = None
                    if isinstance(diag, dict):
                        failure_diag = diag
                        if diag.get("log_url"):
                            failed_log_url = diag["log_url"]

        base_url = os.getenv("AIRFLOW__WEBSERVER__BASE_URL", "http://localhost:8080").rstrip("/")
        dag_run_url = f"{base_url}/dags/{urllib.parse.quote(dag_id)}/grid?dag_run_id={urllib.parse.quote(str(run_id))}"
        task_log_url = failed_log_url or (getattr(tis[-1], "log_url", None) if tis else None)

        notify_dag_run(
            {
                "success": success,
                "layer": _infer_layer(dag, dag_id),
                "dag_id": dag_id,
                "run_id": run_id,
                "run_type": run_type,
                "start_date": start_date,
                "end_date": end_date,
                "duration_s": duration_s,
                "conf": getattr(dag_run, "conf", None) or None,
                "metrics": metrics,
                "dataset_uri": dataset_uri,
                "tasks": tasks_summary,
                "failure_diagnostic": failure_diag,
                "task_log_url": task_log_url,
                "dag_run_url": dag_run_url,
            }
        )
    except Exception as exc:
        logger.warning("Falha no callback consolidado de DAG: %s", type(exc).__name__)


def on_dag_success_callback(context: dict[str, Any]) -> None:
    """Dispara notificação consolidada de sucesso ao concluir a DAG."""
    _dispatch_dag_notification(context, success=True)


def on_dag_failure_callback(context: dict[str, Any]) -> None:
    """Dispara notificação consolidada de falha ao encerrar a DAG com erro."""
    _dispatch_dag_notification(context, success=False)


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
