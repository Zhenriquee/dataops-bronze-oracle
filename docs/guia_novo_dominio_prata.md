# Guia: Como Criar um Novo Domínio na Camada Prata (Airflow Datasets + dbt)

## 1. Mapeamento no Catálogo Offline (`especialista-catalogo-banco`)
1. Consulte PKs, FKs de entrada/saída e módulos das tabelas candidatas usando `consultar_catalogo.py` (100% offline).
2. **Regra anti-ciclo:** tabelas com dependência bidirecional (ex.: `CONTRATO ↔ USUARIO`) devem permanecer **no mesmo domínio**.
3. **Isolamento:** tabelas sem FKs para outros domínios do lote (ex.: `ESPECIALIDADE`) devem ficar em domínio próprio.

## 2. Criar Modelos dbt com Tags de Domínio
1. Crie `dbt/models/silver/{staging,intermediate,prata}/<modelo>.{sql,yml}` (sempre 1 `.sql` + 1 `.yml` por modelo).
2. Adicione a tag do domínio em cada `.yml`:
   ```yaml
   config:
     tags: ['dominio_<nome_do_dominio>']
   ```
3. Classifique testes: `severity: error` para invariantes (PK, `carregado_em`, `sistema_origem`, ausência de senhas) e `severity: warn` para anomalias legadas.

## 3. Declarar o YAML do Domínio (`airflow/dags/config/silver_domains/<dominio>.yaml`)
* Defina `dominio`, `dbt_selector: "tag:dominio_<dominio>"` (proibido usar `+`), `pool: "dbcau_prata_pool"`, `sources_bronze`, `datasets_gatilho` (disparo AND), `datasets_referencia` (lidos no SQL sem travar o disparo) e `outlet_silver: "silver://<dominio>"`.
* Valide que `dependencias_dominio` não cria ciclo.

## 4. Criar o Entrypoint Fino (`airflow/dags/dag_silver_<dominio>.py`)
Reutilize `SilverDagFactory` e `validate_silver_domain_graph` sem duplicar código Python.

## 5. Validação Local
1. `python tests/test_silver_domains.py -v` (schema e anti-ciclo);
2. `airflow dags list-import-errors` (zero erros);
3. `dbt parse --target dbcau_prata` e `dbt build --select tag:dominio_<dominio> --target dbcau_prata`;
4. Versione com 1 commit individual por arquivo (`especialista-git-github`).
