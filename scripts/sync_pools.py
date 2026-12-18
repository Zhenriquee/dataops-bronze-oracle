"""Sincroniza Pools declarativos de airflow/dags/config/airflow_pools.yaml no Airflow."""

from __future__ import annotations

import subprocess
from pathlib import Path

import yaml


def main() -> None:
    pools_file = Path(__file__).resolve().parent.parent / "airflow" / "dags" / "config" / "airflow_pools.yaml"
    if not pools_file.exists():
        pools_file = Path("/opt/airflow/dags/config/airflow_pools.yaml")

    data = yaml.safe_load(pools_file.read_text(encoding="utf-8")) or {}
    for pool in data.get("pools", []):
        name = pool["name"]
        slots = str(pool["slots"])
        desc = pool.get("description", "")
        subprocess.run(["airflow", "pools", "set", name, slots, desc], check=True)
        print(f"Pool sincronizado: {name} (slots={slots})")


if __name__ == "__main__":
    main()
