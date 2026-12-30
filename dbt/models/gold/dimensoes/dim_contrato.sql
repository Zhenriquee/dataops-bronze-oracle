{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_contrato_sk', ['sk_contrato'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_contrato_cd', ['codigo_contrato'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_contrato,
    CAST(-1 AS NUMBER(10, 0)) AS codigo_contrato,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_empresa_cliente,
    CAST(NULL AS NUMBER(4, 0)) AS codigo_empresa_operadora,
    CAST(NULL AS NUMBER(20, 0)) AS codigo_plano,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_carteira_contrato,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_municipio_oficial,
    'nao_aplicavel' AS descricao_metodo_resolucao_cidade,
    'NI' AS sigla_uf,
    'Não informado / Não aplicável' AS nome_contratante,
    'Não informado' AS status_ativo,
    'NI' AS tipo_contrato,
    'Não informado' AS indicador_auto_renovacao,
    'Não informado' AS indicador_remido,
    'Não informado' AS indicador_vitalicio,
    'Não informado' AS indicador_auto_gestao,
    'Não informado' AS indicador_cobranca_ativa,
    CAST(NULL AS DATE) AS data_venda,
    CAST(NULL AS DATE) AS data_vencimento_contrato,
    CAST(0 AS NUMBER(10, 0)) AS quantidade_beneficiarios_ativos,
    CAST(0 AS NUMBER(1, 0)) AS flag_contrato_sem_beneficiario_ativo,
    CAST(1 AS NUMBER(1, 0)) AS flag_registro_tecnico,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_contrato']) }} AS sk_contrato,
    codigo_contrato,
    codigo_empresa_cliente,
    codigo_empresa_operadora,
    codigo_plano,
    codigo_carteira_contrato,
    codigo_municipio_oficial,
    descricao_metodo_resolucao_cidade,
    sigla_uf,
    nome_contratante,
    status_ativo,
    tipo_contrato,
    indicador_auto_renovacao,
    indicador_remido,
    indicador_vitalicio,
    indicador_auto_gestao,
    indicador_cobranca_ativa,
    data_venda,
    data_vencimento_contrato,
    quantidade_beneficiarios_ativos,
    flag_contrato_sem_beneficiario_ativo,
    flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_contrato') }}
WHERE codigo_contrato <> -1
