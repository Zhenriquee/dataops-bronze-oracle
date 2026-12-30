{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_usuario_pk', ['codigo_beneficiario'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    u.codigo_beneficiario,
    u.codigo_matricula_alternativa,
    u.codigo_contrato,
    u.codigo_contrato_empresarial_anterior,
    u.codigo_plano,
    u.codigo_beneficiario_titular,
    u.codigo_pessoa,
    u.codigo_empresa_cliente,
    u.codigo_empresa_operadora,
    u.codigo_parentesco,
    u.codigo_dependencia,
    u.codigo_familia,
    u.codigo_familia_contrato,
    u.codigo_motivo_desligamento_usuario,
    bc.codigo_motivo_desligamento_oficial,
    bc.data_ultimo_desligamento,
    bc.data_ultima_reativacao,
    u.status_ativo,
    u.indicador_titular,
    u.tipo_beneficiario,
    u.flag_conflito_titular_tipo,
    u.descricao_sexo,
    u.descricao_estado_civil,
    u.indicador_vip,
    u.indicador_universitario,
    u.indicador_boleto_proprio,
    u.indicador_envio_a1300,
    u.quantidade_parcelas,
    u.flag_parcelas_sentinela,
    u.nome_beneficiario,
    u.numero_cpf,
    u.flag_cpf_valido,
    u.numero_cns,
    u.flag_cns_valido,
    u.tipo_anomalia_cns,
    u.numero_cep,
    u.flag_cep_generico,
    u.codigo_cidade_residencia_origem,
    m_res.codigo_municipio_oficial AS codigo_municipio_residencia_oficial,
    u.codigo_cidade_comercial_origem,
    m_com.codigo_municipio_oficial AS codigo_municipio_comercial_oficial,
    u.codigo_cidade_naturalidade_origem,
    m_nat.codigo_municipio_oficial AS codigo_municipio_naturalidade_oficial,
    u.nome_cidade_origem,
    u.sigla_uf,
    u.data_nascimento,
    u.flag_idade_acima_110,
    u.data_cadastro,
    u.flag_inclusao_futura,
    u.flag_mojibake,
    u.flag_registro_tecnico,
    bc.flag_contrato_orfao,
    bc.flag_plano_diferente_contrato,
    bc.flag_dependente_ativo_titular_inativo,
    bc.flag_dependente_outro_contrato,
    bc.flag_motivo_desligamento_derivado,
    u.carregado_em,
    u.sistema_origem
FROM {{ ref('stg_mvprd__usuario') }} u
LEFT JOIN {{ ref('int_beneficiario_coerencia') }} bc
    ON bc.codigo_beneficiario = u.codigo_beneficiario
LEFT JOIN {{ ref('int_municipio_de_para') }} m_res
    ON m_res.codigo_municipio_origem = u.codigo_cidade_residencia_origem
LEFT JOIN {{ ref('int_municipio_de_para') }} m_com
    ON m_com.codigo_municipio_origem = u.codigo_cidade_comercial_origem
LEFT JOIN {{ ref('int_municipio_de_para') }} m_nat
    ON m_nat.codigo_municipio_origem = u.codigo_cidade_naturalidade_origem
