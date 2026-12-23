{{ config(materialized='table') }}

SELECT
    codigo_reembolso,
    data_inclusao,
    data_competencia_inclusao,
    data_atendimento,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    codigo_prestador,
    codigo_conselho_solicitante,
    nome_prestador_reembolso,
    carater_atendimento,
    tipo_internacao,
    numero_guia,
    codigo_unimed_origem,
    codigo_unimed_executora,
    codigo_conta_pagar,
    codigo_tipo_prestador,
    codigo_especialidade,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__reembolso') }}
