{{ config(severity='warn', tags=['camada_ouro', 'mart_movimentacao']) }}

WITH fato_atual AS (
    SELECT COUNT(*) AS qtd_fato
    FROM {{ ref('fato_movimentacao') }}
    WHERE data_competencia = TRUNC(SYSDATE, 'MM')
      AND indicador_ativo_fim_mes = 1
),
prata_atual AS (
    SELECT COUNT(*) AS qtd_prata
    FROM {{ ref('dbaps_usuario') }}
    WHERE status_ativo = 'Sim'
      AND flag_registro_tecnico = 0
      AND flag_inclusao_futura = 0
)
SELECT
    f.qtd_fato,
    p.qtd_prata
FROM fato_atual f
CROSS JOIN prata_atual p
WHERE f.qtd_fato <> p.qtd_prata
