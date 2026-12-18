"""DAG Prata (airflow DAG) do domínio referencias_geograficas."""

from pathlib import Path

from include.silver_dag_factory import SilverDagFactory, validate_silver_domain_graph

_SPECS = validate_silver_domain_graph(Path(__file__).resolve().parent / "config" / "silver_domains")
if "referencias_geograficas" in _SPECS:
    dag = SilverDagFactory.create_dag(_SPECS["referencias_geograficas"])
