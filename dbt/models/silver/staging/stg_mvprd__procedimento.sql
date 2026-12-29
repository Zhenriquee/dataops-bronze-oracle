{{ config(materialized='view') }}

WITH base AS (
    SELECT
        TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento,
        TO_CHAR(CD_PROCEDIMENTO) AS codigo_procedimento_original,
        CAST(CD_GRUPO_PROCEDIMENTO AS NUMBER(22, 0)) AS codigo_grupo_procedimento,
        CAST(CD_GRU_CARENCIA AS NUMBER(4, 0)) AS codigo_grupo_carencia,
        CAST(CD_GRU_DIREITO AS NUMBER(4, 0)) AS codigo_grupo_direito,
        {{ anular_sentinela(limpar_texto('DS_PROCEDIMENTO', upper_case=true)) }} AS descricao_procedimento,
        {{ decode_tp_sexo('TP_SEXO') }} AS descricao_sexo_permitido,
        UPPER(TRIM(TO_CHAR(TP_GUIA))) AS codigo_tipo_guia,
        TRIM(TO_CHAR(TP_NATUREZA)) AS codigo_natureza_procedimento,
        CAST(CD_ITEM_DESPESA AS NUMBER(5, 0)) AS codigo_item_despesa,
        CAST(DT_INATIVACAO AS DATE) AS data_inativacao,
        CASE WHEN DT_INATIVACAO IS NULL THEN 'Sim' ELSE 'Não' END AS status_ativo,
        UPPER(TRIM(TO_CHAR(TP_TABELA))) AS codigo_tipo_tabela,
        UPPER(TRIM(TO_CHAR(TP_ATO))) AS codigo_tipo_ato,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem,
        -- Em duplicidades após TRIM, desconsidera os códigos com espaços residuais
        -- (registros inconsistentes ficam visíveis em quarentena_procedimentos_inconsistentes).
        COUNT(*) OVER (PARTITION BY TRIM(TO_CHAR(CD_PROCEDIMENTO))) AS qtd_duplicados_trim
    FROM {{ source('bronze_mvprd', 'dbaps_procedimento') }}
)

SELECT
    codigo_procedimento,
    codigo_grupo_procedimento,
    codigo_grupo_carencia,
    codigo_grupo_direito,
    descricao_procedimento,
    descricao_sexo_permitido,
    codigo_tipo_guia,
    codigo_natureza_procedimento,
    codigo_item_despesa,
    data_inativacao,
    status_ativo,
    codigo_tipo_tabela,
    codigo_tipo_ato,
    carregado_em,
    sistema_origem
FROM base
WHERE qtd_duplicados_trim = 1
   OR codigo_procedimento_original = codigo_procedimento
