{{ config(materialized='table') }}

WITH municipios AS (
    SELECT
        cd_municipio,
        cd_uf,
        ds_municipio,
        ds_municipio_chave,
        nm_regiao_saude,
        nr_ibge,
        fl_ibge_valido,
        fl_codigo_local,
        carregado_em,
        sistema_origem
    FROM {{ ref('stg_mvprd__municipio') }}
),

ranqueado AS (
    SELECT
        m.*,
        ROW_NUMBER() OVER (
            PARTITION BY m.ds_municipio_chave, m.cd_uf
            ORDER BY
                CASE WHEN m.nr_ibge IS NOT NULL THEN 0 ELSE 1 END,
                m.fl_codigo_local ASC,
                LENGTH(TO_CHAR(m.cd_municipio)) ASC,
                m.cd_municipio ASC
        ) AS rn_oficial,
        COUNT(*) OVER (
            PARTITION BY m.ds_municipio_chave, m.cd_uf
        ) AS qtd_grupo
    FROM municipios m
),

oficiais AS (
    SELECT
        ds_municipio_chave,
        cd_uf,
        cd_municipio AS cd_municipio_oficial,
        ds_municipio AS ds_municipio_oficial,
        nm_regiao_saude AS nm_regiao_saude_oficial,
        nr_ibge AS nr_ibge_oficial,
        fl_ibge_valido AS fl_ibge_valido_oficial
    FROM ranqueado
    WHERE rn_oficial = 1
)

SELECT
    r.cd_municipio AS cd_municipio_origem,
    o.cd_municipio_oficial,
    r.cd_uf,
    o.ds_municipio_oficial,
    r.ds_municipio_chave,
    o.nm_regiao_saude_oficial,
    o.nr_ibge_oficial,
    o.fl_ibge_valido_oficial,
    r.fl_codigo_local,
    CASE WHEN r.qtd_grupo > 1 THEN 1 ELSE 0 END AS fl_duplicata_unificada,
    CASE WHEN r.cd_municipio = o.cd_municipio_oficial THEN 1 ELSE 0 END AS fl_registro_oficial,
    r.carregado_em,
    r.sistema_origem
FROM ranqueado r
INNER JOIN oficiais o
    ON o.ds_municipio_chave = r.ds_municipio_chave
   AND o.cd_uf = r.cd_uf
