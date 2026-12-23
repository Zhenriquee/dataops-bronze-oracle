{{ config(materialized='table') }}

SELECT
    numero_guia,
    tipo_guia,
    codigo_beneficiario,
    numero_carteira_beneficiario,
    codigo_prestador,
    codigo_prestador_executor,
    codigo_prestador_solicitante,
    codigo_prestador_solicitado,
    numero_registro_conselho_solicitante,
    nome_profissional_solicitante,
    data_emissao,
    data_vencimento,
    codigo_especialidade,
    codigo_tipo_atendimento,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__guia') }}
