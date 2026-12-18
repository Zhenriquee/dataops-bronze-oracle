{{ config(materialized='view') }}

WITH ultimo_desligamento AS (
    SELECT
        codigo_beneficiario,
        codigo_motivo_desligamento,
        data_desligamento,
        data_reativacao
    FROM {{ ref('int_desligamento_consolidado') }}
    WHERE flag_ultimo_desligamento = 1
),

titulares AS (
    SELECT
        codigo_beneficiario,
        status_ativo AS status_ativo_titular,
        codigo_contrato AS codigo_contrato_titular
    FROM {{ ref('stg_mvprd__usuario') }}
)

SELECT
    u.codigo_beneficiario,
    COALESCE(u.codigo_motivo_desligamento_usuario, ud.codigo_motivo_desligamento) AS codigo_motivo_desligamento_oficial,
    ud.data_desligamento AS data_ultimo_desligamento,
    ud.data_reativacao AS data_ultima_reativacao,
    CASE WHEN u.codigo_contrato IS NOT NULL AND c.codigo_contrato IS NULL THEN 1 ELSE 0 END AS flag_contrato_orfao,
    CASE
        WHEN u.status_ativo = 'Sim' AND c.codigo_contrato IS NOT NULL AND u.codigo_plano <> c.codigo_plano THEN 1
        ELSE 0
    END AS flag_plano_diferente_contrato,
    CASE
        WHEN u.indicador_titular = 'Não' AND u.status_ativo = 'Sim' AND t.status_ativo_titular = 'Não' THEN 1
        ELSE 0
    END AS flag_dependente_ativo_titular_inativo,
    CASE
        WHEN u.indicador_titular = 'Não' AND t.codigo_contrato_titular IS NOT NULL AND u.codigo_contrato <> t.codigo_contrato_titular THEN 1
        ELSE 0
    END AS flag_dependente_outro_contrato,
    CASE
        WHEN u.status_ativo = 'Não' AND ud.codigo_beneficiario IS NOT NULL AND ud.data_reativacao IS NULL AND u.codigo_motivo_desligamento_usuario IS NULL THEN 1
        ELSE 0
    END AS flag_motivo_desligamento_derivado
FROM {{ ref('stg_mvprd__usuario') }} u
LEFT JOIN {{ ref('stg_mvprd__contrato') }} c
    ON c.codigo_contrato = u.codigo_contrato
LEFT JOIN ultimo_desligamento ud
    ON ud.codigo_beneficiario = u.codigo_beneficiario
LEFT JOIN titulares t
    ON t.codigo_beneficiario = u.codigo_beneficiario_titular
