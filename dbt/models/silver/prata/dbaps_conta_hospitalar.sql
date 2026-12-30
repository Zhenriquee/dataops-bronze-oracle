{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_conta_hosp_pk', ['codigo_conta_hospitalar'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_conta_hospitalar,
    codigo_lote,
    data_apresentacao,
    data_internacao,
    data_alta,
    data_atendimento,
    codigo_plano,
    codigo_contrato,
    codigo_motivo_glosa,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__conta_hospitalar') }}
WHERE data_apresentacao >= ADD_MONTHS(TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD'), -3)
