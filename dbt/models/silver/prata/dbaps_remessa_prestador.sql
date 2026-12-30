{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_remessa_pk', ['codigo_remessa'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_remessa,
    codigo_prestador,
    codigo_lote,
    data_apresentacao,
    codigo_situacao_remessa,
    numero_guia,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    numero_carteira_beneficiario_log,
    codigo_prestador_solicitante,
    codigo_cid,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__remessa_prestador') }}
WHERE data_apresentacao >= ADD_MONTHS(TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD'), -3)
