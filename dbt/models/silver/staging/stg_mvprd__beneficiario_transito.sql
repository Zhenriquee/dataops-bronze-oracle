{{ config(materialized='view') }}

SELECT
    CAST(CD_BENEFICIARIO_TRANSITO AS NUMBER(32, 0)) AS codigo_beneficiario_transito,
    TRIM(TO_CHAR(CD_UNIMED)) AS codigo_unimed,
    {{ anular_sentinela(limpar_texto('NM_SEGURADO', upper_case=true)) }} AS nome_segurado,
    {{ anular_sentinela(limpar_texto('CD_MATRICULA', upper_case=true)) }} AS numero_carteira_beneficiario,
    {{ limpar_digitos('NR_CPF') }} AS numero_cpf,
    UPPER(TRIM(TO_CHAR(CD_UF))) AS sigla_uf,
    {{ anular_sentinela(limpar_texto('NM_CIDADE', upper_case=true)) }} AS nome_cidade,
    CAST(DT_ATENDIMENTO AS DATE) AS data_atendimento,
    CAST(DT_ALTERACAO AS DATE) AS data_alteracao,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    TRIM(TO_CHAR(CD_PLANO)) AS codigo_plano,
    {{ anular_sentinela(limpar_texto('DS_PLANO', upper_case=true)) }} AS descricao_plano,
    {{ decode_tp_sexo('TP_SEXO') }} AS descricao_sexo,
    CAST(DT_NASCIMENTO AS DATE) AS data_nascimento,
    UPPER(TRIM(TO_CHAR(TP_ABRANGENCIA_GEOGRAFICA))) AS codigo_abrangencia_geografica,
    UPPER(TRIM(TO_CHAR(TP_BENEFICIARIO))) AS codigo_tipo_beneficiario,
    CAST(NR_IDADE AS NUMBER(3, 0)) AS numero_idade,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_beneficiario_transito') }}
