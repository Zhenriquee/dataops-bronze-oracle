{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_municipio_sk', ['sk_municipio'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_municipio_cd', ['codigo_municipio'], unique=true) }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_municipio,
    CAST(-1 AS NUMBER(10, 0)) AS codigo_municipio,
    'NI' AS sigla_uf,
    'Não informado / Não aplicável' AS nome_municipio,
    'NAO INFORMADO' AS nome_regiao_saude,
    CAST(NULL AS VARCHAR2(7)) AS numero_ibge,
    CAST(0 AS NUMBER(1, 0)) AS flag_ibge_valido,
    CAST(0 AS NUMBER(1, 0)) AS flag_codigo_local,
    CAST(0 AS NUMBER(1, 0)) AS flag_duplicata_unificada,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_municipio']) }} AS sk_municipio,
    codigo_municipio,
    sigla_uf,
    nome_municipio,
    nome_regiao_saude,
    numero_ibge,
    flag_ibge_valido,
    flag_codigo_local,
    flag_duplicata_unificada,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_municipio') }}
