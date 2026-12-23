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
