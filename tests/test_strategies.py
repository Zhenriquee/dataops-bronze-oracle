"""Testes unitários das estratégias de extração Bronze (Dimensional, Fato e trava READ ONLY)."""

from __future__ import annotations

import sys
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import MagicMock

DAGS_DIR = Path(__file__).resolve().parent.parent / "airflow" / "dags"
if not DAGS_DIR.exists():
    DAGS_DIR = Path("/opt/airflow/dags")
sys.path.insert(0, str(DAGS_DIR))

from include.strategies.base import compute_row_hash, validate_readonly_sql  # noqa: E402
from include.strategies.dimensional import DimensionalStrategy  # noqa: E402
from include.strategies.fato import FatoStrategy, build_time_windows  # noqa: E402


class _FakeColDesc:
    def __init__(self, name: str):
        self.name = name
        self.type = None
        self.internal_size = 50
        self.display_size = 50


def _make_mock_connections(chunks_per_execute: list[list[list[tuple]]]):
    src_cur = MagicMock()
    src_cur.description = [_FakeColDesc("CD_ID"), _FakeColDesc("DS_NOME")]
    src_cur.fetchmany.side_effect = [batch for chunk in chunks_per_execute for batch in chunk]
    src_cur.fetchall.side_effect = AssertionError("fetchall() é proibido!")

    src_conn = MagicMock()
    src_conn.cursor.return_value.__enter__.return_value = src_cur

    dst_cur = MagicMock()
    dst_conn = MagicMock()
    dst_conn.cursor.return_value.__enter__.return_value = dst_cur
    return src_conn, src_cur, dst_conn, dst_cur


class TestStrategies(unittest.TestCase):
    def test_validate_readonly_sql_blocks_writes(self):
        self.assertEqual(validate_readonly_sql("SELECT 1 FROM DUAL;"), "SELECT 1 FROM DUAL")
        with self.assertRaises(ValueError):
            validate_readonly_sql("DELETE FROM DBAPS.PLANO")
        with self.assertRaises(ValueError):
            validate_readonly_sql("INSERT INTO DBAPS.PLANO VALUES (1)")

    def test_build_time_windows_chunks_correctly(self):
        start = datetime(2026, 12, 1)
        end = datetime(2026, 12, 4)
        windows = build_time_windows(start, end, chunk_days=1)
        self.assertEqual(len(windows), 3)
        self.assertEqual(windows[0], (datetime(2026, 12, 1), datetime(2026, 12, 2)))
        self.assertEqual(windows[-1], (datetime(2026, 12, 3), datetime(2026, 12, 4)))

    def test_dimensional_strategy_uses_readonly_and_row_hash(self):
        src_conn, src_cur, dst_conn, dst_cur = _make_mock_connections(
            [[[(1, "Plano A"), (2, "Plano B")], []]]
        )
        cfg = {
            "id": "mvprd_dbaps_plano",
            "tipo_carga": "dimensional",
            "batch_size": 100,
            "incluir_row_hash": True,
            "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "PLANO"},
            "destino": {"tabela": "dbaps_plano"},
            "colunas": ["CD_ID", "DS_NOME"],
        }
        res = DimensionalStrategy().extract(src_conn, dst_conn, cfg, "LAKE_BRONZE", "batch_01")
        self.assertEqual(res["rows"], 2)
        self.assertEqual(res["batches"], 1)
        src_cur.execute.assert_any_call("SET TRANSACTION READ ONLY")
        inserted_payload = dst_cur.executemany.call_args[0][1]
        self.assertEqual(inserted_payload[0][-1], compute_row_hash((1, "Plano A")))

    def test_fato_strategy_applies_lookback_chunking_and_streaming(self):
        # Intervalo 2026-12-10..11 com lookback_dias=2 => 2026-12-08..11 => 3 janelas de 1 dia
        src_conn, src_cur, dst_conn, dst_cur = _make_mock_connections(
            [
                [[(10, "A")], []],
                [[(11, "B"), (12, "C")], []],
                [[]],
            ]
        )
        cfg = {
            "id": "mvprd_dbaps_guia",
            "tipo_carga": "fato",
            "coluna_incremental": "DT_ATENDIMENTO",
            "lookback_dias": 2,
            "janela_chunk_dias": 1,
            "batch_size": 500,
            "incluir_row_hash": False,
            "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "GUIA"},
            "destino": {"tabela": "dbaps_guia"},
            "colunas": ["CD_ID", "DS_NOME"],
        }
        res = FatoStrategy().extract(
            src_conn,
            dst_conn,
            cfg,
            "LAKE_BRONZE",
            "batch_fato_01",
            data_interval_start=datetime(2026, 12, 10),
            data_interval_end=datetime(2026, 12, 11),
        )
        self.assertEqual(res["windows"], 3)
        self.assertEqual(res["rows"], 3)
        self.assertEqual(res["batches"], 2)
        self.assertEqual(dst_cur.executemany.call_count, 2)


if __name__ == "__main__":
    unittest.main()
