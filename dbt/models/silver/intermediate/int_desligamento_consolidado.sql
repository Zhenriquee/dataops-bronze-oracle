{{ config(materialized='view') }}

WITH base AS (
    SELECT
        d.*,
        ROW_NUMBER() OVER (
            PARTITION BY d.codigo_beneficiario, d.data_desligamento
            ORDER BY d.data_hora_desligamento DESC, d.data_execucao_desligamento DESC NULLS LAST, d.codigo_motivo_desligamento ASC
        ) AS ordem_desligamento_dia,
        ROW_NUMBER() OVER (
            PARTITION BY d.codigo_beneficiario
            ORDER BY d.data_hora_desligamento DESC, d.data_execucao_desligamento DESC NULLS LAST, d.codigo_motivo_desligamento ASC
        ) AS ordem_desligamento_beneficiario,
        SUM(CASE WHEN d.data_reativacao IS NULL THEN 1 ELSE 0 END) OVER (
            PARTITION BY d.codigo_beneficiario
        ) AS qtd_desligamentos_abertos,
        LEAD(d.data_hora_desligamento) OVER (
            PARTITION BY d.codigo_beneficiario
            ORDER BY d.data_hora_desligamento ASC
        ) AS prox_data_hora_desligamento
    FROM {{ ref('stg_mvprd__desligamento') }} d
)

SELECT
    b.*,
    CASE WHEN b.ordem_desligamento_beneficiario = 1 THEN 1 ELSE 0 END AS flag_ultimo_desligamento,
    CASE WHEN b.qtd_desligamentos_abertos > 1 THEN 1 ELSE 0 END AS flag_multiplos_desligamentos_abertos,
    CASE
        WHEN b.prox_data_hora_desligamento IS NOT NULL
         AND (b.data_reativacao IS NULL OR b.prox_data_hora_desligamento < b.data_reativacao)
        THEN 1
        ELSE 0
    END AS flag_desligamento_sobreposto
FROM base b
