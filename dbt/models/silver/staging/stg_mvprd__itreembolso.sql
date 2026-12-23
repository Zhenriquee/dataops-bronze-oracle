{{ config(materialized='view') }}

SELECT
    CAST(CD_REEMBOLSO AS NUMBER(13, 0)) AS codigo_reembolso,
    CAST(CD_ITREEMBOLSO AS NUMBER(8, 0)) AS codigo_item_reembolso,
    TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento,
    TRIM(TO_CHAR(CD_VIA_ACESSO)) AS codigo_via_acesso,
    TRIM(TO_CHAR(CD_ATI_MED)) AS codigo_atividade_medica,
    CAST(DT_REALIZACAO AS DATE) AS data_realizacao,
    CAST(NVL(QT_COBRADO, 0) AS NUMBER(16, 4)) AS quantidade_cobrada,
    CAST(NVL(VL_PROCEDIMENTO, 0) AS NUMBER(16, 4)) AS valor_procedimento,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_itreembolso') }}
