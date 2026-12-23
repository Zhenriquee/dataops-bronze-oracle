{{ config(materialized='view') }}

SELECT
    CAST(CD_GRUPO_PROCEDIMENTO AS NUMBER(22, 0)) AS codigo_grupo_procedimento,
    {{ anular_sentinela(limpar_texto('DS_GRUPO_PROCEDIMENTO', upper_case=true)) }} AS descricao_grupo_procedimento,
    UPPER(TRIM(TO_CHAR(TP_GRU_PRO))) AS codigo_tipo_grupo_procedimento,
    CAST(CD_GRUPO_PROCEDIMENTO_PAI AS NUMBER(22, 0)) AS codigo_grupo_procedimento_pai,
    {{ anular_sentinela(limpar_texto('DS_GRUPO_PROCED_COMPLETA', upper_case=true)) }} AS descricao_grupo_procedimento_completa,
    {{ decode_sn('SN_HONORARIO') }} AS indicador_obriga_honorario,
    {{ decode_sn('SN_UCO') }} AS indicador_obriga_uco,
    {{ decode_sn('SN_FILME') }} AS indicador_obriga_filme,
    {{ decode_sn('SN_VIA_ACESSO') }} AS indicador_permite_via_acesso,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_grupo_procedimento') }}
