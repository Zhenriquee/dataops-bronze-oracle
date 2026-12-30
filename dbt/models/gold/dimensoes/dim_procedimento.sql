{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_procedimento_sk', ['sk_procedimento'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_procedimento_cd', ['codigo_procedimento'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_procedimento,
    CAST('-1' AS VARCHAR2(12)) AS codigo_procedimento,
    'Não informado / Não aplicável' AS descricao_procedimento,
    CAST(-1 AS NUMBER(22, 0)) AS codigo_grupo_procedimento,
    'Não informado' AS descricao_grupo_procedimento,
    'NI' AS codigo_tipo_grupo_procedimento,
    'INDEFINIDO' AS tipo_procedimento,
    'Não informado' AS status_ativo,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_procedimento']) }} AS sk_procedimento,
    codigo_procedimento,
    descricao_procedimento,
    codigo_grupo_procedimento,
    descricao_grupo_procedimento,
    codigo_tipo_grupo_procedimento,
    tipo_procedimento,
    status_ativo,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_procedimento') }}
WHERE codigo_procedimento <> '-1'
