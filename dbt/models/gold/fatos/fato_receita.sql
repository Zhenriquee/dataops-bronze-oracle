{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['data_competencia', 'codigo_mensalidade_beneficiario'],
        post_hook=[
            "{{ oracle_create_index('ux_fato_receita_pk', ['data_competencia', 'codigo_mensalidade_beneficiario'], unique=true) }}",
            "{{ oracle_create_index('ix_fato_receita_benef', ['data_competencia', 'sk_beneficiario']) }}",
            "{{ oracle_create_index('ix_fato_receita_contrato', ['data_competencia', 'sk_contrato']) }}",
            "{{ oracle_create_index('ix_fato_receita_plano', ['data_competencia', 'sk_plano']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    r.data_competencia,
    NVL(dcomp.sk_competencia, TO_CHAR(r.data_competencia, 'YYYYMM')) AS sk_competencia,
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    NVL(dc.sk_contrato, '-1') AS sk_contrato,
    NVL(dp.sk_plano, '-1') AS sk_plano,
    r.codigo_periodo,
    r.codigo_mensalidade_beneficiario,
    r.codigo_mensalidade_contrato,
    r.codigo_contrato,
    r.codigo_beneficiario,
    r.numero_carteira_beneficiario,
    r.codigo_plano_execucao,
    r.numero_idade_execucao,
    r.quantidade_vidas,
    r.valor_lancamento_usuario,
    r.valor_lancamento_contrato,
    r.valor_mensalidade,
    r.valor_total,
    r.carregado_em,
    r.sistema_origem
FROM {{ ref('int_receita_base') }} r
LEFT JOIN {{ ref('dim_competencia') }} dcomp
    ON dcomp.data_competencia = r.data_competencia
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = r.codigo_beneficiario
   AND db.origem_beneficiario = 'PROPRIO'
LEFT JOIN {{ ref('dim_contrato') }} dc
    ON dc.codigo_contrato = r.codigo_contrato
   AND dc.sk_contrato <> '-1'
LEFT JOIN {{ ref('dim_plano') }} dp
    ON dp.codigo_plano = r.codigo_plano_execucao
   AND dp.sk_plano <> '-1'
WHERE r.flag_divisor_zero_rateio = 0
  AND r.data_competencia >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
{% if is_incremental() %}
  AND r.data_competencia >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12)
{% endif %}
