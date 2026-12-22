{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_LCTO_MENSALIDADE AS NUMBER(10, 0)) AS codigo_lancamento_mensalidade,
        {{ anular_sentinela(limpar_texto('DS_LCTO_MENSALIDADE', upper_case=true)) }} AS descricao_lancamento_mensalidade,
        UPPER(TRIM(TO_CHAR(TP_OPERACAO))) AS codigo_tipo_operacao,
        CASE
            WHEN TP_OPERACAO IS NULL THEN NULL
            WHEN UPPER(TRIM(TO_CHAR(TP_OPERACAO))) = 'C' THEN 'Crédito'
            WHEN UPPER(TRIM(TO_CHAR(TP_OPERACAO))) = 'D' THEN 'Débito'
            ELSE 'Não mapeado (' || TRIM(TO_CHAR(TP_OPERACAO)) || ')'
        END AS tipo_operacao,
        UPPER(TRIM(TO_CHAR(TP_LCTO_MENSALIDADE))) AS codigo_tipo_lancamento_mensalidade,
        UPPER(TRIM(TO_CHAR(TP_RECEITA))) AS tipo_receita_lancamento,
        {{ decode_sn('SN_QTD') }} AS indicador_lancamento_por_beneficiario,
        {{ decode_sn('SN_CONTABILIZA') }} AS indicador_contabiliza,
        {{ decode_sn('SN_PRORATA') }} AS indicador_prorata,
        {{ decode_sn('SN_INCIDE_PRORATA') }} AS indicador_incide_prorata,
        {{ decode_sn('SN_PERMITE_LANC_MANUAL') }} AS indicador_permite_lancamento_manual,
        {{ decode_sn('SN_ESTORNO_RECEITA') }} AS indicador_estorno_receita,
        {{ decode_sn('SN_DEVOLUCAO_CREDITO') }} AS indicador_devolucao_credito,
        {{ decode_sn('SN_ENVIA_RPC') }} AS indicador_envia_rpc,
        CAST(CD_ITEM_DESPESA AS NUMBER(10, 0)) AS codigo_item_despesa,
        CAST(CD_AGRUPAMENTO AS NUMBER(10, 0)) AS codigo_agrupamento,
        CAST(DT_INATIVACAO AS DATE) AS data_inativacao,
        CASE WHEN DT_INATIVACAO IS NULL THEN 'Sim' ELSE 'Não' END AS status_ativo,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_lcto_mensalidade') }}
)

SELECT
    codigo_lancamento_mensalidade,
    descricao_lancamento_mensalidade,
    codigo_tipo_operacao,
    tipo_operacao,
    codigo_tipo_lancamento_mensalidade,
    tipo_receita_lancamento,
    indicador_lancamento_por_beneficiario,
    indicador_contabiliza,
    indicador_prorata,
    indicador_incide_prorata,
    indicador_permite_lancamento_manual,
    indicador_estorno_receita,
    indicador_devolucao_credito,
    indicador_envia_rpc,
    codigo_item_despesa,
    codigo_agrupamento,
    data_inativacao,
    status_ativo,
    carregado_em,
    sistema_origem
FROM fonte
