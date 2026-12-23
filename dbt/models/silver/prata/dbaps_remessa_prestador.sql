{{ config(materialized='table') }}

SELECT
    codigo_remessa,
    codigo_prestador,
    codigo_lote,
    data_apresentacao,
    codigo_situacao_remessa,
    numero_guia,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    numero_carteira_beneficiario_log,
    codigo_prestador_solicitante,
    codigo_cid,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__remessa_prestador') }}
