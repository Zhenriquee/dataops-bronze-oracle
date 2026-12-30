{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['data_competencia', 'origem_despesa', 'codigo_atendimento', 'codigo_lancamento'],
        post_hook=[
            "{{ oracle_create_index('ux_fato_despesa_pk', ['data_competencia', 'origem_despesa', 'codigo_atendimento', 'codigo_lancamento'], unique=true) }}",
            "{{ oracle_create_index('ix_fato_despesa_benef', ['data_competencia', 'sk_beneficiario']) }}",
            "{{ oracle_create_index('ix_fato_despesa_plano', ['data_competencia', 'sk_plano']) }}",
            "{{ oracle_create_index('ix_fato_despesa_prest', ['data_competencia', 'sk_prestador_executante']) }}",
            "{{ oracle_create_index('ix_fato_despesa_proc', ['data_competencia', 'sk_procedimento']) }}",
            "{{ oracle_create_index('ix_fato_despesa_interc', ['data_competencia', 'tipo_cenario_intercambio']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    d.data_competencia,
    NVL(dcomp.sk_competencia, d.codigo_periodo) AS sk_competencia,
    COALESCE(db_prop.sk_beneficiario, db_trans.sk_beneficiario, '-1') AS sk_beneficiario,
    NVL(dp.sk_plano, '-1') AS sk_plano,
    NVL(dpe.sk_prestador, '-1') AS sk_prestador_executante,
    NVL(dpc.sk_prestador, '-1') AS sk_prestador_capa,
    NVL(dps.sk_prestador, '-1') AS sk_prestador_solicitante,
    NVL(dproc.sk_procedimento, '-1') AS sk_procedimento,
    d.codigo_periodo,
    d.origem_despesa,
    d.tipo_cenario_intercambio,
    d.codigo_atendimento,
    d.codigo_lancamento,
    d.codigo_lote,
    d.numero_guia,
    d.codigo_beneficiario,
    d.numero_carteira_beneficiario,
    d.codigo_plano_execucao,
    d.codigo_prestador_executante,
    d.codigo_prestador_capa,
    d.codigo_prestador_solicitado,
    d.codigo_prestador_solicitante,
    d.codigo_conselho_solicitante,
    d.nome_profissional_solicitante,
    d.tipo_prestador,
    d.codigo_procedimento,
    d.tipo_procedimento,
    d.codigo_via_acesso,
    d.codigo_grau_participacao,
    d.carater_atendimento,
    d.tipo_conta_hospitalar,
    d.indicador_possui_diaria,
    d.data_realizacao,
    d.codigo_unimed_origem,
    d.codigo_unimed_destino,
    d.numero_idade_execucao,
    d.faixa_etaria,
    d.codigo_cid,
    d.quantidade_paga,
    d.valor_pago,
    d.carregado_em,
    d.sistema_origem
FROM {{ ref('int_despesa_base') }} d
LEFT JOIN {{ ref('dim_competencia') }} dcomp
    ON dcomp.data_competencia = d.data_competencia
LEFT JOIN {{ ref('dim_beneficiario') }} db_prop
    ON db_prop.codigo_beneficiario = d.codigo_beneficiario
   AND db_prop.origem_beneficiario = 'PROPRIO'
LEFT JOIN {{ ref('dim_beneficiario') }} db_trans
    ON db_trans.codigo_beneficiario_transito = d.codigo_beneficiario_transito
   AND db_trans.origem_beneficiario = 'TRANSITO'
LEFT JOIN {{ ref('dim_plano') }} dp
    ON dp.codigo_plano = d.codigo_plano_execucao
   AND dp.sk_plano <> '-1'
LEFT JOIN {{ ref('dim_prestador') }} dpe
    ON dpe.codigo_prestador = d.codigo_prestador_executante
   AND dpe.sk_prestador <> '-1'
LEFT JOIN {{ ref('dim_prestador') }} dpc
    ON dpc.codigo_prestador = d.codigo_prestador_capa
   AND dpc.sk_prestador <> '-1'
LEFT JOIN {{ ref('dim_prestador') }} dps
    ON dps.codigo_prestador = d.codigo_prestador_solicitante
   AND dps.sk_prestador <> '-1'
LEFT JOIN {{ ref('dim_procedimento') }} dproc
    ON dproc.codigo_procedimento = d.codigo_procedimento
   AND dproc.sk_procedimento <> '-1'
WHERE d.data_competencia >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
{% if is_incremental() %}
  AND d.data_competencia >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12)
{% endif %}
