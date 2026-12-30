{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ix_prata_itmens_usu_lcto', ['codigo_mensalidade_beneficiario', 'codigo_lancamento_mensalidade']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_mensalidade_beneficiario,
    codigo_lancamento_mensalidade,
    valor_lancamento,
    valor_receita,
    valor_faturamento_antecipado,
    valor_prorata,
    valor_mensalidade_original,
    indicador_lancamento_manual,
    indicador_lancamento_geracao,
    indicador_pago,
    data_alteracao,
    imu.carregado_em,
    imu.sistema_origem
FROM {{ ref('stg_mvprd__itmens_usuario') }} imu
WHERE EXISTS (
    SELECT 1
    FROM {{ ref('dbaps_mens_usuario') }} mu
    WHERE mu.codigo_mensalidade_beneficiario = imu.codigo_mensalidade_beneficiario
)
