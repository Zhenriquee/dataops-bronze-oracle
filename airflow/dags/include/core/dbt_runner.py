"""Executor único do dbt com isolamento em /tmp, higiene de disco e logging estruturado."""

from __future__ import annotations

import json
import logging
import os
import re
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any

logger = logging.getLogger(__name__)

_LAYER_REQUIRED_ENV = {
    "bronze": ("LAKE_BRONZE_USER", "LAKE_BRONZE_PASSWORD", "ORACLE_DBCAU_HOST", "ORACLE_DBCAU_SERVICE"),
    "silver": ("LAKE_PRATA_USER", "LAKE_PRATA_PASSWORD", "ORACLE_DBCAU_HOST", "ORACLE_DBCAU_SERVICE"),
    "gold": ("LAKE_OURO_USER", "LAKE_OURO_PASSWORD", "ORACLE_DBCAU_HOST", "ORACLE_DBCAU_SERVICE"),
}

_SUMMARY_RE = re.compile(r"Done\.\s+(PASS=\d+.*)")


def validate_layer_env(layer: str) -> None:
    """Valida variáveis de ambiente obrigatórias da camada antes de acionar o dbt."""
    layer_key = layer.strip().lower()
    required = _LAYER_REQUIRED_ENV.get(layer_key)
    if not required:
        raise ValueError(f"Camada desconhecida para validação de ambiente: {layer!r}")

    missing = [var for var in required if not os.getenv(var)]
    if missing:
        raise EnvironmentError(f"Variáveis obrigatórias ausentes para camada '{layer_key}': {missing}")

    if os.getenv("ORA_PYTHON_DRIVER_TYPE", "").strip().lower() != "thick":
        raise EnvironmentError("ORA_PYTHON_DRIVER_TYPE deve estar configurado como 'thick'.")


def sanitize_run_id(run_id: str) -> str:
    """Sanitiza run_id para uso seguro como diretório em /tmp."""
    return re.sub(r"[^A-Za-z0-9_.-]", "_", run_id or "manual")


def run_dbt_command(
    layer: str,
    entity: str,
    run_id: str,
    subcommand: list[str],
    target: str,
    selector: str | None = None,
    exclude: str | None = None,
    threads: int | None = None,
    dbt_vars: dict[str, Any] | None = None,
    dbt_project_dir: str = "/opt/airflow/dbt",
    tmp_base_dir: str = "/tmp/dbt_run",
) -> dict[str, Any]:
    """Executa comando dbt isolado em /tmp/dbt_run/<camada>/<entidade>/<run_id> com limpeza garantida."""
    validate_layer_env(layer)

    safe_run = sanitize_run_id(run_id)
    work_root = Path(tmp_base_dir) / layer.lower() / entity.lower() / safe_run
    target_dir = work_root / "target"
    logs_dir = work_root / "logs"
    target_dir.mkdir(parents=True, exist_ok=True)
    logs_dir.mkdir(parents=True, exist_ok=True)

    cmd = ["dbt", *subcommand, "--target", target]
    if selector:
        cmd.extend(["--select", *selector.split()])
    if exclude:
        cmd.extend(["--exclude", *exclude.split()])
    if threads:
        cmd.extend(["--threads", str(threads)])
    if dbt_vars:
        cmd.extend(["--vars", json.dumps(dbt_vars, ensure_ascii=False)])

    env = os.environ.copy()
    env["DBT_TARGET_PATH"] = str(target_dir)
    env["DBT_LOG_PATH"] = str(logs_dir)

    started = time.monotonic()
    exit_code = -1
    summary_line = ""
    try:
        proc = subprocess.run(
            cmd,
            cwd=dbt_project_dir,
            env=env,
            capture_output=True,
            text=True,
        )
        exit_code = proc.returncode
        combined = f"{proc.stdout or ''}\n{proc.stderr or ''}".strip()
        for line in combined.splitlines():
            m = _SUMMARY_RE.search(line)
            if m:
                summary_line = m.group(1)

        if combined:
            if exit_code != 0:
                error_lines = [
                    ln
                    for ln in combined.splitlines()
                    if ("ERROR" in ln or "Failure in test" in ln or "Database Error" in ln)
                ]
                for line in error_lines[:30]:
                    logger.error("[dbt-erro] %s", line)
            for line in combined.splitlines()[-40:]:
                logger.info("[dbt] %s", line)

        duration = round(time.monotonic() - started, 2)
        logger.info(
            "dbt_runner | camada=%s entidade=%s cmd=%s seletor=%s duracao_s=%s exit_code=%s resumo=%s",
            layer,
            entity,
            " ".join(subcommand),
            selector or "-",
            duration,
            exit_code,
            summary_line or "ok",
        )
        if exit_code != 0:
            raise RuntimeError(
                f"dbt falhou (camada={layer}, entidade={entity}, cmd={' '.join(subcommand)}, exit_code={exit_code})"
            )

        return {
            "layer": layer,
            "entity": entity,
            "duration_s": duration,
            "exit_code": exit_code,
            "summary": summary_line,
        }
    finally:
        shutil.rmtree(work_root, ignore_errors=True)
