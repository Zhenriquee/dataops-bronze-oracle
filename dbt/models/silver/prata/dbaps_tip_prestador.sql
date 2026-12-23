{{ config(materialized='table') }}

SELECT
    codigo_tipo_prestador,
    nome_tipo_prestador,
    indicador_recebe_direto,
    indicador_usa_agenda,
    codigo_categoria_tipo_prestador,
    codigo_ptu_tipo_prestador,
    indicador_obriga_cpf_cnpj,
    tipo_contabiliza_valor,
    codigo_ato_medico,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__tip_prestador') }}
