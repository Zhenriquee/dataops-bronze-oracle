"""Testes unitários das estratégias de extração Bronze (Dimensional MERGE, Fato e trava READ ONLY)."""

from __future__ import annotations

import os
import sys
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import MagicMock, patch

DAGS_DIR = Path(__file__).resolve().parent.parent / "airflow" / "dags"
if not DAGS_DIR.exists():
    DAGS_DIR = Path("/opt/airflow/dags")
sys.path.insert(0, str(DAGS_DIR))

import oracledb  # noqa: E402
from include.strategies.base import (  # noqa: E402
    build_oracle_merge_sql,
    deduplicate_rows_by_pk,
    ensure_bronze_table,
    validate_readonly_sql,
)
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
    dst_cur.rowcount = 2
    dst_cur.fetchall.return_value = [("CD_ID",), ("DS_NOME",), ("CARREGADO_EM",), ("SISTEMA_ORIGEM",)]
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

    def test_deduplicate_rows_by_pk(self):
        rows = [(1, "A"), (2, "B"), (1, "A_NOVO")]
        deduped = deduplicate_rows_by_pk(rows, ["CD_ID", "DS_NOME"], ["CD_ID"])
        self.assertEqual(deduped, [(1, "A_NOVO"), (2, "B")])

    def test_build_oracle_merge_sql_uses_decode_and_lob_compare(self):
        sql = build_oracle_merge_sql(
            "LAKE_BRONZE",
            "DBAPS_PLANO",
            ["CD_PLANO", "DS_PLANO", "TXT_OBS"],
            ["CD_PLANO"],
            lob_cols={"TXT_OBS"},
        )
        self.assertIn("MERGE INTO LAKE_BRONZE.DBAPS_PLANO dst", sql)
        self.assertIn("DECODE(dst.DS_PLANO, src.DS_PLANO, 1, 0) = 0", sql)
        self.assertIn("DBMS_LOB.COMPARE(dst.TXT_OBS, src.TXT_OBS) != 0", sql)
        self.assertNotIn("BATCH_ID", sql)
        self.assertNotIn("ROW_HASH", sql)

    def test_dimensional_strategy_uses_readonly_and_merge(self):
        src_conn, src_cur, dst_conn, dst_cur = _make_mock_connections(
            [[[(1, "Plano A"), (2, "Plano B"), (1, "Plano A2")], []]]
        )
        cfg = {
            "id": "mvprd_dbaps_plano",
            "tipo_carga": "dimensional",
            "batch_size": 100,
            "primary_key": ["CD_ID"],
            "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "PLANO"},
            "destino": {"tabela": "dbaps_plano"},
            "colunas": ["CD_ID", "DS_NOME"],
        }
        res = DimensionalStrategy().extract(src_conn, dst_conn, cfg, "LAKE_BRONZE", "batch_01")
        self.assertEqual(res["rows_read"], 3)
        self.assertEqual(res["rows_affected"], 2)
        src_cur.execute.assert_any_call("SET TRANSACTION READ ONLY")
        inserted_payload = dst_cur.executemany.call_args[0][1]
        self.assertEqual(inserted_payload, [(1, "Plano A"), (2, "Plano B"), (1, "Plano A2")])
        executed_sqls = [call.args[0] for call in dst_cur.execute.call_args_list]
        self.assertTrue(any("CREATE UNIQUE INDEX LAKE_BRONZE.IX_DBAPS_PLANO_PK" in s for s in executed_sqls))
        self.assertTrue(any("ROW_NUMBER() OVER (PARTITION BY CD_ID" in s for s in executed_sqls))
        self.assertTrue(any("DROP TABLE LAKE_BRONZE.STG_DBAPS_PLANO PURGE" in s for s in executed_sqls))

    def test_fato_strategy_applies_lookback_chunking_and_streaming(self):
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

    def test_ensure_bronze_table_adds_missing_columns_on_existing_table(self):
        err_obj = MagicMock()
        err_obj.code = 955
        ora_955 = oracledb.DatabaseError(err_obj)

        dest_cur = MagicMock()
        dest_cur.execute.side_effect = [ora_955, None, None, None]
        dest_cur.fetchall.return_value = [
            ("CD_PLANO",),
            ("CARREGADO_EM",),
            ("SISTEMA_ORIGEM",),
        ]
        desc = [_FakeColDesc("CD_PLANO"), _FakeColDesc("DS_PLANO")]

        added = ensure_bronze_table(dest_cur, "LAKE_BRONZE", "DBAPS_PLANO", desc)
        self.assertEqual(added, ["DS_PLANO"])
        dest_cur.execute.assert_any_call(
            "ALTER TABLE LAKE_BRONZE.DBAPS_PLANO ADD (DS_PLANO VARCHAR2(50))"
        )

    def test_dimensional_strategy_sets_input_sizes_when_types_present(self):
        src_conn, src_cur, dst_conn, dst_cur = _make_mock_connections(
            [[[(1, "Plano A")], []]]
        )
        src_cur.description[0].type = oracledb.DB_TYPE_NUMBER
        src_cur.description[1].type = oracledb.DB_TYPE_VARCHAR
        cfg = {
            "id": "mvprd_dbaps_plano",
            "tipo_carga": "dimensional",
            "batch_size": 100,
            "primary_key": ["CD_ID"],
            "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "PLANO"},
            "destino": {"tabela": "dbaps_plano"},
            "colunas": ["CD_ID", "DS_NOME"],
        }
        DimensionalStrategy().extract(src_conn, dst_conn, cfg, "LAKE_BRONZE", "batch_02")
        dst_cur.setinputsizes.assert_called_once_with(
            oracledb.DB_TYPE_NUMBER,
            oracledb.DB_TYPE_VARCHAR,
        )

    def test_ensure_bronze_table_grants_select_to_lake_prata(self):
        dest_cur = MagicMock()
        desc = [_FakeColDesc("CD_PLANO")]
        with patch.dict(os.environ, {"LAKE_PRATA_USER": "LAKE_PRATA"}):
            ensure_bronze_table(dest_cur, "LAKE_BRONZE", "DBAPS_PLANO", desc)
        dest_cur.execute.assert_any_call("GRANT SELECT ON LAKE_BRONZE.DBAPS_PLANO TO LAKE_PRATA")


if __name__ == "__main__":
    unittest.main()
