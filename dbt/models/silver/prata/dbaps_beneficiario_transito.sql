{{ config(materialized='table') }}

SELECT
    codigo_beneficiario_transito,
    codigo_unimed,
    nome_segurado,
    numero_carteira_beneficiario,
    numero_cpf,
    sigla_uf,
    nome_cidade,
    data_atendimento,
    data_alteracao,
    codigo_prestador,
    codigo_plano,
    descricao_plano,
    descricao_sexo,
    data_nascimento,
    codigo_abrangencia_geografica,
    codigo_tipo_beneficiario,
    numero_idade,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__beneficiario_transito') }}
