"""Testes unitários do notificador Google Chat (threadKey, sanitização LGPD, truncamento e retry)."""

from __future__ import annotations

import io
import json
import os
import sys
import unittest
import urllib.error
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "airflow" / "dags"))

from include.core import google_chat  # noqa: E402


class TestGoogleChatNotifier(unittest.TestCase):
    def test_thread_key_routing(self):
        dt = datetime(2026, 12, 30, 15, 0, tzinfo=timezone.utc)  # 12:00 America/Recife

        # Automática + Sucesso -> agrupa por dia/camada
        self.assertEqual(
            google_chat.resolve_thread_key(
                layer="silver",
                run_type="dataset_triggered",
                success=True,
                when_dt=dt,
                tz_name="America/Recife",
                alert_outside_thread=True,
            ),
            "dataops-2026-12-30-silver",
        )

        # Manual (sucesso ou falha) -> sempre fora de thread
        self.assertIsNone(
            google_chat.resolve_thread_key(
                layer="gold",
                run_type="manual",
                success=True,
                when_dt=dt,
                tz_name="America/Recife",
                alert_outside_thread=True,
            )
        )

        # Automática + Falha -> fora de thread quando GCHAT_ALERT_OUTSIDE_THREAD=true
        self.assertIsNone(
            google_chat.resolve_thread_key(
                layer="bronze",
                run_type="scheduled",
                success=False,
                when_dt=dt,
                tz_name="America/Recife",
                alert_outside_thread=True,
            )
        )

    def test_sanitize_text_masks_secrets_and_pii(self):
        raw = (
            "Erro ao conectar LAKE_PRATA/MinhaSenha123@192.168.10.10:1521 "
            "webhook=https://chat.googleapis.com/v1/spaces/X/messages?key=ABC&token=XYZ "
            "CPF 123.456.789-00 e-mail usuario.teste@empresa.com.br"
        )
        cleaned = google_chat.sanitize_text(raw)
        self.assertNotIn("MinhaSenha123", cleaned)
        self.assertNotIn("ABC", cleaned)
        self.assertNotIn("XYZ", cleaned)
        self.assertNotIn("123.456.789-00", cleaned)
        self.assertNotIn("usuario.teste@empresa.com.br", cleaned)
        self.assertIn("LAKE_PRATA/***@192.168.10.10:1521", cleaned)

    def test_truncate_text_preserves_tail(self):
        text = "A" * 1000 + "FIM_DO_LOG"
        truncated = google_chat.truncate_text(text, max_chars=200)
        self.assertLessEqual(len(truncated), 200)
        self.assertTrue(truncated.startswith("... [truncado]"))
        self.assertTrue(truncated.endswith("FIM_DO_LOG"))

    def test_send_google_chat_retry_on_429(self):
        calls = {"count": 0}

        class _Resp:
            status = 200

            def __enter__(self):
                return self

            def __exit__(self, exc_type, exc, tb):
                return False

        def _fake_urlopen(req, timeout=5.0):
            calls["count"] += 1
            if calls["count"] == 1:
                raise urllib.error.HTTPError(
                    req.full_url,
                    429,
                    "Too Many Requests",
                    {},
                    io.BytesIO(b"rate limit"),
                )
            return _Resp()

        env = {
            "GCHAT_NOTIFICATIONS_ENABLED": "true",
            "GCHAT_WEBHOOK_URL": "https://chat.googleapis.com/v1/spaces/S/messages?key=K&token=T",
        }
        with patch.dict(os.environ, env, clear=False), patch(
            "urllib.request.urlopen", side_effect=_fake_urlopen
        ), patch("time.sleep"):
            ok = google_chat.send_google_chat_message({"text": "ok"}, backoff_base_s=0.01)

        self.assertTrue(ok)
        self.assertEqual(calls["count"], 2)

    def test_build_dag_card_v2_structure(self):
        card = google_chat.build_dag_card_v2(
            {
                "success": False,
                "layer": "gold",
                "dag_id": "gold_despesa",
                "run_id": "manual__2026-12-30",
                "run_type": "manual",
                "duration_s": 42.5,
                "metrics": {"dbt_run_fatos": "PASS=2 WARN=0 ERROR=1"},
                "tasks": [{"task_id": "dbt_run_fatos", "state": "failed", "try_number": 1, "duration_s": 40.0}],
                "failure_diagnostic": {
                    "task_id": "dbt_run_fatos",
                    "error_type": "DbtExecutionError",
                    "error_message": "ORA-01652",
                    "error_lines": ["ORA-01652: unable to extend temp segment"],
                    "tail_lines": ["Done. ERROR=1"],
                },
                "task_log_url": "http://192.168.10.39:8080/log",
                "dag_run_url": "http://192.168.10.39:8080/grid",
            }
        )
        serialized = json.dumps(card, ensure_ascii=False)
        self.assertIn("[FALHA] gold_despesa", serialized)
        self.assertIn("ORA-01652", serialized)
        self.assertIn("Abrir Logs da Task", serialized)


if __name__ == "__main__":
    unittest.main()
