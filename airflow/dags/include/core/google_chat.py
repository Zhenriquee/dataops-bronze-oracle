"""Notificador Google Chat (Cards v2) com threadKey, retry resiliente e sanitização LGPD."""

from __future__ import annotations

import json
import logging
import os
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from typing import Any
from zoneinfo import ZoneInfo

logger = logging.getLogger(__name__)

MAX_LOG_CHARS = 2500

_RE_URL_CREDS = re.compile(r"([?&](?:key|token|password|secret)=)([^&\s]+)", re.IGNORECASE)
_RE_ORACLE_CONN = re.compile(r"([A-Za-z0-9_$.#-]+)/([^\s@/'\"]+)(@[A-Za-z0-9_.-]+(?::\d+)?)")
_RE_KV_SECRET = re.compile(
    r"((?:password|passwd|senha|secret|token|api_key|fernet_key)\s*[=:]\s*['\"]?)([^\s'\",;}]+)",
    re.IGNORECASE,
)
_RE_BEARER = re.compile(r"(Bearer\s+)([A-Za-z0-9._-]+)", re.IGNORECASE)
_RE_CPF_FMT = re.compile(r"\b\d{3}\.\d{3}\.\d{3}-\d{2}\b")
_RE_EMAIL = re.compile(r"\b([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9.-]+\.[A-Za-z]{2,})\b")


def sanitize_text(text: str | None) -> str:
    """Mascara credenciais, URLs com tokens, strings Oracle e PII (CPF/e-mail) antes do envio."""
    if not text:
        return ""
    cleaned = _RE_URL_CREDS.sub(r"\1***", text)
    cleaned = _RE_ORACLE_CONN.sub(r"\1/***\3", cleaned)
    cleaned = _RE_KV_SECRET.sub(r"\1***", cleaned)
    cleaned = _RE_BEARER.sub(r"\1***", cleaned)
    cleaned = _RE_CPF_FMT.sub("***.***.***-**", cleaned)
    cleaned = _RE_EMAIL.sub(r"\1***\2", cleaned)
    return cleaned


def truncate_text(text: str, max_chars: int = MAX_LOG_CHARS) -> str:
    """Trunca texto preservando a cauda (linhas mais recentes) dentro do limite do card."""
    if len(text) <= max_chars:
        return text
    suffix = text[-(max_chars - 24) :]
    return f"... [truncado]\n{suffix}"


def _env_bool(name: str, default: bool) -> bool:
    raw = os.getenv(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "sim", "on"}


def resolve_thread_key(
    *,
    layer: str,
    run_type: str,
    success: bool,
    when_dt: datetime | None = None,
    tz_name: str | None = None,
    alert_outside_thread: bool | None = None,
) -> str | None:
    """Define threadKey: automática+sucesso agrupa por dia/camada; manual ou falha sai da thread."""
    if (run_type or "").strip().lower() == "manual":
        return None

    outside = _env_bool("GCHAT_ALERT_OUTSIDE_THREAD", True) if alert_outside_thread is None else alert_outside_thread
    if not success and outside:
        return None

    tz = ZoneInfo(tz_name or os.getenv("DATAOPS_TIMEZONE", "America/Recife"))
    ref_dt = when_dt or datetime.now(timezone.utc)
    if ref_dt.tzinfo is None:
        ref_dt = ref_dt.replace(tzinfo=timezone.utc)
    local_date = ref_dt.astimezone(tz).strftime("%Y-%m-%d")
    safe_layer = re.sub(r"[^a-z0-9_-]", "", (layer or "geral").lower()) or "geral"
    return f"dataops-{local_date}-{safe_layer}"


def append_thread_params(webhook_url: str, thread_key: str | None) -> str:
    """Anexa threadKey e messageReplyOption quando houver agrupamento em thread."""
    if not thread_key:
        return webhook_url
    parsed = urllib.parse.urlsplit(webhook_url)
    query = urllib.parse.parse_qs(parsed.query, keep_blank_values=True)
    query["threadKey"] = [thread_key]
    query["messageReplyOption"] = ["REPLY_MESSAGE_FALLBACK_TO_NEW_THREAD"]
    new_query = urllib.parse.urlencode(query, doseq=True)
    return urllib.parse.urlunsplit((parsed.scheme, parsed.netloc, parsed.path, new_query, parsed.fragment))


def _format_dt_local(dt: datetime | None, tz_name: str) -> str:
    if not dt:
        return "-"
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(ZoneInfo(tz_name)).strftime("%Y-%m-%d %H:%M:%S")


def build_dag_card_v2(payload_info: dict[str, Any]) -> dict[str, Any]:
    """Monta payload Google Chat Cards v2 com resumo, métricas, tasks e diagnóstico de erro."""
    success = bool(payload_info.get("success", False))
    layer = str(payload_info.get("layer", "geral")).lower()
    dag_id = str(payload_info.get("dag_id", "unknown"))
    run_id = str(payload_info.get("run_id", "unknown"))
    run_type = str(payload_info.get("run_type", "scheduled"))
    tz_name = str(payload_info.get("timezone") or os.getenv("DATAOPS_TIMEZONE", "America/Recife"))
    duration_s = payload_info.get("duration_s")
    duration_str = f"{duration_s:.1f}s" if isinstance(duration_s, (int, float)) else "-"

    status_badge = "SUCESSO" if success else "FALHA"
    trigger_label = "Manual" if run_type == "manual" else "Automática"

    summary_widgets: list[dict[str, Any]] = [
        {"decoratedText": {"topLabel": "Duração / Disparo", "text": f"{duration_str} | {trigger_label}"}},
        {
            "decoratedText": {
                "topLabel": "Início / Fim",
                "text": f"{_format_dt_local(payload_info.get('start_date'), tz_name)} → {_format_dt_local(payload_info.get('end_date'), tz_name)}",
            }
        },
        {"decoratedText": {"topLabel": "Run ID", "text": sanitize_text(run_id)}},
    ]

    conf = payload_info.get("conf")
    if conf:
        summary_widgets.append(
            {"decoratedText": {"topLabel": "Parâmetros (conf)", "text": sanitize_text(json.dumps(conf, ensure_ascii=False))}}
        )

    metrics = payload_info.get("metrics") or {}
    if metrics:
        metrics_text = " | ".join(f"{k}: {v}" for k, v in metrics.items())
        summary_widgets.append(
            {"decoratedText": {"topLabel": "Métricas", "text": sanitize_text(metrics_text), "wrapText": True}}
        )

    if payload_info.get("dataset_uri"):
        summary_widgets.append(
            {"decoratedText": {"topLabel": "Dataset publicado", "text": sanitize_text(str(payload_info["dataset_uri"]))}}
        )

    sections: list[dict[str, Any]] = [{"header": "Resumo da Execução", "widgets": summary_widgets}]

    tasks = payload_info.get("tasks") or []
    if tasks:
        task_widgets = [
            {
                "decoratedText": {
                    "topLabel": f"{t.get('task_id')} (tentativa {t.get('try_number', 1)})",
                    "text": f"{str(t.get('state', '-')).upper()} | {t.get('duration_s', '-')}s",
                }
            }
            for t in tasks
        ]
        sections.append(
            {
                "header": f"Tasks ({len(tasks)})",
                "collapsible": True,
                "uncollapsibleWidgetsCount": 1,
                "widgets": task_widgets,
            }
        )

    diag = payload_info.get("failure_diagnostic") or {}
    if not success and diag:
        err_lines = diag.get("error_lines") or []
        tail_lines = diag.get("tail_lines") or []
        diag_parts = []
        if diag.get("task_id"):
            diag_parts.append(f"Task com falha: {diag['task_id']}")
        if diag.get("error_type") or diag.get("error_message"):
            diag_parts.append(f"Erro: {diag.get('error_type', '')} - {diag.get('error_message', '')}")
        if err_lines:
            diag_parts.append("Destaques:\n" + "\n".join(err_lines))
        if tail_lines:
            diag_parts.append("Últimas linhas do log:\n" + "\n".join(tail_lines))
        diag_text = truncate_text(sanitize_text("\n\n".join(diag_parts)))
        sections.append(
            {
                "header": "Diagnóstico de Erro",
                "collapsible": True,
                "uncollapsibleWidgetsCount": 1,
                "widgets": [{"textParagraph": {"text": f"<pre>{diag_text}</pre>"}}],
            }
        )

    buttons: list[dict[str, Any]] = []
    if payload_info.get("task_log_url"):
        buttons.append(
            {"text": "Abrir Logs da Task", "onClick": {"openLink": {"url": str(payload_info["task_log_url"])}}}
        )
    if payload_info.get("dag_run_url"):
        buttons.append(
            {"text": "Abrir DAG Run no Airflow", "onClick": {"openLink": {"url": str(payload_info["dag_run_url"])}}}
        )
    if buttons:
        sections.append({"widgets": [{"buttonList": {"buttons": buttons}}]})

    return {
        "cardsV2": [
            {
                "cardId": sanitize_text(f"{dag_id}-{run_id}")[:64],
                "card": {
                    "header": {
                        "title": f"[{status_badge}] {dag_id}",
                        "subtitle": f"Camada: {layer.upper()} | Disparo: {trigger_label}",
                    },
                    "sections": sections,
                },
            }
        ]
    }


def send_google_chat_message(
    payload: dict[str, Any],
    *,
    webhook_url: str | None = None,
    thread_key: str | None = None,
    timeout_s: float = 5.0,
    max_attempts: int = 3,
    backoff_base_s: float = 1.0,
) -> bool:
    """Envia payload Cards v2 ao webhook Google Chat com retry para 429/5xx sem propagar exceções."""
    if not _env_bool("GCHAT_NOTIFICATIONS_ENABLED", False):
        return False

    url = (webhook_url or os.getenv("GCHAT_WEBHOOK_URL") or "").strip()
    if not url:
        logger.warning("Google Chat habilitado, mas GCHAT_WEBHOOK_URL está vazio.")
        return False

    target_url = append_thread_params(url, thread_key)
    body = json.dumps(payload, ensure_ascii=False).encode("utf-8")

    for attempt in range(1, max_attempts + 1):
        req = urllib.request.Request(
            target_url,
            data=body,
            headers={"Content-Type": "application/json; charset=UTF-8"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=timeout_s) as resp:
                status = getattr(resp, "status", 200)
                if 200 <= status < 300:
                    return True
                logger.warning("Google Chat retornou status inesperado: %s", status)
                return False
        except urllib.error.HTTPError as exc:
            if exc.code in {429, 500, 502, 503, 504} and attempt < max_attempts:
                time.sleep(backoff_base_s * (2 ** (attempt - 1)))
                continue
            logger.warning("Falha HTTP ao enviar alerta Google Chat (status=%s).", exc.code)
            return False
        except Exception as exc:
            if attempt < max_attempts:
                time.sleep(backoff_base_s * (2 ** (attempt - 1)))
                continue
            logger.warning("Erro de rede ao enviar alerta Google Chat: %s", type(exc).__name__)
            return False
    return False


def notify_dag_run(payload_info: dict[str, Any]) -> bool:
    """Constrói e envia a notificação consolidada de uma execução de DAG para o Google Chat."""
    try:
        thread_key = resolve_thread_key(
            layer=str(payload_info.get("layer", "geral")),
            run_type=str(payload_info.get("run_type", "scheduled")),
            success=bool(payload_info.get("success", False)),
            when_dt=payload_info.get("end_date") or payload_info.get("start_date"),
        )
        card = build_dag_card_v2(payload_info)
        return send_google_chat_message(card, thread_key=thread_key)
    except Exception as exc:
        logger.warning("Falha inesperada ao notificar Google Chat: %s", type(exc).__name__)
        return False
