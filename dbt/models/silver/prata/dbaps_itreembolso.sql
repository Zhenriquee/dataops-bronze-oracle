{{ config(materialized='table') }}

SELECT
    codigo_reembolso,
    codigo_item_reembolso,
    codigo_procedimento,
    codigo_via_acesso,
    codigo_atividade_medica,
    data_realizacao,
    quantidade_cobrada,
    valor_procedimento,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__itreembolso') }}
