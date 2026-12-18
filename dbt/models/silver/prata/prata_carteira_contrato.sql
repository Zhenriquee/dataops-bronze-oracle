{{ config(materialized='table') }}

SELECT
    cd_carteira_contrato,
    ds_carteira_contrato,
    cd_usuario,
    cd_multi_empresa,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__carteira_contrato') }}
