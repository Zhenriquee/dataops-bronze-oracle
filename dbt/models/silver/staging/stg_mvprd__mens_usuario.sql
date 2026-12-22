{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MENS_USUARIO AS NUMBER(10, 0)) AS codigo_mensalidade_beneficiario,
        CAST(CD_MENS_CONTRATO AS NUMBER(13, 0)) AS codigo_mensalidade_contrato,
        CAST(CD_CONTRATO AS NUMBER(20, 0)) AS codigo_contrato,
        CAST(CD_MATRICULA AS NUMBER(20, 0)) AS codigo_beneficiario,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
        CAST(CD_EMPRESA AS NUMBER(8, 0)) AS codigo_empresa_cliente,
        {{ anular_sentinela(limpar_texto('CD_MAT_ALTERNATIVA', upper_case=true)) }} AS numero_carteira_beneficiario,
        {{ anular_sentinela(limpar_texto('NM_SEGURADO', upper_case=true)) }} AS nome_segurado,
        LPAD(TRIM(TO_CHAR(NR_MES)), 2, '0') AS numero_mes_competencia,
        TRIM(TO_CHAR(NR_ANO)) AS numero_ano_competencia,
        CAST(DT_VENCIMENTO AS DATE) AS data_vencimento,
        CAST(DT_NASCIMENTO AS DATE) AS data_nascimento,
        CAST(DT_VIGENCIA AS DATE) AS data_vigencia,
        CAST(DT_INICIO_COBERTURA AS DATE) AS data_inicio_cobertura,
        CASE
            WHEN DT_VENCIMENTO IS NOT NULL AND DT_NASCIMENTO IS NOT NULL
            THEN TRUNC(MONTHS_BETWEEN(CAST(DT_VENCIMENTO AS DATE), CAST(DT_NASCIMENTO AS DATE)) / 12)
            ELSE NULL
        END AS numero_idade_execucao,
        {{ decode_tp_usuario('TP_USUARIO') }} AS tipo_beneficiario,
        CAST(CD_GRUPO_FAIXA_ETARIA AS NUMBER(8, 0)) AS codigo_grupo_faixa_etaria,
        CAST(CD_FAIXA_ETARIA AS NUMBER(2, 0)) AS codigo_faixa_etaria,
        CAST(CD_CON_REC AS NUMBER(8, 0)) AS codigo_conta_receber,
        {{ decode_sn('SN_VL_MENSALIDADE_CHEIA') }} AS indicador_valor_mensalidade_cheia,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_mens_usuario') }}
)

SELECT
    codigo_mensalidade_beneficiario,
    codigo_mensalidade_contrato,
    codigo_contrato,
    codigo_beneficiario,
    codigo_plano,
    codigo_empresa_cliente,
    numero_carteira_beneficiario,
    nome_segurado,
    numero_mes_competencia,
    numero_ano_competencia,
    data_vencimento,
    data_nascimento,
    data_vigencia,
    data_inicio_cobertura,
    numero_idade_execucao,
    tipo_beneficiario,
    codigo_grupo_faixa_etaria,
    codigo_faixa_etaria,
    codigo_conta_receber,
    indicador_valor_mensalidade_cheia,
    carregado_em,
    sistema_origem
FROM fonte
