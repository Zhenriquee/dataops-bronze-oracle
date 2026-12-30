{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_mens_usu_pk', ['codigo_mensalidade_beneficiario'], unique=true) }}",
            "{{ oracle_create_index('ix_prata_mens_usu_cont_ben', ['codigo_mensalidade_contrato', 'codigo_beneficiario']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_mensalidade_beneficiario,
    codigo_mensalidade_contrato,
    codigo_contrato,
    codigo_beneficiario,
    codigo_plano,
    codigo_empresa_cliente,
    numero_carteira_beneficiario,
    nome_segurado,
    numero_mes_competencia,
    numero_ano_competencia,
    data_vencimento,
    data_nascimento,
    data_vigencia,
    data_inicio_cobertura,
    numero_idade_execucao,
    tipo_beneficiario,
    codigo_grupo_faixa_etaria,
    codigo_faixa_etaria,
    codigo_conta_receber,
    indicador_valor_mensalidade_cheia,
    mu.carregado_em,
    mu.sistema_origem
FROM {{ ref('stg_mvprd__mens_usuario') }} mu
WHERE EXISTS (
    SELECT 1
    FROM {{ ref('dbaps_mens_contrato') }} mc
    WHERE mc.codigo_mensalidade_contrato = mu.codigo_mensalidade_contrato
)
