{{ config(materialized='table') }}

SELECT
    codigo_mensalidade_beneficiario,
    codigo_lancamento_mensalidade,
    valor_lancamento,
    valor_receita,
    valor_faturamento_antecipado,
    valor_prorata,
    valor_mensalidade_original,
    indicador_lancamento_manual,
    indicador_lancamento_geracao,
    indicador_pago,
    data_alteracao,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__itmens_usuario') }}
