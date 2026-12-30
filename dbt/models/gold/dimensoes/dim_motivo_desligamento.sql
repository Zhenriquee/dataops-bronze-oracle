{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_mot_deslig_sk', ['sk_motivo_desligamento'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_mot_deslig_cd', ['codigo_motivo_desligamento'], unique=true) }}"
        ]
    )
}}

WITH distintos AS (
    SELECT DISTINCT
        codigo_motivo_desligamento,
        MAX(carregado_em) AS carregado_em,
        MAX(sistema_origem) AS sistema_origem
    FROM {{ ref('dbaps_desligamento') }}
    WHERE codigo_motivo_desligamento IS NOT NULL
    GROUP BY codigo_motivo_desligamento
)

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_motivo_desligamento,
    CAST(-1 AS NUMBER(10, 0)) AS codigo_motivo_desligamento,
    'Não informado / Não aplicável' AS descricao_motivo_desligamento,
    CAST(0 AS NUMBER(1, 0)) AS indicador_mudanca_plano,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_motivo_desligamento']) }} AS sk_motivo_desligamento,
    codigo_motivo_desligamento,
    CASE
        WHEN codigo_motivo_desligamento = 0 THEN 'MUDANÇA DE PLANO'
        ELSE 'Motivo código ' || TO_CHAR(codigo_motivo_desligamento) || ' (aguardando DBAPS.MOT_DESLIG)'
    END AS descricao_motivo_desligamento,
    CASE WHEN codigo_motivo_desligamento = 0 THEN 1 ELSE 0 END AS indicador_mudanca_plano,
    carregado_em,
    sistema_origem
FROM distintos
