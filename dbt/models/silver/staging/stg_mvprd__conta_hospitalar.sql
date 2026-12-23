{{ config(materialized='view') }}

SELECT
    CAST(CD_CONTA_HOSPITALAR AS NUMBER(12, 0)) AS codigo_conta_hospitalar,
    CAST(CD_LOTE AS NUMBER(10, 0)) AS codigo_lote,
    CAST(DT_APRESENTACAO AS DATE) AS data_apresentacao,
    CAST(DT_INTERNACAO AS DATE) AS data_internacao,
    CAST(DT_ALTA AS DATE) AS data_alta,
    CAST(DT_ATENDIMENTO AS DATE) AS data_atendimento,
    CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
    CAST(CD_CONTRATO AS NUMBER(20, 0)) AS codigo_contrato,
    CAST(CD_MOTIVO AS NUMBER(8, 0)) AS codigo_motivo_glosa,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_conta_hospitalar') }}
