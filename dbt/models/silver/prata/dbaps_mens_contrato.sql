{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_mens_cont_pk', ['codigo_mensalidade_contrato'], unique=true) }}",
            "{{ oracle_create_index('ix_prata_mens_cont_comp', ['data_competencia_emissao', 'flag_cancelada', 'tipo_receita']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    codigo_mensalidade_contrato,
    codigo_contrato,
    codigo_empresa_operadora,
    numero_mes_competencia,
    numero_ano_competencia,
    data_emissao,
    data_competencia_emissao,
    data_vencimento,
    data_vencimento_original,
    data_pagamento,
    data_cancelamento,
    data_contabilizacao,
    data_inclusao,
    valor_mensalidade,
    valor_pago,
    valor_despesas,
    valor_acrescimo,
    valor_desconto,
    valor_abatimento,
    codigo_processo_cobranca,
    codigo_conta_receber,
    codigo_boleto,
    codigo_nota_fiscal,
    tipo_receita,
    tipo_quitacao,
    tipo_cobranca,
    indicador_emitido,
    indicador_conciliada,
    indicador_repactuacao,
    flag_cancelada,
    flag_sem_cobranca_nem_pagamento,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__mens_contrato') }}
WHERE data_competencia_emissao >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
