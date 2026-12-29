{{ config(materialized='table') }}

WITH base AS (
    SELECT
        TO_CHAR(CD_PROCEDIMENTO) AS codigo_procedimento_original,
        TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento_normalizado,
        CAST(CD_GRUPO_PROCEDIMENTO AS NUMBER(22, 0)) AS codigo_grupo_procedimento,
        {{ anular_sentinela(limpar_texto('DS_PROCEDIMENTO', upper_case=true)) }} AS descricao_procedimento,
        CAST(DT_INATIVACAO AS DATE) AS data_inativacao,
        CASE WHEN DT_INATIVACAO IS NULL THEN 'Sim' ELSE 'Não' END AS status_ativo,
        CASE
            WHEN TO_CHAR(CD_PROCEDIMENTO) <> TRIM(TO_CHAR(CD_PROCEDIMENTO)) THEN 1
            ELSE 0
        END AS flag_possui_espacos,
        COUNT(*) OVER (PARTITION BY TRIM(TO_CHAR(CD_PROCEDIMENTO))) AS quantidade_ocorrencias_trim,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_procedimento') }}
)

SELECT
    codigo_procedimento_original,
    codigo_procedimento_normalizado,
    codigo_grupo_procedimento,
    descricao_procedimento,
    data_inativacao,
    status_ativo,
    flag_possui_espacos,
    CASE WHEN quantidade_ocorrencias_trim > 1 THEN 1 ELSE 0 END AS flag_duplicado_pos_trim,
    quantidade_ocorrencias_trim,
    CASE
        WHEN quantidade_ocorrencias_trim > 1 AND flag_possui_espacos = 1 THEN 'Sim'
        ELSE 'Não'
    END AS descartado_na_prata,
    CASE
        WHEN quantidade_ocorrencias_trim > 1 AND flag_possui_espacos = 1
            THEN 'Código duplicado após TRIM e com espaços residuais (desconsiderado na Prata)'
        WHEN quantidade_ocorrencias_trim > 1 AND flag_possui_espacos = 0
            THEN 'Código limpo que possui homônimo com espaços na origem (mantido na Prata)'
        ELSE 'Código único na origem com espaços residuais (mantido na Prata após TRIM)'
    END AS justificativa_inconsistencia,
    carregado_em,
    sistema_origem
FROM base
WHERE quantidade_ocorrencias_trim > 1
   OR flag_possui_espacos = 1
