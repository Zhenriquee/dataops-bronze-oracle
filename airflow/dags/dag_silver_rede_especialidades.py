"""DAG Prata (airflow DAG) do domínio rede_especialidades."""

from pathlib import Path

from include.silver_dag_factory import SilverDagFactory, validate_silver_domain_graph

_SPECS = validate_silver_domain_graph(Path(__file__).resolve().parent / "config" / "silver_domains")
if "rede_especialidades" in _SPECS:
    dag = SilverDagFactory.create_dag(_SPECS["rede_especialidades"])
