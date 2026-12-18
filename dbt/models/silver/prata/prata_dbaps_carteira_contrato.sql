{{ config(materialized='table') }}

SELECT
    codigo_carteira_contrato,
    nome_carteira_contrato,
    codigo_usuario_responsavel,
    codigo_empresa_operadora,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__carteira_contrato') }}
