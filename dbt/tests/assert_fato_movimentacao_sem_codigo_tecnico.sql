{{ config(severity='error') }}

SELECT
    data_competencia,
    codigo_beneficiario
FROM {{ ref('fato_movimentacao') }}
WHERE codigo_beneficiario < 0
