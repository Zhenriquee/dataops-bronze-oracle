{{ config(materialized='view') }}

SELECT
    TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento,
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
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_procedimento') }}
