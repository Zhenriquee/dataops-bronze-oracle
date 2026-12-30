{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_competencia_sk', ['sk_competencia'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_competencia_dt', ['data_competencia'], unique=true) }}"
        ]
    )
}}

WITH limites AS (
    {% if var("ano_inicio_movimentacao", none) is not none %}
    SELECT
        TO_DATE('{{ var("ano_inicio_movimentacao") }}-01-01', 'YYYY-MM-DD') AS dt_inicio,
        ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1) AS dt_fim
    FROM DUAL
    {% else %}
    SELECT
        NVL(TRUNC(MIN(data_cadastro), 'YYYY'), TO_DATE('2025-01-01', 'YYYY-MM-DD')) AS dt_inicio,
        ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1) AS dt_fim
    FROM {{ ref('dbaps_usuario') }}
    WHERE flag_registro_tecnico = 0
      AND data_cadastro IS NOT NULL
      AND data_cadastro <= LAST_DAY(SYSDATE)
    {% endif %}
),

meses AS (
    SELECT
        ADD_MONTHS(dt_inicio, LEVEL - 1) AS data_competencia
    FROM limites
    CONNECT BY ADD_MONTHS(dt_inicio, LEVEL - 1) <= dt_fim
)

SELECT
    TO_CHAR(data_competencia, 'YYYYMM') AS sk_competencia,
    data_competencia,
    TO_CHAR(data_competencia, 'YYYY-MM') AS ano_mes,
    EXTRACT(YEAR FROM data_competencia) AS ano,
    EXTRACT(MONTH FROM data_competencia) AS mes,
    CASE EXTRACT(MONTH FROM data_competencia)
        WHEN 1 THEN 'Janeiro'
        WHEN 2 THEN 'Fevereiro'
        WHEN 3 THEN 'Março'
        WHEN 4 THEN 'Abril'
        WHEN 5 THEN 'Maio'
        WHEN 6 THEN 'Junho'
        WHEN 7 THEN 'Julho'
        WHEN 8 THEN 'Agosto'
        WHEN 9 THEN 'Setembro'
        WHEN 10 THEN 'Outubro'
        WHEN 11 THEN 'Novembro'
        WHEN 12 THEN 'Dezembro'
    END AS nome_mes,
    CEIL(EXTRACT(MONTH FROM data_competencia) / 3) AS trimestre,
    data_competencia AS primeiro_dia_mes,
    LAST_DAY(data_competencia) AS ultimo_dia_mes,
    CASE WHEN LAST_DAY(data_competencia) < TRUNC(SYSDATE) THEN 1 ELSE 0 END AS indicador_competencia_fechada,
    CASE WHEN data_competencia = TRUNC(SYSDATE, 'MM') THEN 1 ELSE 0 END AS indicador_competencia_atual
FROM meses
