{{ config(materialized='table') }}

SELECT
    cd_municipio_oficial AS cd_municipio,
    cd_uf,
    ds_municipio_oficial AS ds_municipio,
    ds_municipio_chave,
    nm_regiao_saude_oficial AS nm_regiao_saude,
    nr_ibge_oficial AS nr_ibge,
    fl_ibge_valido_oficial AS fl_ibge_valido,
    fl_codigo_local,
    fl_duplicata_unificada,
    carregado_em,
    sistema_origem
FROM {{ ref('int_municipio_de_para') }}
WHERE fl_registro_oficial = 1
