{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MENS_USUARIO AS NUMBER(10, 0)) AS codigo_mensalidade_beneficiario,
        CAST(CD_LCTO_MENSALIDADE AS NUMBER(10, 0)) AS codigo_lancamento_mensalidade,
        CAST(NVL(VL_LANCAMENTO, 0) AS NUMBER(16, 4)) AS valor_lancamento,
        CAST(NVL(VL_RECEITA, 0) AS NUMBER(14, 2)) AS valor_receita,
        CAST(NVL(VL_FATURAMENTO_ANTECIPADO, 0) AS NUMBER(14, 2)) AS valor_faturamento_antecipado,
        CAST(NVL(VL_PRORATA, 0) AS NUMBER(14, 2)) AS valor_prorata,
        CAST(NVL(VL_MENSALIDADE_ORIGINAL, 0) AS NUMBER(16, 4)) AS valor_mensalidade_original,
        {{ decode_sn('SN_LCTO_MANUAL') }} AS indicador_lancamento_manual,
        {{ decode_sn('SN_LCTO_GERACAO') }} AS indicador_lancamento_geracao,
        {{ decode_sn('SN_PAGO') }} AS indicador_pago,
        CAST(DT_ALTERACAO AS DATE) AS data_alteracao,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_itmens_usuario') }}
)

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
FROM fonte
