{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_cart_contrato_sk', ['sk_carteira_contrato'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_cart_contrato_cd', ['codigo_carteira_contrato'], unique=true) }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_carteira_contrato,
    CAST(-1 AS NUMBER(10, 0)) AS codigo_carteira_contrato,
    'Não informado / Não aplicável' AS nome_carteira_contrato,
    CAST(NULL AS NUMBER(4, 0)) AS codigo_empresa_operadora,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_carteira_contrato']) }} AS sk_carteira_contrato,
    codigo_carteira_contrato,
    nome_carteira_contrato,
    codigo_empresa_operadora,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_carteira_contrato') }}
