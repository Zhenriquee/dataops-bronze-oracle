"""Validador CLI 100% offline de YAMLs, linhagem de Datasets e seletores dbt."""

from __future__ import annotations

import sys
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent
DAGS_DIR = REPO_ROOT / "airflow" / "dags"
DBT_MODELS_DIR = REPO_ROOT / "dbt" / "models"
if not DAGS_DIR.exists():
    DAGS_DIR = Path("/opt/airflow/dags")
    DBT_MODELS_DIR = Path("/opt/airflow/dbt/models")
sys.path.insert(0, str(DAGS_DIR))

from include.core.lineage_validator import load_and_validate_lineage  # noqa: E402


def _collect_dbt_tags_and_models() -> tuple[set[str], set[str], set[str]]:
    tags: set[str] = set()
    models: set[str] = set()
    sources: set[str] = set()

    for sql_file in DBT_MODELS_DIR.rglob("*.sql"):
        models.add(sql_file.stem)

    for yml_file in DBT_MODELS_DIR.rglob("*.yml"):
        data = yaml.safe_load(yml_file.read_text(encoding="utf-8")) or {}
        for m in data.get("models", []) or []:
            models.add(m["name"])
            for t in (m.get("config") or {}).get("tags", []) or []:
                tags.add(t)
        for src in data.get("sources", []) or []:
            sname = src["name"]
            for tbl in src.get("tables", []) or []:
                sources.add(f"source:{sname}.{tbl['name']}")
    return tags, models, sources


def _check_selector(selector: str, tags: set[str], models: set[str], sources: set[str]) -> list[str]:
    missing: list[str] = []
    for group in selector.split():
        for token in group.split(","):
            if token.startswith("tag:"):
                tag = token.removeprefix("tag:")
                if tag not in tags:
                    missing.append(token)
            elif token.startswith("source:"):
                if token not in sources:
                    missing.append(token)
            elif token.startswith("path:"):
                rel_path = token.removeprefix("path:")
                if not (DBT_MODELS_DIR.parent / rel_path).exists():
                    missing.append(token)
            elif token not in models:
                missing.append(token)
    return missing


def main() -> int:
    config_root = DAGS_DIR / "config"
    report = load_and_validate_lineage(config_root)
    tags, models, sources = _collect_dbt_tags_and_models()

    errors: list[str] = []
    for cid, bcfg in report.bronze.items():
        src_sel = f"source:{bcfg.destino.source_dbt}.{bcfg.destino.tabela.lower()}"
        if src_sel not in sources:
            errors.append(f"Bronze '{cid}': source dbt ausente ({src_sel})")

    for dom, scfg in report.silver.items():
        for src in scfg.sources_bronze:
            if src not in sources:
                errors.append(f"Silver '{dom}': source dbt ausente ({src})")
        for m in _check_selector(scfg.dbt_selector, tags, models, sources):
            errors.append(f"Silver '{dom}': seletor dbt não encontrado ({m})")

    for prod, gcfg in report.gold.items():
        for sel in (gcfg.dbt_selector_dimensoes, gcfg.dbt_selector_fatos, gcfg.dbt_selector_testes):
            for m in _check_selector(sel, tags, models, sources):
                errors.append(f"Gold '{prod}': seletor dbt não encontrado ({m})")

    if errors:
        for err in errors:
            print(f"[ERRO] {err}", file=sys.stderr)
        return 1

    print(
        f"Validacao OK | Bronze={len(report.bronze)} Silver={len(report.silver)} "
        f"Gold={len(report.gold)} Datasets={len(report.outlets)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
