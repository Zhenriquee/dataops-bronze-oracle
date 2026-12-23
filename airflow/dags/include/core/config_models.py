"""Contratos Pydantic v2 para YAMLs das camadas Bronze, Silver e Gold."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any, Literal

import yaml
from pydantic import BaseModel, Field, field_validator, model_validator

from include.core.datasets import bronze_dataset_uri, gold_dataset_uri, silver_dataset_uri

_SNAKE_CASE = re.compile(r"^[a-z][a-z0-9_]*$")


def _validate_dbt_selector(selector: str, allow_plus: bool = False) -> str:
    sel = selector.strip()
    if not sel:
        raise ValueError("dbt_selector não pode ser vazio.")
    if not allow_plus and "+" in sel:
        raise ValueError(f"dbt_selector '{sel}' não pode conter '+' para evitar reconstrução cross-domain.")
    if sel in ("*", "all", "silver.*", "gold.*") and not allow_plus:
        raise ValueError(f"dbt_selector '{sel}' é amplo demais; use tag ou lista explícita.")
    return sel


class BronzeOrigemConfig(BaseModel):
    sistema: str
    schema_origem: str = Field(alias="schema")
    tabela: str

    model_config = {"populate_by_name": True}


class BronzeDestinoConfig(BaseModel):
    banco: str = "DBCAU"
    schema_env: str = "DBT_ORACLE_SCHEMA"
    tabela: str
    source_dbt: str = "bronze_mvprd"


class BronzeExtractionConfig(BaseModel):
    id: str
    enabled: bool = True
    dag_id: str
    description: str = ""
    schedule: str | None = "@daily"
    owner: str = "dataops"
    tipo_carga: Literal["dimensional", "fato"] = "dimensional"
    batch_size: int = 10000
    pool: str = "erp_mvprd_ro_pool"
    retries: int = 1
    retry_delay_minutes: int = 2
    execution_timeout_minutes: int = 30
    tags: list[str] = Field(default_factory=list)
    origem: BronzeOrigemConfig
    destino: BronzeDestinoConfig
    primary_key: list[str] = Field(default_factory=list)
    coluna_incremental: str | None = None
    data_inicio_carga: str | None = None
    lookback_dias: int = 2
    lookback_horas: int = 0
    janela_chunk_dias: int = 1
    formato_janela: Literal["date", "yyyymm"] = "date"
    estrategia_escrita: Literal["auto", "merge", "append", "delete_insert_janela"] = "auto"
    filtro_janela_sql: str | None = None
    colunas: list[str] = Field(min_length=1)

    @model_validator(mode="after")
    def _validate_strategy_fields(self) -> "BronzeExtractionConfig":
        if not self.dag_id.startswith("bronze_"):
            raise ValueError(f"dag_id Bronze deve iniciar com 'bronze_': {self.dag_id}")
        if self.tipo_carga == "dimensional" and not self.primary_key:
            raise ValueError(f"Extração dimensional '{self.id}' requer 'primary_key'.")
        if self.tipo_carga == "fato" and not self.coluna_incremental:
            raise ValueError(f"Extração fato '{self.id}' requer 'coluna_incremental'.")
        return self

    @property
    def outlet_uri(self) -> str:
        return bronze_dataset_uri(self.origem.sistema, self.destino.tabela)


class SilverDomainConfig(BaseModel):
    dominio: str
    ativo: bool = True
    owner: str = "dataops"
    descricao: str = ""
    tags: list[str] = Field(default_factory=list)
    pool: str = "dbcau_prata_pool"
    dbt_target: str = "dbcau_prata"
    dbt_threads: int = Field(default=2, ge=1, le=8)
    dbt_selector: str
    sources_bronze: list[str] = Field(default_factory=list)
    datasets_gatilho: list[str] = Field(min_length=1)
    datasets_referencia: list[str] = Field(default_factory=list)
    dependencias_dominio: list[str] = Field(default_factory=list)
    agendamento_fallback: str | None = None
    execution_timeout_minutos: int = Field(default=30, ge=1)
    outlet_silver: str

    @field_validator("dominio")
    @classmethod
    def _check_dominio(cls, v: str) -> str:
        slug = v.strip().lower()
        if not _SNAKE_CASE.match(slug):
            raise ValueError(f"dominio inválido (esperado snake_case): {v!r}")
        return slug

    @field_validator("dbt_selector")
    @classmethod
    def _check_selector(cls, v: str) -> str:
        return _validate_dbt_selector(v, allow_plus=False)

    @model_validator(mode="after")
    def _check_outlet(self) -> "SilverDomainConfig":
        expected = silver_dataset_uri(self.dominio)
        if self.outlet_silver.strip() != expected:
            raise ValueError(f"outlet_silver inválido: esperado '{expected}', obtido '{self.outlet_silver}'.")
        return self

    @property
    def dag_id(self) -> str:
        return f"silver_{self.dominio}"


class GoldMartConfig(BaseModel):
    produto: str
    ativo: bool = True
    owner: str = "dataops"
    descricao: str = ""
    tags: list[str] = Field(default_factory=list)
    pool: str = "dbcau_ouro_pool"
    dbt_target: str = "dbcau_ouro"
    dbt_threads: int = Field(default=4, ge=1, le=8)
    dbt_selector_dimensoes: str
    dbt_selector_fatos: str
    dbt_selector_testes: str
    dbt_vars: dict[str, Any] = Field(default_factory=dict)
    datasets_gatilho: list[str] = Field(min_length=1)
    datasets_referencia: list[str] = Field(default_factory=list)
    dependencias_dominio: list[str] = Field(default_factory=list)
    agendamento_fallback: str | None = None
    execution_timeout_minutos: int = Field(default=60, ge=1)
    outlet_gold: str

    @field_validator("produto")
    @classmethod
    def _check_produto(cls, v: str) -> str:
        slug = v.strip().lower()
        if not _SNAKE_CASE.match(slug):
            raise ValueError(f"produto inválido (esperado snake_case): {v!r}")
        return slug

    @field_validator("dbt_selector_dimensoes", "dbt_selector_fatos", "dbt_selector_testes")
    @classmethod
    def _check_selectors(cls, v: str) -> str:
        return _validate_dbt_selector(v, allow_plus=False)

    @model_validator(mode="after")
    def _check_outlet(self) -> "GoldMartConfig":
        expected = gold_dataset_uri(self.produto)
        if self.outlet_gold.strip() != expected:
            raise ValueError(f"outlet_gold inválido: esperado '{expected}', obtido '{self.outlet_gold}'.")
        return self

    @property
    def dag_id(self) -> str:
        return f"gold_{self.produto}"


def load_yaml_model(config_path: str | Path, model_cls: type[BaseModel]) -> Any:
    """Lê YAML do disco e valida contra o modelo Pydantic informado."""
    with open(config_path, "r", encoding="utf-8") as fp:
        data = yaml.safe_load(fp) or {}
    return model_cls.model_validate(data)
