{{ config(materialized='view') }}

SELECT
    CAST(CD_CARTEIRA_CONTRATO AS NUMBER(10, 0)) AS cd_carteira_contrato,
    {{ limpar_texto('DS_CARTEIRA_CONTRATO', upper_case=true) }} AS ds_carteira_contrato,
    {{ limpar_texto('CD_USUARIO', upper_case=true) }} AS cd_usuario,
    CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS cd_multi_empresa,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_carteira_contrato') }}
