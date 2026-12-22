{{ config(materialized='table') }}

SELECT
    codigo_mensalidade_contrato,
    codigo_lancamento_mensalidade,
    codigo_lancamento_recebimento,
    indicador_lancamento_recebimento,
    codigo_plano,
    valor_lancamento,
    quantidade_lancamento,
    valor_receita,
    valor_faturamento_antecipado,
    valor_prorata,
    indicador_lancamento_geracao,
    indicador_lancamento_manual,
    indicador_forca_contabilizacao,
    tipo_receita,
    data_alteracao,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__itmens_contrato') }}
