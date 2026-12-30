{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_reembolso_pk', ['codigo_reembolso'], unique=true) }}",
            "{{ oracle_create_index('ix_prata_reembolso_comp', ['data_competencia_inclusao']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_reembolso,
    data_inclusao,
    data_competencia_inclusao,
    data_atendimento,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    codigo_prestador,
    codigo_conselho_solicitante,
    nome_prestador_reembolso,
    carater_atendimento,
    tipo_internacao,
    numero_guia,
    codigo_unimed_origem,
    codigo_unimed_executora,
    codigo_conta_pagar,
    codigo_tipo_prestador,
    codigo_especialidade,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__reembolso') }}
WHERE data_competencia_inclusao >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
