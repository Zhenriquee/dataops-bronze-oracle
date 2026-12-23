{{ config(materialized='view') }}

SELECT
    CAST(CD_REMESSA AS NUMBER(8, 0)) AS codigo_remessa,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    CAST(CD_LOTE AS NUMBER(8, 0)) AS codigo_lote,
    CAST(DT_APRESENTACAO AS DATE) AS data_apresentacao,
    UPPER(TRIM(TO_CHAR(TP_SITUACAO))) AS codigo_situacao_remessa,
    CAST(NR_GUIA AS NUMBER(20, 0)) AS numero_guia,
    CAST(CD_USUARIO AS NUMBER(20, 0)) AS codigo_beneficiario,
    {{ anular_sentinela(limpar_texto('NR_CARTEIRA_BENEFICIARIO', upper_case=true)) }} AS numero_carteira_beneficiario,
    {{ anular_sentinela(limpar_texto('NR_CARTEIRA_BENEFICIARIO_LOG', upper_case=true)) }} AS numero_carteira_beneficiario_log,
    CAST(CD_PRESTADOR_SOLICITANTE AS NUMBER(14, 0)) AS codigo_prestador_solicitante,
    UPPER(TRIM(TO_CHAR(CD_CID))) AS codigo_cid,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_remessa_prestador') }}
