-- =============================================================================
-- Validação de Índices, Estatísticas e EXPLAIN PLAN (DBCAU - LAKE_OURO / LAKE_PRATA)
-- Executar no DBeaver conectado ao DBCAU (somente leitura + PLAN_TABLE)
-- =============================================================================

-- 1) Conferir índices válidos e última coleta de estatísticas no schema atual
SELECT table_name,
       index_name,
       uniqueness,
       status,
       num_rows,
       last_analyzed
FROM user_indexes
ORDER BY table_name, index_name;

SELECT table_name,
       num_rows,
       blocks,
       last_analyzed
FROM user_tables
ORDER BY table_name;

-- =============================================================================
-- 2) EXPLAIN PLAN: fato_despesa (filtro por competência + plano + prestador)
-- Esperado: INDEX RANGE SCAN em IX_FATO_DESPESA_PLANO / UX_FATO_DESPESA_PK
--           + INDEX UNIQUE SCAN em UX_DIM_PLANO_SK / UX_DIM_PRESTADOR_SK
-- =============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'QA_FATO_DESPESA' FOR
SELECT p.nome_plano,
       pr.nome_prestador,
       COUNT(*) AS qtd_itens,
       SUM(f.valor_pago) AS total_pago
FROM LAKE_OURO.fato_despesa f
INNER JOIN LAKE_OURO.dim_plano p
    ON p.sk_plano = f.sk_plano
INNER JOIN LAKE_OURO.dim_prestador pr
    ON pr.sk_prestador = f.sk_prestador_executante
WHERE f.data_competencia = DATE '2026-11-01'
  AND f.sk_plano <> '-1'
GROUP BY p.nome_plano, pr.nome_prestador;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'QA_FATO_DESPESA', 'TYPICAL'));

-- =============================================================================
-- 3) EXPLAIN PLAN: fato_receita (filtro por competência + contrato + plano)
-- Esperado: INDEX RANGE SCAN em IX_FATO_RECEITA_PLANO / IX_FATO_RECEITA_CONTRATO
-- =============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'QA_FATO_RECEITA' FOR
SELECT c.nome_contratante,
       p.nome_plano,
       SUM(f.valor_total) AS receita_total
FROM LAKE_OURO.fato_receita f
INNER JOIN LAKE_OURO.dim_contrato c
    ON c.sk_contrato = f.sk_contrato
INNER JOIN LAKE_OURO.dim_plano p
    ON p.sk_plano = f.sk_plano
WHERE f.data_competencia = DATE '2026-11-01'
GROUP BY c.nome_contratante, p.nome_plano;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'QA_FATO_RECEITA', 'TYPICAL'));

-- =============================================================================
-- 4) EXPLAIN PLAN: fato_movimentacao (filtro por competência + plano)
-- Esperado: INDEX RANGE SCAN em IX_FATO_MOV_PLANO / UX_FATO_MOVIMENTACAO_PK
-- =============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'QA_FATO_MOV' FOR
SELECT p.nome_plano,
       f.status_competencia,
       COUNT(*) AS qtd_vidas
FROM LAKE_OURO.fato_movimentacao f
INNER JOIN LAKE_OURO.dim_plano p
    ON p.sk_plano = f.sk_plano
WHERE f.data_competencia = DATE '2026-11-01'
GROUP BY p.nome_plano, f.status_competencia;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'QA_FATO_MOV', 'TYPICAL'));

-- =============================================================================
-- 5) EXPLAIN PLAN: DELETE incremental do dbt (delete+insert) na fato_despesa
-- Esperado: INDEX RANGE SCAN em UX_FATO_DESPESA_PK
-- =============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'QA_DELETE_INC' FOR
SELECT COUNT(*)
FROM LAKE_OURO.fato_despesa
WHERE data_competencia >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12);

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'QA_DELETE_INC', 'TYPICAL'));
