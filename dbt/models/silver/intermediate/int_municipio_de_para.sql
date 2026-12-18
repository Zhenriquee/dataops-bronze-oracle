{{ config(materialized='table') }}

WITH municipios AS (
    SELECT
        codigo_municipio,
        sigla_uf,
        nome_municipio,
        nome_municipio_chave,
        nome_regiao_saude,
        numero_ibge,
        flag_ibge_valido,
        flag_codigo_local,
        carregado_em,
        sistema_origem
    FROM {{ ref('stg_mvprd__municipio') }}
),

ranqueado AS (
    SELECT
        m.*,
        ROW_NUMBER() OVER (
            PARTITION BY m.nome_municipio_chave, m.sigla_uf
            ORDER BY
                CASE WHEN m.numero_ibge IS NOT NULL THEN 0 ELSE 1 END,
                m.flag_codigo_local ASC,
                LENGTH(TO_CHAR(m.codigo_municipio)) ASC,
                m.codigo_municipio ASC
        ) AS rn_oficial,
        COUNT(*) OVER (
            PARTITION BY m.nome_municipio_chave, m.sigla_uf
        ) AS qtd_grupo
    FROM municipios m
),

oficiais AS (
    SELECT
        nome_municipio_chave,
        sigla_uf,
        codigo_municipio AS codigo_municipio_oficial,
        nome_municipio AS nome_municipio_oficial,
        nome_regiao_saude AS nome_regiao_saude_oficial,
        numero_ibge AS numero_ibge_oficial,
        flag_ibge_valido AS flag_ibge_valido_oficial
    FROM ranqueado
    WHERE rn_oficial = 1
)

SELECT
    r.codigo_municipio AS codigo_municipio_origem,
    o.codigo_municipio_oficial,
    r.sigla_uf,
    o.nome_municipio_oficial,
    r.nome_municipio_chave,
    o.nome_regiao_saude_oficial,
    o.numero_ibge_oficial,
    o.flag_ibge_valido_oficial,
    r.flag_codigo_local,
    CASE WHEN r.qtd_grupo > 1 THEN 1 ELSE 0 END AS flag_duplicata_unificada,
    CASE WHEN r.codigo_municipio = o.codigo_municipio_oficial THEN 1 ELSE 0 END AS flag_registro_oficial,
    r.carregado_em,
    r.sistema_origem
FROM ranqueado r
INNER JOIN oficiais o
    ON o.nome_municipio_chave = r.nome_municipio_chave
   AND o.sigla_uf = r.sigla_uf
