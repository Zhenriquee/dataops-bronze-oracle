{{ config(materialized='view') }}

WITH ultimo_desligamento AS (
    SELECT
        cd_matricula,
        cd_mot_desligamento,
        dt_desligamento,
        dt_reativacao
    FROM {{ ref('int_desligamento_consolidado') }}
    WHERE fl_ultimo_desligamento_matricula = 1
),

titulares AS (
    SELECT
        cd_matricula,
        sn_ativo AS sn_ativo_titular,
        cd_contrato AS cd_contrato_titular
    FROM {{ ref('stg_mvprd__usuario') }}
)

SELECT
    u.cd_matricula,
    COALESCE(u.cd_mot_desligamento_usuario, ud.cd_mot_desligamento) AS cd_mot_desligamento_oficial,
    ud.dt_desligamento AS dt_ultimo_desligamento,
    ud.dt_reativacao AS dt_ultima_reativacao,
    CASE WHEN u.cd_contrato IS NOT NULL AND c.cd_contrato IS NULL THEN 1 ELSE 0 END AS fl_usuario_contrato_orfao,
    CASE
        WHEN u.sn_ativo = 'S' AND c.cd_contrato IS NOT NULL AND u.cd_plano <> c.cd_plano THEN 1
        ELSE 0
    END AS fl_usuario_plano_diferente_contrato,
    CASE
        WHEN u.sn_titular = 'N' AND u.sn_ativo = 'S' AND t.sn_ativo_titular = 'N' THEN 1
        ELSE 0
    END AS fl_dependente_ativo_titular_inativo,
    CASE
        WHEN u.sn_titular = 'N' AND t.cd_contrato_titular IS NOT NULL AND u.cd_contrato <> t.cd_contrato_titular THEN 1
        ELSE 0
    END AS fl_dependente_outro_contrato,
    CASE
        WHEN u.sn_ativo = 'N' AND ud.cd_matricula IS NOT NULL AND ud.dt_reativacao IS NULL AND u.cd_mot_desligamento_usuario IS NULL THEN 1
        ELSE 0
    END AS fl_motivo_desligamento_derivado
FROM {{ ref('stg_mvprd__usuario') }} u
LEFT JOIN {{ ref('stg_mvprd__contrato') }} c
    ON c.cd_contrato = u.cd_contrato
LEFT JOIN ultimo_desligamento ud
    ON ud.cd_matricula = u.cd_matricula
LEFT JOIN titulares t
    ON t.cd_matricula = u.cd_matricula_tem
