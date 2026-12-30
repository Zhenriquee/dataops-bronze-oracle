{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_prestador_sk', ['sk_prestador'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_prestador_cd', ['codigo_prestador'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_prestador,
    CAST(-1 AS NUMBER(14, 0)) AS codigo_prestador,
    'Não informado / Não aplicável' AS nome_prestador,
    'Não informado' AS nome_guerra_prestador,
    CAST(NULL AS VARCHAR2(20)) AS codigo_conselho_prestador,
    CAST(NULL AS VARCHAR2(20)) AS sigla_conselho,
    'Não informado' AS status_situacao_prestador,
    CAST(-1 AS NUMBER(2, 0)) AS codigo_tipo_prestador,
    'Não informado' AS nome_tipo_prestador,
    'Não informado' AS tipo_pessoa_prestador,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_grupo_prestador,
    CAST(NULL AS VARCHAR2(10)) AS codigo_unimed,
    'Não informado' AS nome_cidade,
    'NI' AS sigla_uf,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_prestador']) }} AS sk_prestador,
    codigo_prestador,
    nome_prestador,
    nome_guerra_prestador,
    codigo_conselho_prestador,
    sigla_conselho,
    status_situacao_prestador,
    codigo_tipo_prestador,
    nome_tipo_prestador,
    tipo_pessoa_prestador,
    codigo_grupo_prestador,
    codigo_unimed,
    nome_cidade,
    sigla_uf,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_prestador') }}
WHERE codigo_prestador <> -1
