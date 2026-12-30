{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_especialidade_sk', ['sk_especialidade'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_especialidade_cd', ['codigo_especialidade'], unique=true) }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_especialidade,
    CAST(-1 AS NUMBER(4, 0)) AS codigo_especialidade,
    'Não informado / Não aplicável' AS nome_especialidade,
    'Não informado' AS indicador_divulgacao,
    'Não informado' AS descricao_sexo_permitido,
    CAST(NULL AS NUMBER(3, 0)) AS idade_minima,
    CAST(NULL AS NUMBER(3, 0)) AS idade_maxima,
    CAST(0 AS NUMBER(1, 0)) AS flag_sem_limite_idade,
    CAST(NULL AS VARCHAR2(2000)) AS numero_cbos_consolidado,
    CAST(0 AS NUMBER(1, 0)) AS flag_cbos_divergente,
    CAST(NULL AS VARCHAR2(2)) AS codigo_ptu_especialidade,
    CAST(1 AS NUMBER(1, 0)) AS flag_registro_tecnico,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_especialidade']) }} AS sk_especialidade,
    codigo_especialidade,
    nome_especialidade,
    indicador_divulgacao,
    descricao_sexo_permitido,
    idade_minima,
    idade_maxima,
    flag_sem_limite_idade,
    numero_cbos_consolidado,
    flag_cbos_divergente,
    codigo_ptu_especialidade,
    flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_especialidade') }}
WHERE codigo_especialidade <> -1
