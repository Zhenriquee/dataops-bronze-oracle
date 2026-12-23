{{ config(materialized='view') }}

SELECT
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    CAST(CD_PRESTADOR_TEM AS NUMBER(14, 0)) AS codigo_prestador_pai,
    {{ anular_sentinela(limpar_texto('NM_PRESTADOR', upper_case=true)) }} AS nome_prestador,
    {{ anular_sentinela(limpar_texto('NM_GUERRA', upper_case=true)) }} AS nome_guerra_prestador,
    {{ limpar_digitos('NR_CPF_CGC') }} AS numero_cpf_cnpj,
    {{ anular_sentinela(limpar_texto('DS_COD_CONSELHO', upper_case=true)) }} AS codigo_conselho_prestador,
    {{ anular_sentinela(limpar_texto('DS_CONSELHO', upper_case=true)) }} AS sigla_conselho,
    UPPER(TRIM(TO_CHAR(TP_SITUACAO))) AS codigo_situacao_prestador,
    CASE
        WHEN TP_SITUACAO IS NULL THEN NULL
        WHEN UPPER(TRIM(TO_CHAR(TP_SITUACAO))) = 'A' THEN 'Ativo'
        WHEN UPPER(TRIM(TO_CHAR(TP_SITUACAO))) = 'I' THEN 'Inativo'
        WHEN UPPER(TRIM(TO_CHAR(TP_SITUACAO))) = 'S' THEN 'Suspenso'
        WHEN UPPER(TRIM(TO_CHAR(TP_SITUACAO))) = 'B' THEN 'Benemérito com Produção'
        WHEN UPPER(TRIM(TO_CHAR(TP_SITUACAO))) = 'F' THEN 'Afastamento'
        ELSE 'Não mapeado (' || TRIM(TO_CHAR(TP_SITUACAO)) || ')'
    END AS status_situacao_prestador,
    CAST(CD_TIP_PRESTADOR AS NUMBER(2, 0)) AS codigo_tipo_prestador,
    UPPER(TRIM(TO_CHAR(TP_PRESTADOR))) AS codigo_tipo_pessoa_prestador,
    CASE
        WHEN TP_PRESTADOR IS NULL THEN NULL
        WHEN UPPER(TRIM(TO_CHAR(TP_PRESTADOR))) = 'F' THEN 'Pessoa Física'
        WHEN UPPER(TRIM(TO_CHAR(TP_PRESTADOR))) = 'J' THEN 'Pessoa Jurídica'
        ELSE 'Não mapeado (' || TRIM(TO_CHAR(TP_PRESTADOR)) || ')'
    END AS tipo_pessoa_prestador,
    CAST(CD_GRUPO_PRESTADOR AS NUMBER(10, 0)) AS codigo_grupo_prestador,
    UPPER(TRIM(TO_CHAR(CD_UNIMED))) AS codigo_unimed,
    CAST(CD_CONSELHO_PROFISSIONAL AS NUMBER(10, 0)) AS codigo_conselho_profissional,
    CAST(CD_CIDADE AS NUMBER(10, 0)) AS codigo_cidade_origem,
    {{ anular_sentinela(limpar_texto('DS_CIDADE', upper_case=true)) }} AS nome_cidade,
    UPPER(TRIM(TO_CHAR(NM_UF))) AS sigla_uf,
    {{ limpar_digitos('NR_CEP') }} AS numero_cep,
    CAST(DT_CADASTRO AS DATE) AS data_cadastro,
    CAST(DT_INATIVACAO AS DATE) AS data_inativacao,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_prestador') }}
