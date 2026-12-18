{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MUNICIPIO AS NUMBER(10, 0)) AS codigo_municipio,
        {{ limpar_texto('CD_UF', upper_case=true) }} AS sigla_uf,
        {{ limpar_texto('DS_MUNICIPIO', upper_case=true, remover_acentos=true) }} AS nome_municipio,
        {{ normalizar_chave_texto('DS_MUNICIPIO') }} AS nome_municipio_chave,
        {{ limpar_texto('NM_REGIAO_SAUDE', upper_case=true) }} AS nome_regiao_saude,
        {{ limpar_digitos('NR_IBGE') }} AS numero_ibge_raw,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_municipio') }}
    -- Excluída na Silver: CD_ZONA (100% nula no diagnóstico)
),

tratado AS (
    SELECT
        codigo_municipio,
        sigla_uf,
        nome_municipio,
        nome_municipio_chave,
        nome_regiao_saude,
        CASE
            WHEN numero_ibge_raw IS NOT NULL THEN LPAD(numero_ibge_raw, 7, '0')
            ELSE NULL
        END AS numero_ibge,
        CASE
            WHEN LENGTH(TO_CHAR(codigo_municipio)) = 7 AND TO_CHAR(codigo_municipio) LIKE '3545%' THEN 1
            ELSE 0
        END AS flag_codigo_local,
        carregado_em,
        sistema_origem
    FROM fonte
)

SELECT
    codigo_municipio,
    sigla_uf,
    nome_municipio,
    nome_municipio_chave,
    nome_regiao_saude,
    numero_ibge,
    {{ validar_ibge_dv('numero_ibge') }} AS flag_ibge_valido,
    flag_codigo_local,
    carregado_em,
    sistema_origem
FROM tratado
