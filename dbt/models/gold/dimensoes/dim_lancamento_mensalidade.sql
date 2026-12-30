{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_lcto_mens_sk', ['sk_lancamento_mensalidade'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_lcto_mens_cd', ['codigo_lancamento_mensalidade'], unique=true) }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_lancamento_mensalidade,
    CAST(-1 AS NUMBER(10, 0)) AS codigo_lancamento_mensalidade,
    'Não informado / Não aplicável' AS descricao_lancamento_mensalidade,
    'NI' AS codigo_tipo_operacao,
    'Não informado' AS tipo_operacao,
    'NI' AS codigo_tipo_lancamento_mensalidade,
    'Não informado' AS tipo_receita_lancamento,
    'Não informado' AS status_ativo,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_lancamento_mensalidade']) }} AS sk_lancamento_mensalidade,
    codigo_lancamento_mensalidade,
    descricao_lancamento_mensalidade,
    codigo_tipo_operacao,
    tipo_operacao,
    codigo_tipo_lancamento_mensalidade,
    tipo_receita_lancamento,
    status_ativo,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_lcto_mensalidade') }}
