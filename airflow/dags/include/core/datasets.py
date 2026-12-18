"""Registro centralizado de URIs de Airflow Datasets para Bronze, Silver e Gold."""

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
    return f"bronze://{_normalize_slug(banco, 'banco')}/{_normalize_slug(tabela_bronze, 'tabela_bronze')}"


def silver_dataset_uri(dominio: str) -> str:
    """Retorna URI determinística: silver://<dominio>."""
    return f"silver://{_normalize_slug(dominio, 'dominio')}"


def gold_dataset_uri(produto: str) -> str:
    """Retorna URI determinística: gold://<produto>."""
    return f"gold://{_normalize_slug(produto, 'produto')}"


def bronze_dataset(banco: str, tabela_bronze: str) -> Dataset:
    """Instancia Airflow Dataset da camada Bronze."""
    return Dataset(bronze_dataset_uri(banco, tabela_bronze))


def silver_dataset(dominio: str) -> Dataset:
    """Instancia Airflow Dataset da camada Silver."""
    return Dataset(silver_dataset_uri(dominio))


def gold_dataset(produto: str) -> Dataset:
    """Instancia Airflow Dataset da camada Gold."""
    return Dataset(gold_dataset_uri(produto))
