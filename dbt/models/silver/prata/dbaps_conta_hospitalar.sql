{{ config(materialized='table') }}

SELECT
    codigo_conta_hospitalar,
    codigo_lote,
    data_apresentacao,
    data_internacao,
    data_alta,
    data_atendimento,
    codigo_plano,
    codigo_contrato,
    codigo_motivo_glosa,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__conta_hospitalar') }}
