{{ config(severity='error') }}

SELECT
    data_competencia,
    sk_beneficiario,
    COUNT(*) AS qtd
FROM {{ ref('fato_movimentacao') }}
GROUP BY data_competencia, sk_beneficiario
HAVING COUNT(*) > 1
