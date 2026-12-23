{{ config(materialized='view') }}

SELECT
    CAST(CD_REEMBOLSO AS NUMBER(13, 0)) AS codigo_reembolso,
    CAST(DT_INCLUSAO AS DATE) AS data_inclusao,
    TRUNC(CAST(DT_INCLUSAO AS DATE), 'MM') AS data_competencia_inclusao,
    CAST(DT_ATENDIMENTO AS DATE) AS data_atendimento,
    CAST(CD_MATRICULA AS NUMBER(20, 0)) AS codigo_beneficiario,
    {{ anular_sentinela(limpar_texto('NR_CARTEIRA_BENEFICIARIO', upper_case=true)) }} AS numero_carteira_beneficiario,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    {{ anular_sentinela(limpar_texto('DS_CODIGO_CONSELHO', upper_case=true)) }} AS codigo_conselho_solicitante,
    {{ anular_sentinela(limpar_texto('DS_PRESTADOR', upper_case=true)) }} AS nome_prestador_reembolso,
    CASE
        WHEN UPPER(TRIM(TO_CHAR(TP_CARATER_ATENDIMENTO))) = 'U' THEN 'Urgência/Emergência'
        WHEN UPPER(TRIM(TO_CHAR(TP_CARATER_ATENDIMENTO))) = 'E' THEN 'Eletiva'
        ELSE 'Não Possui'
    END AS carater_atendimento,
    UPPER(TRIM(TO_CHAR(TP_INTERNACAO))) AS tipo_internacao,
    CAST(NR_GUIA AS NUMBER(20, 0)) AS numero_guia,
    TRIM(TO_CHAR(CD_UNIMED_ORIGEM)) AS codigo_unimed_origem,
    TRIM(TO_CHAR(CD_UNIMED_EXECUTORA)) AS codigo_unimed_executora,
    CAST(CD_CON_PAG AS NUMBER(10, 0)) AS codigo_conta_pagar,
    CAST(CD_TIP_PRESTADOR AS NUMBER(2, 0)) AS codigo_tipo_prestador,
    CAST(CD_ESPECIALIDADE AS NUMBER(4, 0)) AS codigo_especialidade,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_reembolso') }}
