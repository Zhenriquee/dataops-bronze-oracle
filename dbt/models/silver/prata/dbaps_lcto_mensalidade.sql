{{ config(materialized='table') }}

SELECT
    codigo_lancamento_mensalidade,
    descricao_lancamento_mensalidade,
    codigo_tipo_operacao,
    tipo_operacao,
    codigo_tipo_lancamento_mensalidade,
    tipo_receita_lancamento,
    indicador_lancamento_por_beneficiario,
    indicador_contabiliza,
    indicador_prorata,
    indicador_incide_prorata,
    indicador_permite_lancamento_manual,
    indicador_estorno_receita,
    indicador_devolucao_credito,
    indicador_envia_rpc,
    codigo_item_despesa,
    codigo_agrupamento,
    data_inativacao,
    status_ativo,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__lcto_mensalidade') }}
