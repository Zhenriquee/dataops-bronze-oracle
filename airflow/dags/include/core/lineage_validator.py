"""Validador de linhagem completa (Bronze -> Silver -> Gold), ciclos e órfãos."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

from include.core.config_models import (
    BronzeExtractionConfig,
    GoldMartConfig,
    SilverDomainConfig,
    load_yaml_model,
)


@dataclass(frozen=True)
class LineageReport:
    bronze: dict[str, BronzeExtractionConfig]
    silver: dict[str, SilverDomainConfig]
    gold: dict[str, GoldMartConfig]
    outlets: dict[str, str]


def load_and_validate_lineage(config_root: str | Path) -> LineageReport:
    """Carrega todos os YAMLs ativos e valida unicidade, órfãos e ausência de ciclos."""
    root = Path(config_root)
    seen_dag_ids: dict[str, str] = {}
    outlets: dict[str, str] = {}

    bronze_configs: dict[str, BronzeExtractionConfig] = {}
    for path in sorted((root / "extractions").rglob("*.yaml")):
        cfg = load_yaml_model(path, BronzeExtractionConfig)
        if not cfg.enabled:
            continue
        _register_dag_and_outlet(cfg.dag_id, cfg.outlet_uri, str(path), seen_dag_ids, outlets)
        bronze_configs[cfg.id] = cfg

    silver_configs: dict[str, SilverDomainConfig] = {}
    silver_dir = root / "silver_domains"
    if silver_dir.exists():
        for path in sorted(silver_dir.glob("*.yaml")):
            cfg = load_yaml_model(path, SilverDomainConfig)
            if not cfg.ativo:
                continue
            _register_dag_and_outlet(cfg.dag_id, cfg.outlet_silver, str(path), seen_dag_ids, outlets)
            silver_configs[cfg.dominio] = cfg

    gold_configs: dict[str, GoldMartConfig] = {}
    gold_dir = root / "gold_marts"
    if gold_dir.exists():
        for path in sorted(gold_dir.glob("*.yaml")):
            cfg = load_yaml_model(path, GoldMartConfig)
            if not cfg.ativo:
                continue
            _register_dag_and_outlet(cfg.dag_id, cfg.outlet_gold, str(path), seen_dag_ids, outlets)
            gold_configs[cfg.produto] = cfg

    # Valida integridade referencial de todos os Datasets consumidos
    for dom, cfg in silver_configs.items():
        for uri in [*cfg.datasets_gatilho, *cfg.datasets_referencia]:
            if uri not in outlets:
                raise ValueError(f"Silver '{dom}' consome Dataset órfão/inativo: {uri}")
        for dep in cfg.dependencias_dominio:
            if dep not in silver_configs:
                raise ValueError(f"Silver '{dom}' referencia dependência inexistente/inativa: {dep}")

    for prod, cfg in gold_configs.items():
        for uri in [*cfg.datasets_gatilho, *cfg.datasets_referencia]:
            if uri not in outlets:
                raise ValueError(f"Gold '{prod}' consome Dataset órfão/inativo: {uri}")
        for dep in cfg.dependencias_dominio:
            if dep not in silver_configs and dep not in gold_configs:
                raise ValueError(f"Gold '{prod}' referencia dependência inexistente/inativa: {dep}")

    # Valida ausência de ciclos no grafo completo de Datasets (produtor -> consumidor)
    _assert_acyclic(silver_configs, gold_configs, outlets)
    return LineageReport(bronze=bronze_configs, silver=silver_configs, gold=gold_configs, outlets=outlets)


def _register_dag_and_outlet(
    dag_id: str,
    outlet_uri: str,
    source_path: str,
    seen_dag_ids: dict[str, str],
    outlets: dict[str, str],
) -> None:
    if dag_id in seen_dag_ids:
        raise ValueError(f"Conflito de dag_id '{dag_id}' entre {seen_dag_ids[dag_id]} e {source_path}")
    if outlet_uri in outlets:
        raise ValueError(f"Produtor duplicado para Dataset '{outlet_uri}': {outlets[outlet_uri]} e {dag_id}")
    seen_dag_ids[dag_id] = source_path
    outlets[outlet_uri] = dag_id


def _assert_acyclic(
    silver: dict[str, SilverDomainConfig],
    gold: dict[str, GoldMartConfig],
    outlets: dict[str, str],
) -> None:
    adj: dict[str, list[str]] = {}
    for cfg in silver.values():
        deps = [outlets[u] for u in [*cfg.datasets_gatilho, *cfg.datasets_referencia] if u in outlets]
        deps.extend(f"silver_{d}" for d in cfg.dependencias_dominio)
        adj[cfg.dag_id] = deps
    for cfg in gold.values():
        deps = [outlets[u] for u in [*cfg.datasets_gatilho, *cfg.datasets_referencia] if u in outlets]
        adj[cfg.dag_id] = deps

    state: dict[str, int] = {}

    def _dfs(node: str) -> None:
        st = state.get(node, 0)
        if st == 1:
            raise ValueError(f"Ciclo detectado na linhagem de DAGs envolvendo '{node}'.")
        if st == 2:
            return
        state[node] = 1
        for nxt in adj.get(node, []):
            _dfs(nxt)
        state[node] = 2

    for node in list(adj.keys()):
        _dfs(node)
