# Validação de Índices, Estatísticas e EXPLAIN PLAN (`DBCAU`)

Este guia documenta como validar o ganho de performance e o uso efetivo dos índices criados pelo dbt nas camadas **Prata (`LAKE_PRATA`)** e **Ouro (`LAKE_OURO`)** no Oracle (`DBCAU`).

## 1. Pré-requisitos
1. Ter executado as DAGs da **Prata** (`silver_*`) e da **Ouro** (`gold_movimentacao`, `gold_receita`, `gold_despesa`) após o deploy das macros `oracle_create_index` e `oracle_gather_stats`.
2. Conectar no `DBCAU` via DBeaver (como `LAKE_OURO` ou usuário com leitura em `LAKE_OURO` / `LAKE_PRATA`).

## 2. Script de Validação
Execute o roteiro [validar_explain_plan_indices.sql](file:///C:/Users/luiz.fernandes/Desktop/dataops-bronze-oracle/scripts/validar_explain_plan_indices.sql) no DBeaver. Ele verifica:
1. **`user_indexes` e `user_tables`:** confirma se todos os índices `UX_*` e `IX_*` estão com `STATUS = 'VALID'` e se `LAST_ANALYZED` foi atualizado pela `DBMS_STATS.GATHER_TABLE_STATS`.
2. **Planos de execução (`DBMS_XPLAN.DISPLAY`) para as 3 Fatos:**
   * **`fato_despesa`:** espera-se `INDEX RANGE SCAN` em `IX_FATO_DESPESA_PLANO` (ou `UX_FATO_DESPESA_PK`) e `INDEX UNIQUE SCAN` nas dimensões (`UX_DIM_PLANO_SK`, `UX_DIM_PRESTADOR_SK`), sem `TABLE ACCESS FULL` nas dimensões grandes.
   * **`fato_receita`:** espera-se `INDEX RANGE SCAN` em `IX_FATO_RECEITA_PLANO` / `IX_FATO_RECEITA_CONTRATO` e `INDEX UNIQUE SCAN` nas dimensões.
   * **`fato_movimentacao`:** espera-se `INDEX RANGE SCAN` em `IX_FATO_MOV_PLANO` / `UX_FATO_MOVIMENTACAO_PK` e `INDEX UNIQUE SCAN` em `UX_DIM_PLANO_SK`.
   * **Janela incremental (`delete+insert`):** espera-se `INDEX RANGE SCAN` por `data_competencia` usando `UX_FATO_DESPESA_PK`.

## 3. Critérios de Aceite (QA)
* Zero índices com `STATUS = 'INVALID'` ou `UNUSABLE`.
* `LAST_ANALYZED` preenchido após a última execução das DAGs.
* Consultas com filtro de competência (`data_competencia`) utilizando acesso via índice (`INDEX RANGE SCAN` / `INDEX UNIQUE SCAN`) em vez de `TABLE ACCESS FULL` desnecessário.
* Tempos de carga incremental das DAGs `gold_*` estáveis (sem regressão).

## 4. Registro dos Resultados (Preencher após execução no `DBCAU`)

| Cenário / Consulta | Operação Principal (Antes) | Operação Principal (Depois) | Custo Estimado | Tempo (s) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `fato_despesa` (1 competência + plano/prestador) | `TABLE ACCESS FULL` | *(preencher após `DBMS_XPLAN`)* | - | - | Pendente |
| `fato_receita` (1 competência + contrato/plano) | `TABLE ACCESS FULL` | *(preencher após `DBMS_XPLAN`)* | - | - | Pendente |
| `fato_movimentacao` (1 competência + plano) | `TABLE ACCESS FULL` | *(preencher após `DBMS_XPLAN`)* | - | - | Pendente |
| `gold_despesa` (`dbt_run_fatos` incremental) | - | *(anotar duração no Airflow)* | - | - | Pendente |
