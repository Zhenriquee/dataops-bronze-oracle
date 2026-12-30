{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_contrato_pk', ['codigo_contrato'], unique=true) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

WITH usuarios_ativos_por_contrato AS (
    SELECT
        codigo_contrato,
        COUNT(*) AS quantidade_beneficiarios_ativos
    FROM {{ ref('stg_mvprd__usuario') }}
    WHERE status_ativo = 'Sim'
      AND codigo_contrato IS NOT NULL
    GROUP BY codigo_contrato
)

SELECT
    c.codigo_contrato,
    c.codigo_vendedor,
    c.codigo_metodo_venda,
    c.data_venda,
    c.numero_dia_vencimento,
    c.flag_dia_vencimento_atipico,
    c.codigo_beneficiario_titular_resp,
    c.codigo_beneficiario_dep_resp,
    c.codigo_empresa_cliente,
    c.codigo_empresa_operadora,
    c.codigo_plano,
    c.codigo_plano_faturamento_minimo,
    c.codigo_carteira_contrato,
    c.codigo_contrato_categoria,
    c.codigo_contrato_pai,
    c.codigo_contrato_resp_cobranca,
    c.codigo_contrato_camara,
    c.data_cadastro,
    c.data_vencimento_contrato,
    c.data_ultimo_reajuste,
    c.data_proximo_reajuste,
    c.status_ativo,
    c.tipo_contrato,
    c.tipo_contrato_real,
    c.tipo_cobranca,
    c.tipo_mensalidade,
    c.tipo_situacao_atual,
    c.tipo_usuario_contrato,
    c.indicador_auto_renovacao,
    c.indicador_remido,
    c.indicador_vitalicio,
    c.indicador_auto_gestao,
    c.indicador_cobranca_ativa,
    c.indicador_envio_sib,
    c.indicador_envio_sip,
    c.indicador_patrocinio,
    c.tipo_separacao_titulo,
    c.valor_percentual_multa,
    c.valor_juros_mora,
    c.flag_escala_multa_anomala,
    c.quantidade_vidas_inicial,
    c.quantidade_vidas_esperadas,
    c.codigo_cidade_origem,
    COALESCE(
        CASE WHEN m_cod.codigo_municipio_oficial IS NOT NULL AND (c.sigla_uf IS NULL OR m_cod.sigla_uf = c.sigla_uf) THEN m_cod.codigo_municipio_oficial END,
        m_nom.codigo_municipio
    ) AS codigo_municipio_oficial,
    CASE
        WHEN m_cod.codigo_municipio_oficial IS NOT NULL AND (c.sigla_uf IS NULL OR m_cod.sigla_uf = c.sigla_uf) THEN 'codigo_oficial'
        WHEN m_nom.codigo_municipio IS NOT NULL THEN 'de_para_nome_uf'
        ELSE 'nao_resolvido'
    END AS descricao_metodo_resolucao_cidade,
    c.nome_cidade_origem,
    c.sigla_uf,
    c.nome_contratante,
    c.nome_responsavel_financeiro,
    c.descricao_endereco_cobranca,
    c.nome_bairro,
    c.descricao_complemento_endereco,
    c.numero_endereco,
    c.numero_cep,
    c.flag_cep_generico,
    c.tipo_documento_pessoa,
    c.numero_cpf_cnpj,
    c.flag_cpf_cnpj_valido,
    c.numero_telefone,
    c.flag_telefone_valido,
    c.numero_celular,
    c.flag_celular_valido,
    c.descricao_email,
    c.flag_email_multiplo,
    c.flag_email_valido,
    c.descricao_email_nfe,
    c.descricao_email_boleto_digital,
    c.flag_mojibake,
    c.flag_data_venda_anomala,
    c.flag_data_vencimento_invalida,
    c.flag_data_reajuste_invalida,
    c.flag_registro_tecnico,
    NVL(uac.quantidade_beneficiarios_ativos, 0) AS quantidade_beneficiarios_ativos,
    CASE
        WHEN c.status_ativo = 'Sim' AND NVL(uac.quantidade_beneficiarios_ativos, 0) = 0 THEN 1
        ELSE 0
    END AS flag_contrato_sem_beneficiario_ativo,
    c.carregado_em,
    c.sistema_origem
FROM {{ ref('stg_mvprd__contrato') }} c
LEFT JOIN {{ ref('int_municipio_de_para') }} m_cod
    ON m_cod.codigo_municipio_origem = c.codigo_cidade_origem
LEFT JOIN {{ ref('dbaps_municipio') }} m_nom
    ON m_nom.nome_municipio_chave = c.nome_cidade_chave
   AND m_nom.sigla_uf = c.sigla_uf
LEFT JOIN usuarios_ativos_por_contrato uac
    ON uac.codigo_contrato = c.codigo_contrato
