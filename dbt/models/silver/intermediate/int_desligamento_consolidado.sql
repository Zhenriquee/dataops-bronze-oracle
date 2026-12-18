{{ config(materialized='view') }}

WITH base AS (
    SELECT
        d.*,
        ROW_NUMBER() OVER (
            PARTITION BY d.cd_matricula, d.dt_desligamento
            ORDER BY d.dt_desligamento_ts DESC, d.dt_execucao_desligamento DESC NULLS LAST, d.cd_mot_desligamento ASC
        ) AS rn_por_matricula_dia,
        ROW_NUMBER() OVER (
            PARTITION BY d.cd_matricula
            ORDER BY d.dt_desligamento_ts DESC, d.dt_execucao_desligamento DESC NULLS LAST, d.cd_mot_desligamento ASC
        ) AS rn_por_matricula,
        SUM(CASE WHEN d.dt_reativacao IS NULL THEN 1 ELSE 0 END) OVER (
            PARTITION BY d.cd_matricula
        ) AS qtd_desligamentos_abertos,
        LEAD(d.dt_desligamento_ts) OVER (
            PARTITION BY d.cd_matricula
            ORDER BY d.dt_desligamento_ts ASC
        ) AS prox_dt_desligamento_ts
    FROM {{ ref('stg_mvprd__desligamento') }} d
)

SELECT
    b.*,
    CASE WHEN b.rn_por_matricula = 1 THEN 1 ELSE 0 END AS fl_ultimo_desligamento_matricula,
    CASE WHEN b.qtd_desligamentos_abertos > 1 THEN 1 ELSE 0 END AS fl_multiplos_abertos,
    CASE
        WHEN b.prox_dt_desligamento_ts IS NOT NULL
         AND (b.dt_reativacao IS NULL OR b.prox_dt_desligamento_ts < b.dt_reativacao)
        THEN 1
        ELSE 0
    END AS fl_desligamento_sobreposto
FROM base b
