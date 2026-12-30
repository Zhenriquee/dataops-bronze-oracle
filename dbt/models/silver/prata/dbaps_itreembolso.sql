{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ix_prata_itreemb_proc', ['codigo_reembolso', 'codigo_procedimento']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_reembolso,
    codigo_item_reembolso,
    codigo_procedimento,
    codigo_via_acesso,
    codigo_atividade_medica,
    data_realizacao,
    quantidade_cobrada,
    valor_procedimento,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__itreembolso') }} ir
WHERE EXISTS (
    SELECT 1
    FROM {{ ref('dbaps_reembolso') }} r
    WHERE r.codigo_reembolso = ir.codigo_reembolso
)
