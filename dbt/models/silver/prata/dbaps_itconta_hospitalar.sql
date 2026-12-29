{{ config(materialized='table') }}

SELECT
    codigo_conta_hospitalar,
    codigo_lancamento,
    codigo_procedimento,
    data_lancamento,
    codigo_prestador,
    codigo_motivo_glosa,
    quantidade_cobrada,
    quantidade_paga,
    valor_pago,
    codigo_situacao_item,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__itconta_hospitalar') }}
WHERE data_lancamento >= ADD_MONTHS(TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD'), -3)
