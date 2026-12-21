"""Testes unitários do núcleo compartilhado (config_models, lineage_validator e dbt_runner)."""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

DAGS_DIR = Path(__file__).resolve().parent.parent / "airflow" / "dags"
if not DAGS_DIR.exists():
    DAGS_DIR = Path("/opt/airflow/dags")
sys.path.insert(0, str(DAGS_DIR))

from include.core.config_models import (  # noqa: E402
    BronzeExtractionConfig,
    GoldMartConfig,
    SilverDomainConfig,
)
from include.core.dbt_runner import run_dbt_command  # noqa: E402
from include.core.lineage_validator import load_and_validate_lineage  # noqa: E402


class TestCoreArchitecture(unittest.TestCase):
    def test_pydantic_bronze_dimensional_and_fato_rules(self):
        with self.assertRaises(ValueError):
            BronzeExtractionConfig.model_validate(
                {
                    "id": "mvprd_dbaps_x",
                    "dag_id": "bronze_mvprd_dbaps_x",
                    "tipo_carga": "dimensional",
                    "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "X"},
                    "destino": {"tabela": "dbaps_x"},
                    "colunas": ["A"],
                }
            )
        with self.assertRaises(ValueError):
            BronzeExtractionConfig.model_validate(
                {
                    "id": "mvprd_dbaps_y",
                    "dag_id": "bronze_mvprd_dbaps_y",
                    "tipo_carga": "fato",
                    "origem": {"sistema": "MVPRD", "schema": "DBAPS", "tabela": "Y"},
                    "destino": {"tabela": "dbaps_y"},
                    "colunas": ["A"],
                }
            )

    def test_pydantic_silver_and_gold_reject_broad_selectors(self):
        with self.assertRaises(ValueError):
            SilverDomainConfig.model_validate(
                {
                    "dominio": "teste",
                    "dbt_selector": "silver.*",
                    "datasets_gatilho": ["bronze://mvprd/dbaps_x"],
                    "outlet_silver": "silver://teste",
                }
            )
        with self.assertRaises(ValueError):
            GoldMartConfig.model_validate(
                {
                    "produto": "mart_x",
                    "dbt_selector_dimensoes": "+dim_x",
                    "dbt_selector_fatos": "fato_x",
                    "dbt_selector_testes": "fato_x",
                    "datasets_gatilho": ["silver://teste"],
                    "outlet_gold": "gold://mart_x",
                }
            )

    def test_real_lineage_validates_end_to_end(self):
        report = load_and_validate_lineage(DAGS_DIR / "config")
        self.assertGreaterEqual(len(report.bronze), 13)
        self.assertGreaterEqual(len(report.silver), 4)
        self.assertGreaterEqual(len(report.gold), 1)

    def test_lineage_rejects_cycle_and_orphan_dataset(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "extractions" / "mvprd").mkdir(parents=True)
            (root / "silver_domains").mkdir()
            (root / "gold_marts").mkdir()

            (root / "extractions" / "mvprd" / "dbaps_a.yaml").write_text(
                "id: mvprd_dbaps_a\nenabled: true\ndag_id: bronze_mvprd_dbaps_a\ntipo_carga: dimensional\n"
                "primary_key: ['ID']\norigem: {sistema: MVPRD, schema: DBAPS, tabela: A}\n"
                "destino: {tabela: dbaps_a}\ncolunas: ['ID']\n",
                encoding="utf-8",
            )
            (root / "silver_domains" / "dom_a.yaml").write_text(
                "dominio: dom_a\nativo: true\ndbt_selector: tag:dom_a\n"
                "datasets_gatilho: ['bronze://mvprd/dbaps_a']\ndependencias_dominio: ['dom_b']\n"
                "outlet_silver: silver://dom_a\n",
                encoding="utf-8",
            )
            (root / "silver_domains" / "dom_b.yaml").write_text(
                "dominio: dom_b\nativo: true\ndbt_selector: tag:dom_b\n"
                "datasets_gatilho: ['silver://dom_a']\ndependencias_dominio: ['dom_a']\n"
                "outlet_silver: silver://dom_b\n",
                encoding="utf-8",
            )
            with self.assertRaises(ValueError):
                load_and_validate_lineage(root)

            (root / "silver_domains" / "dom_b.yaml").unlink()
            (root / "silver_domains" / "dom_a.yaml").write_text(
                "dominio: dom_a\nativo: true\ndbt_selector: tag:dom_a\n"
                "datasets_gatilho: ['bronze://mvprd/inexistente']\noutlet_silver: silver://dom_a\n",
                encoding="utf-8",
            )
            with self.assertRaises(ValueError):
                load_and_validate_lineage(root)

    def test_dbt_runner_cleans_tmp_even_on_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake_proc = MagicMock(returncode=1, stdout="err", stderr="")
            env_patch = {
                "LAKE_PRATA_USER": "LAKE_PRATA",
                "LAKE_PRATA_PASSWORD": "x",
                "ORACLE_DBCAU_HOST": "localhost",
                "ORACLE_DBCAU_SERVICE": "FREEPDB1",
                "ORA_PYTHON_DRIVER_TYPE": "thick",
            }
            with patch.dict(os.environ, env_patch), patch("include.core.dbt_runner.subprocess.run", return_value=fake_proc):
                with self.assertRaises(RuntimeError):
                    run_dbt_command(
                        layer="silver",
                        entity="dom_test",
                        run_id="manual:123",
                        subcommand=["run"],
                        target="dbcau_prata",
                        selector="tag:dom_test",
                        tmp_base_dir=tmp,
                    )
                self.assertFalse((Path(tmp) / "silver" / "dom_test" / "manual_123").exists())


if __name__ == "__main__":
    unittest.main()
