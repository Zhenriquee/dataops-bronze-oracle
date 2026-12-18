{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MUNICIPIO AS NUMBER(10, 0)) AS cd_municipio,
        {{ limpar_texto('CD_UF', upper_case=true) }} AS cd_uf,
        {{ limpar_texto('DS_MUNICIPIO', upper_case=true, remover_acentos=true) }} AS ds_municipio,
        {{ normalizar_chave_texto('DS_MUNICIPIO') }} AS ds_municipio_chave,
        {{ limpar_texto('NM_REGIAO_SAUDE', upper_case=true) }} AS nm_regiao_saude,
        {{ limpar_digitos('NR_IBGE') }} AS nr_ibge_raw,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_municipio') }}
    -- Excluída na Silver: CD_ZONA (100% nula no diagnóstico)
),

tratado AS (
    SELECT
        cd_municipio,
        cd_uf,
        ds_municipio,
        ds_municipio_chave,
        nm_regiao_saude,
        CASE
            WHEN nr_ibge_raw IS NOT NULL THEN LPAD(nr_ibge_raw, 7, '0')
            ELSE NULL
        END AS nr_ibge,
        CASE
            WHEN LENGTH(TO_CHAR(cd_municipio)) = 7 AND TO_CHAR(cd_municipio) LIKE '3545%' THEN 1
            ELSE 0
        END AS fl_codigo_local,
        carregado_em,
        sistema_origem
    FROM fonte
)

SELECT
    cd_municipio,
    cd_uf,
    ds_municipio,
    ds_municipio_chave,
    nm_regiao_saude,
    nr_ibge,
    {{ validar_ibge_dv('nr_ibge') }} AS fl_ibge_valido,
    fl_codigo_local,
    carregado_em,
    sistema_origem
FROM tratado
