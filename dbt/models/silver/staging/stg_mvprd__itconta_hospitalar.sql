{{ config(materialized='view') }}

SELECT
    CAST(CD_CONTA_HOSPITALAR AS NUMBER(12, 0)) AS codigo_conta_hospitalar,
    CAST(CD_LANCAMENTO AS NUMBER(4, 0)) AS codigo_lancamento,
    TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento,
    CAST(DT_LANCAMENTO AS DATE) AS data_lancamento,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    CAST(CD_MOTIVO AS NUMBER(8, 0)) AS codigo_motivo_glosa,
    CAST(NVL(QT_COBRADO, 0) AS NUMBER(16, 4)) AS quantidade_cobrada,
    CAST(NVL(QT_PAGA, 0) AS NUMBER(16, 4)) AS quantidade_paga,
    CAST(NVL(VL_PAGO, 0) AS NUMBER(16, 4)) AS valor_pago,
    UPPER(TRIM(TO_CHAR(TP_SITUACAO))) AS codigo_situacao_item,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_itconta_hospitalar') }}
