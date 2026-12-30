{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ix_prata_itmens_cont_lcto', ['codigo_lancamento_recebimento', 'codigo_mensalidade_contrato', 'codigo_lancamento_mensalidade']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_mensalidade_contrato,
    codigo_lancamento_mensalidade,
    codigo_lancamento_recebimento,
    indicador_lancamento_recebimento,
    codigo_plano,
    valor_lancamento,
    quantidade_lancamento,
    valor_receita,
    valor_faturamento_antecipado,
    valor_prorata,
    indicador_lancamento_geracao,
    indicador_lancamento_manual,
    indicador_forca_contabilizacao,
    tipo_receita,
    data_alteracao,
    imc.carregado_em,
    imc.sistema_origem
FROM {{ ref('stg_mvprd__itmens_contrato') }} imc
WHERE EXISTS (
    SELECT 1
    FROM {{ ref('dbaps_mens_contrato') }} mc
    WHERE mc.codigo_mensalidade_contrato = imc.codigo_mensalidade_contrato
)
