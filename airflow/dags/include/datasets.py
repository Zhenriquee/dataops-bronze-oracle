"""Registro centralizado de URIs de Airflow Datasets para Bronze e Prata."""

from __future__ import annotations

import re

from airflow.datasets import Dataset

_VALID_SLUG = re.compile(r"^[a-z][a-z0-9_]*$")


def _normalize_slug(value: str, field_name: str) -> str:
    slug = value.strip().lower()
    if not _VALID_SLUG.match(slug):
        raise ValueError(f"{field_name} inválido para Dataset URI (esperado snake_case): {value!r}")
    return slug


def bronze_dataset_uri(banco: str, tabela_bronze: str) -> str:
    """Retorna URI determinística: bronze://<banco>/<schema_origem>_<tabela_original>."""
    b = _normalize_slug(banco, "banco")
    t = _normalize_slug(tabela_bronze, "tabela_bronze")
    return f"bronze://{b}/{t}"


def silver_dataset_uri(dominio: str) -> str:
    """Retorna URI determinística: silver://<dominio>."""
    d = _normalize_slug(dominio, "dominio")
    return f"silver://{d}"


def bronze_dataset(banco: str, tabela_bronze: str) -> Dataset:
    """Instancia Airflow Dataset da camada Bronze."""
    return Dataset(bronze_dataset_uri(banco, tabela_bronze))


def silver_dataset(dominio: str) -> Dataset:
    """Instancia Airflow Dataset da camada Prata."""
    return Dataset(silver_dataset_uri(dominio))
