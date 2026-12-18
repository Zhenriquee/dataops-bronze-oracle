"""Testes unitários do registro de Datasets, contratos YAML e grafo acíclico da camada Prata."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

DAGS_DIR = Path(__file__).resolve().parent.parent / "airflow" / "dags"
if not DAGS_DIR.exists():
    DAGS_DIR = Path("/opt/airflow/dags")
sys.path.insert(0, str(DAGS_DIR))

from include.datasets import bronze_dataset_uri, silver_dataset_uri  # noqa: E402
from include.silver_dag_factory import load_silver_domain_spec, validate_silver_domain_graph  # noqa: E402


class TestSilverDomains(unittest.TestCase):
    def test_dataset_uris_deterministic(self):
        self.assertEqual(bronze_dataset_uri("MVPRD", "DBAPS_USUARIO"), "bronze://mvprd/dbaps_usuario")
        self.assertEqual(silver_dataset_uri("beneficiarios_contratos"), "silver://beneficiarios_contratos")
        with self.assertRaises(ValueError):
            silver_dataset_uri("dominio-invalido")

    def test_load_and_validate_real_silver_domain_graph(self):
        domains_dir = DAGS_DIR / "config" / "silver_domains"
        specs = validate_silver_domain_graph(domains_dir)
        self.assertEqual(
            set(specs.keys()),
            {"referencias_geograficas", "produtos_planos", "rede_especialidades", "beneficiarios_contratos"},
        )
        for dom, spec in specs.items():
            self.assertNotIn("+", spec.dbt_selector)
            self.assertEqual(spec.outlet_silver, f"silver://{dom}")

    def test_cycle_detection_raises_value_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            (p / "dom_a.yaml").write_text(
                "dominio: dom_a\nativo: true\ndbt_target: dbcau_prata\ndbt_selector: tag:dom_a\n"
                "datasets_gatilho: ['bronze://mvprd/a']\ndependencias_dominio: ['dom_b']\n"
                "outlet_silver: silver://dom_a\n",
                encoding="utf-8",
            )
            (p / "dom_b.yaml").write_text(
                "dominio: dom_b\nativo: true\ndbt_target: dbcau_prata\ndbt_selector: tag:dom_b\n"
                "datasets_gatilho: ['bronze://mvprd/b']\ndependencias_dominio: ['dom_a']\n"
                "outlet_silver: silver://dom_b\n",
                encoding="utf-8",
            )
            with self.assertRaises(ValueError):
                validate_silver_domain_graph(p)

    def test_selector_with_plus_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            yaml_path = Path(tmp) / "bad.yaml"
            yaml_path.write_text(
                "dominio: dom_x\nativo: true\ndbt_target: dbcau_prata\ndbt_selector: +tag:dom_x\n"
                "datasets_gatilho: ['bronze://mvprd/x']\noutlet_silver: silver://dom_x\n",
                encoding="utf-8",
            )
            with self.assertRaises(ValueError):
                load_silver_domain_spec(yaml_path)


if __name__ == "__main__":
    unittest.main()
