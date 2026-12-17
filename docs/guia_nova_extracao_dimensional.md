# Guia Passo a Passo: Nova Extração Bronze (Tabela Dimensional)

Este guia descreve o fluxo oficial para adicionar uma nova tabela dimensional (cadastro/referência) na camada **Bronze** (`AIRFLOW_ERP_RO` na origem → `LAKE_BRONZE` no `DBCAU`).

---

## 1. Consultar a Estrutura Real no Catálogo Offline (`especialista-catalogo-banco`)

Antes de escrever qualquer YAML, consulte o catálogo SQLite offline do banco correspondente (`mvprd`, `prd`, `infomed` ou `piramide`) — **nunca** consulte produção diretamente para levantar metadados:

```bash
python .agents/skills/especialista-catalogo-banco/scripts/consultar_catalogo.py tabela mvprd NOME_DA_TABELA --owner OWNER
```

Anote:
* `OWNER` e `NOME_DA_TABELA` exatos;
* Chave primária (`PK` / índice único) para o `primary_key`;
* Colunas a extrair (sem `SELECT *`).

---

## 2. Criar o Manifesto YAML Individual da Tabela

Crie um arquivo em `airflow/dags/config/extractions/<sistema>/<schema>_<tabela>.yaml` (ex.: `airflow/dags/config/extractions/mvprd/dbaps_contrato.yaml`):

```yaml
id: "mvprd_dbaps_contrato"
enabled: true
dag_id: "bronze_mvprd_dbaps_contrato"
description: "Extração dimensional MVPRD.DBAPS.CONTRATO -> DBCAU (LAKE_BRONZE.dbaps_contrato)."
schedule: "@daily"
tipo_carga: "dimensional"
batch_size: 10000
tags: ["bronze", "mvprd", "dimensional", "contrato"]

origem:
  sistema: "MVPRD"
  schema: "DBAPS"
  tabela: "CONTRATO"

destino:
  banco: "DBCAU"
  schema_env: "DBT_ORACLE_SCHEMA"
  tabela: "dbaps_contrato"
  source_dbt: "bronze_mvprd"

primary_key:
  - "CD_CONTRATO"

colunas:
  - "CD_CONTRATO"
  - "DS_CONTRATO"
  # ... demais colunas confirmadas no catálogo
```

A estratégia `dimensional` executa **Upsert idempotente (`MERGE INTO`)** usando `primary_key`:
* Insere registros novos com `carregado_em = SYSTIMESTAMP` e `sistema_origem`.
* Atualiza somente registros em que alguma coluna mudou (comparação `NULL`-safe via `DECODE` / `DBMS_LOB.COMPARE`), preservando o `carregado_em` original dos registros inalterados.

---

## 3. Registro Automático na DAG Factory (`airflow/dags/bronze_dags.py`)

**Não é necessário criar nenhum arquivo `.py` novo.**  
O arquivo único `airflow/dags/bronze_dags.py` lê automaticamente todos os YAMLs com `enabled: true` em `config/extractions/**/*.yaml` e instancia uma DAG isolada via `BronzeDagFactory` (`retries=1`, `retry_delay=2m`, `catchup=False`, `max_active_runs=1`).

---

## 4. Criar o Arquivo YAML Individual do Source no dbt

Crie **1 arquivo `.yml` por tabela** em `dbt/models/bronze/_<sistema>__<schema>_<tabela>.yml` (ex.: `dbt/models/bronze/_mvprd__dbaps_contrato.yml`), mantendo o mesmo `name: bronze_mvprd` para merge nativo no dbt:

```yaml
version: 2

sources:
  - name: bronze_mvprd
    description: "Tabelas da camada Bronze no Datalake (DBCAU) extraídas de MVPRD via Airflow."
    schema: "{{ env_var('LAKE_BRONZE_USER', 'LAKE_BRONZE') }}"
    tables:
      - name: dbaps_contrato
        description: "Cópia fiel (upsert idempotente por PK) de MVPRD.DBAPS.CONTRATO no DBCAU."
        loaded_at_field: carregado_em
        freshness:
          warn_after: { count: 24, period: hour }
        columns:
          - name: CD_CONTRATO
            tests:
              - unique
              - not_null
          - name: carregado_em
            tests:
              - not_null
          - name: sistema_origem
            tests:
              - not_null
```

---

## 5. Validar Localmente (Antes do Commit)

1. **Parse da DAG no Airflow:**
   ```bash
   docker compose exec airflow-scheduler airflow dags list-import-errors
   docker compose exec airflow-scheduler airflow tasks list bronze_mvprd_dbaps_contrato --tree
   ```
2. **Parse, freshness e testes no dbt:**
   ```bash
   docker compose exec -w /opt/airflow/dbt airflow-webserver dbt parse --target dbcau --quiet
   docker compose exec -w /opt/airflow/dbt airflow-webserver dbt source freshness --select source:bronze_mvprd.dbaps_contrato --target dbcau
   docker compose exec -w /opt/airflow/dbt airflow-webserver dbt test --select source:bronze_mvprd.dbaps_contrato --target dbcau
   ```
3. **Execução na UI/CLI do Airflow:** dispare a DAG `bronze_mvprd_dbaps_contrato` e confirme a criação de `LAKE_BRONZE.DBAPS_CONTRATO` apenas com as colunas originais + `CARREGADO_EM` e `SISTEMA_ORIGEM`.

---

## 6. Versionamento no Git (`especialista-git-github`)

Execute **1 commit individual por arquivo** (manifesto YAML e arquivo `.yml` do dbt), sempre sem incluir `.env` ou `.agents/`:

```bash
git add -- airflow/dags/config/extractions/mvprd/dbaps_contrato.yaml
git commit -m "feat(extractions): adiciona manifesto dimensional dbaps_contrato"

git add -- dbt/models/bronze/_mvprd__dbaps_contrato.yml
git commit -m "feat(bronze): declara source dbaps_contrato com testes unique e not_null"
```
