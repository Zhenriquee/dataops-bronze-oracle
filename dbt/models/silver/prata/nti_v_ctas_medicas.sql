{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ix_prata_vcm_comp_orig_ref', ['data_competencia', 'tipo_origem', 'codigo_refaturar']) }}",
            "{{ oracle_create_index('ix_prata_vcm_conta_lote', ['codigo_conta_medica', 'codigo_lote']) }}",
            "{{ oracle_create_index('ix_prata_vcm_guia', ['numero_guia']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_periodo,
    data_competencia,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    codigo_prestador_principal,
    codigo_prestador_solicitante,
    codigo_prestador,
    codigo_prestador_pagamento,
    codigo_conta_medica,
    tipo_conta_hospitalar,
    codigo_lote,
    tipo_pagamento,
    codigo_procedimento,
    codigo_via_acesso,
    codigo_atividade_medica,
    carater_atendimento,
    data_realizacao,
    numero_guia,
    codigo_unimed_origem,
    codigo_unimed_executora,
    codigo_plano_execucao,
    quantidade_paga,
    valor_total_pago_original,
    valor_total_adicional_pago_original,
    codigo_cid,
    codigo_motivo_glosa_item,
    codigo_motivo_glosa_equipe,
    tipo_fatura,
    codigo_refaturar,
    indicador_refaturar,
    tipo_pagamento_cobranca,
    tipo_origem,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__v_ctas_medicas') }}
WHERE data_competencia >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
