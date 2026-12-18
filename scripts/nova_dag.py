"""Gerador CLI de YAMLs padronizados para Bronze, Silver e Gold."""

from __future__ import annotations

import argparse
from pathlib import Path
from string import Template

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMPLATES_DIR = Path(__file__).resolve().parent / "templates"
CONFIG_ROOT = REPO_ROOT / "airflow" / "dags" / "config"


def create_from_template(kind: str, nome: str, banco: str = "mvprd", schema: str = "dbaps", dominio_gatilho: str = "beneficiarios_contratos") -> Path:
    n = nome.strip().lower()
    b = banco.strip().lower()
    s = schema.strip().lower()

    if kind == "bronze-dimensional":
        tpl = TEMPLATES_DIR / "bronze_dimensional.yaml"
        dest = CONFIG_ROOT / "extractions" / b / f"{s}_{n}.yaml"
        mapping = {"banco": b, "BANCO": b.upper(), "schema": s, "SCHEMA": s.upper(), "tabela": n, "TABELA": n.upper()}
    elif kind == "bronze-fato":
        tpl = TEMPLATES_DIR / "bronze_fato.yaml"
        dest = CONFIG_ROOT / "extractions" / b / f"{s}_{n}.yaml"
        mapping = {"banco": b, "BANCO": b.upper(), "schema": s, "SCHEMA": s.upper(), "tabela": n, "TABELA": n.upper()}
    elif kind == "silver-domain":
        tpl = TEMPLATES_DIR / "silver_domain.yaml"
        dest = CONFIG_ROOT / "silver_domains" / f"{n}.yaml"
        mapping = {"nome": n, "banco": b, "schema": s, "tabela": n}
    elif kind == "gold-mart":
        tpl = TEMPLATES_DIR / "gold_mart.yaml"
        dest = CONFIG_ROOT / "gold_marts" / f"{n}.yaml"
        mapping = {"nome": n, "dominio_gatilho": dominio_gatilho}
    else:
        raise ValueError(f"Tipo inválido: {kind}")

    if dest.exists():
        raise FileExistsError(f"Arquivo já existe: {dest}")

    dest.parent.mkdir(parents=True, exist_ok=True)
    rendered = Template(tpl.read_text(encoding="utf-8")).substitute(mapping)
    dest.write_text(rendered, encoding="utf-8", newline="\n")
    return dest


def main() -> int:
    parser = argparse.ArgumentParser(description="Gera YAML padronizado de DAG a partir de template.")
    parser.add_argument("tipo", choices=["bronze-dimensional", "bronze-fato", "silver-domain", "gold-mart"])
    parser.add_argument("nome", help="Nome da tabela (Bronze), domínio (Silver) ou produto (Gold)")
    parser.add_argument("--banco", default="mvprd")
    parser.add_argument("--schema", default="dbaps")
    parser.add_argument("--dominio-gatilho", default="beneficiarios_contratos")
    args = parser.parse_args()

    out = create_from_template(args.tipo, args.nome, args.banco, args.schema, args.dominio_gatilho)
    print(f"YAML gerado (inativo): {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
