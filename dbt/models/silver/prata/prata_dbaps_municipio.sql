{{ config(materialized='table') }}

SELECT
    codigo_municipio_oficial AS codigo_municipio,
    sigla_uf,
    nome_municipio_oficial AS nome_municipio,
    nome_municipio_chave,
    nome_regiao_saude_oficial AS nome_regiao_saude,
    numero_ibge_oficial AS numero_ibge,
    flag_ibge_valido_oficial AS flag_ibge_valido,
    flag_codigo_local,
    flag_duplicata_unificada,
    carregado_em,
    sistema_origem
FROM {{ ref('int_municipio_de_para') }}
WHERE flag_registro_oficial = 1
