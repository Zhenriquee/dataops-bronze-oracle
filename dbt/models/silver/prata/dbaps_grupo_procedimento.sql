{{ config(materialized='table') }}

SELECT
    codigo_grupo_procedimento,
    descricao_grupo_procedimento,
    codigo_tipo_grupo_procedimento,
    codigo_grupo_procedimento_pai,
    descricao_grupo_procedimento_completa,
    indicador_obriga_honorario,
    indicador_obriga_uco,
    indicador_obriga_filme,
    indicador_permite_via_acesso,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__grupo_procedimento') }}
