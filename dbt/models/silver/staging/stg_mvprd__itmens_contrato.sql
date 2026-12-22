{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MENS_CONTRATO AS NUMBER(13, 0)) AS codigo_mensalidade_contrato,
        CAST(CD_LCTO_MENSALIDADE AS NUMBER(10, 0)) AS codigo_lancamento_mensalidade,
        UPPER(TRIM(TO_CHAR(SN_LCTO_RECEBIMENTO))) AS codigo_lancamento_recebimento,
        {{ decode_sn('SN_LCTO_RECEBIMENTO') }} AS indicador_lancamento_recebimento,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
        CAST(NVL(VL_LANCAMENTO, 0) AS NUMBER(16, 4)) AS valor_lancamento,
        CAST(NVL(QT_LANCAMENTO, 0) AS NUMBER(10, 0)) AS quantidade_lancamento,
        CAST(NVL(VL_RECEITA, 0) AS NUMBER(14, 2)) AS valor_receita,
        CAST(NVL(VL_FATURAMENTO_ANTECIPADO, 0) AS NUMBER(14, 2)) AS valor_faturamento_antecipado,
        CAST(NVL(VL_PRORATA, 0) AS NUMBER(14, 2)) AS valor_prorata,
        {{ decode_sn('SN_LCTO_GERACAO') }} AS indicador_lancamento_geracao,
        {{ decode_sn('SN_MANUAL') }} AS indicador_lancamento_manual,
        {{ decode_sn('SN_FORCA_CONTABILIZACAO') }} AS indicador_forca_contabilizacao,
        UPPER(TRIM(TO_CHAR(TP_RECEITA))) AS tipo_receita,
        CAST(DT_ALTERACAO AS DATE) AS data_alteracao,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_itmens_contrato') }}
)

SELECT
    codigo_mensalidade_contrato,
    codigo_lancamento_mensalidade,
    codigo_lancamento_recebimento,
    indicador_lancamento_recebimento,
    codigo_plano,
    valor_lancamento,
    quantidade_lancamento,
    valor_receita,
    valor_faturamento_antecipado,
    valor_prorata,
    indicador_lancamento_geracao,
    indicador_lancamento_manual,
    indicador_forca_contabilizacao,
    tipo_receita,
    data_alteracao,
    carregado_em,
    sistema_origem
FROM fonte
