{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['data_competencia', 'sk_beneficiario'],
        post_hook=[
            "{{ oracle_create_index('ux_fato_movimentacao_pk', ['data_competencia', 'sk_beneficiario'], unique=true) }}",
            "{{ oracle_create_index('ix_fato_mov_plano', ['data_competencia', 'sk_plano']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

WITH competencias AS (
    SELECT
        sk_competencia,
        data_competencia,
        ultimo_dia_mes
    FROM {{ ref('dim_competencia') }}
    WHERE data_competencia <= TRUNC(SYSDATE, 'MM')
      AND data_competencia >= TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD')
    {% if is_incremental() %}
      AND data_competencia >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -2)
    {% endif %}
),

movimentos_expandido AS (
    SELECT
        c.data_competencia,
        c.sk_competencia,
        i.codigo_beneficiario,
        i.codigo_contrato,
        i.codigo_plano,
        i.codigo_municipio_residencia_oficial,
        i.codigo_motivo_desligamento,
        i.data_ativacao AS data_ativacao_ciclo,
        i.data_inativacao AS data_inativacao_ciclo,
        i.origem_ativacao,
        CASE
            WHEN i.data_inativacao IS NOT NULL AND TRUNC(i.data_inativacao, 'MM') = c.data_competencia THEN 'Inativo'
            WHEN TRUNC(i.data_ativacao, 'MM') = c.data_competencia THEN 'Ativo'
            ELSE 'Mantido'
        END AS status_competencia,
        CASE
            WHEN i.data_inativacao IS NOT NULL AND TRUNC(i.data_inativacao, 'MM') = c.data_competencia THEN 0
            ELSE 1
        END AS indicador_ativo_fim_mes,
        CASE
            WHEN TRUNC(i.data_ativacao, 'MM') = c.data_competencia AND i.origem_ativacao = 'ADESAO' THEN 1
            ELSE 0
        END AS indicador_entrada_mes,
        CASE
            WHEN TRUNC(i.data_ativacao, 'MM') = c.data_competencia AND i.origem_ativacao = 'REATIVACAO' THEN 1
            ELSE 0
        END AS indicador_reativacao_mes,
        CASE
            WHEN i.data_inativacao IS NOT NULL AND TRUNC(i.data_inativacao, 'MM') = c.data_competencia THEN 1
            ELSE 0
        END AS indicador_desligamento_mes,
        ROW_NUMBER() OVER (
            PARTITION BY c.data_competencia, i.codigo_beneficiario
            ORDER BY
                CASE
                    WHEN i.data_inativacao IS NOT NULL AND TRUNC(i.data_inativacao, 'MM') = c.data_competencia THEN 1
                    WHEN TRUNC(i.data_ativacao, 'MM') = c.data_competencia THEN 2
                    ELSE 3
                END,
                i.data_ativacao DESC
        ) AS rn_grao,
        i.carregado_em,
        i.sistema_origem
    FROM {{ ref('int_movimentacao_intervalos') }} i
    INNER JOIN competencias c
        ON c.data_competencia >= TRUNC(i.data_ativacao, 'MM')
       AND c.data_competencia <= TRUNC(NVL(i.data_inativacao, c.data_competencia), 'MM')
)

SELECT
    m.data_competencia,
    m.sk_competencia,
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    NVL(dc.sk_contrato, '-1') AS sk_contrato,
    NVL(dp.sk_plano, '-1') AS sk_plano,
    NVL(dm.sk_municipio, '-1') AS sk_municipio,
    NVL(dcart.sk_carteira_contrato, '-1') AS sk_carteira_contrato,
    NVL(dmot.sk_motivo_desligamento, '-1') AS sk_motivo_desligamento,
    m.codigo_beneficiario,
    m.status_competencia,
    m.indicador_ativo_fim_mes,
    m.indicador_entrada_mes,
    m.indicador_reativacao_mes,
    m.indicador_desligamento_mes,
    m.data_ativacao_ciclo,
    m.data_inativacao_ciclo,
    m.carregado_em,
    m.sistema_origem
FROM movimentos_expandido m
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = m.codigo_beneficiario
   AND db.origem_beneficiario = 'PROPRIO'
LEFT JOIN {{ ref('dim_contrato') }} dc
    ON dc.codigo_contrato = m.codigo_contrato
   AND dc.sk_contrato <> '-1'
LEFT JOIN {{ ref('dim_plano') }} dp
    ON dp.codigo_plano = m.codigo_plano
   AND dp.sk_plano <> '-1'
LEFT JOIN {{ ref('dim_municipio') }} dm
    ON dm.codigo_municipio = COALESCE(m.codigo_municipio_residencia_oficial, dc.codigo_municipio_oficial)
   AND dm.sk_municipio <> '-1'
LEFT JOIN {{ ref('dim_carteira_contrato') }} dcart
    ON dcart.codigo_carteira_contrato = dc.codigo_carteira_contrato
   AND dcart.sk_carteira_contrato <> '-1'
LEFT JOIN {{ ref('dim_motivo_desligamento') }} dmot
    ON dmot.codigo_motivo_desligamento = m.codigo_motivo_desligamento
   AND dmot.sk_motivo_desligamento <> '-1'
WHERE m.rn_grao = 1
