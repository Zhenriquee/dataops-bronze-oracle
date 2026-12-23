{{ config(materialized='view') }}

SELECT
    CAST(NR_GUIA AS NUMBER(20, 0)) AS numero_guia,
    UPPER(TRIM(TO_CHAR(TP_GUIA))) AS tipo_guia,
    CAST(CD_MATRICULA AS NUMBER(20, 0)) AS codigo_beneficiario,
    {{ anular_sentinela(limpar_texto('NR_CARTEIRA_BENEFICIARIO', upper_case=true)) }} AS numero_carteira_beneficiario,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    CAST(CD_PRESTADOR_EXECUTOR AS NUMBER(14, 0)) AS codigo_prestador_executor,
    CAST(CD_PRESTADOR_SOLICITANTE AS NUMBER(14, 0)) AS codigo_prestador_solicitante,
    CAST(CD_PRESTADOR_SOLICITADO AS NUMBER(22, 0)) AS codigo_prestador_solicitado,
    {{ anular_sentinela(limpar_texto('NR_REG_CONSELHO_PROF_SOLIC', upper_case=true)) }} AS numero_registro_conselho_solicitante,
    {{ anular_sentinela(limpar_texto('NM_PROFISSIONAL_SOLICITANTE', upper_case=true)) }} AS nome_profissional_solicitante,
    CAST(DT_EMISSAO AS DATE) AS data_emissao,
    CAST(DT_VENCIMENTO AS DATE) AS data_vencimento,
    CAST(CD_ESPECIALIDADE AS NUMBER(4, 0)) AS codigo_especialidade,
    CAST(CD_TIPO_ATENDIMENTO AS NUMBER(2, 0)) AS codigo_tipo_atendimento,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_guia') }}
