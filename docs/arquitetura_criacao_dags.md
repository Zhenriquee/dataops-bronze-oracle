# Arquitetura Unificada de Criação de DAGs (Bronze, Silver e Gold)

## 1. Visão Geral
O projeto utiliza **1 núcleo compartilhado** (`airflow/dags/include/core/`) e **3 loaders finos**:
* `bronze_dags.py` → lê `config/extractions/<banco>/*.yaml` (`BronzeDagFactory`)
* `silver_dags.py` → lê `config/silver_domains/*.yaml` (`SilverDagFactory`)
* `gold_dags.py` → lê `config/gold_marts/*.yaml` (`GoldDagFactory`)

Cada YAML é validado com **Pydantic v2** (`config_models.py`) e conectado via **Airflow Datasets** (`bronze://`, `silver://`, `gold://`), isolando execuções dbt em `/tmp/dbt_run/<camada>/<entidade>/<run_id>` com limpeza automática em `finally`.

## 2. Como Adicionar uma Nova DAG (Sem Copiar Python)
1. Gere o template YAML:
   ```bash
   python scripts/nova_dag.py bronze-dimensional <tabela> --banco mvprd --schema dbaps
   python scripts/nova_dag.py silver-domain <dominio>
   python scripts/nova_dag.py gold-mart <produto>
   ```
2. Preencha colunas/seletores dbt, ajuste `enabled: true` / `ativo: true` e adicione o source/modelo dbt correspondente.
3. Valide 100% offline antes de subir:
   ```bash
   python scripts/validar_dags.py
   ```
4. Sincronize Pools no container (se adicionou novo banco/pool):
   ```bash
   docker exec bronze_airflow_scheduler python /opt/airflow/scripts/sync_pools.py
   ```
