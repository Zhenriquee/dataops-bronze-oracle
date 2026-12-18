{{ config(materialized='table') }}

WITH usuarios_ativos_por_contrato AS (
    SELECT
        cd_contrato,
        COUNT(*) AS qtd_usuarios_ativos
    FROM {{ ref('stg_mvprd__usuario') }}
    WHERE sn_ativo = 'S'
      AND cd_contrato IS NOT NULL
    GROUP BY cd_contrato
)

SELECT
    c.cd_contrato,
    c.cd_vendedor,
    c.cd_metodo_venda,
    c.dt_venda,
    c.nr_dia_vencimento,
    c.fl_dia_vencimento_atipico,
    c.cd_matricula_titular_resp,
    c.cd_mat_dependente_resp,
    c.cd_empresa,
    c.cd_multi_empresa,
    c.cd_plano,
    c.cd_plano_fat_minimo,
    c.cd_carteira_contrato,
    c.cd_contrato_categoria,
    c.cd_contrato_tem,
    c.cd_contrato_resp_cobranca,
    c.cd_contrato_camara,
    c.dt_cadastro,
    c.dt_vencimento_contrato,
    c.dt_ultimo_reajuste,
    c.dt_prox_reajuste,
    c.sn_ativo,
    c.ds_ativo,
    c.tp_contrato,
    c.tp_contrato_real,
    c.tp_cobranca,
    c.tp_mensalidade,
    c.tp_situacao_atual,
    c.tp_usuario,
    c.sn_auto_renovacao,
    c.ds_auto_renovacao,
    c.sn_remido,
    c.ds_remido,
    c.sn_vitalicio,
    c.ds_vitalicio,
    c.sn_auto_gestao,
    c.ds_auto_gestao,
    c.sn_cobranca,
    c.ds_cobranca,
    c.sn_sib,
    c.ds_sib,
    c.sn_sip,
    c.ds_sip,
    c.sn_patrocinio,
    c.ds_patrocinio,
    c.tp_separacao_titulo,
    c.vl_percentual_multa,
    c.vl_juros_mora,
    c.fl_escala_multa_anomala,
    c.nr_qtde_vidas_inicial,
    c.qt_vidas_esperadas,
    c.cd_cidade_origem,
    COALESCE(
        CASE WHEN m_cod.cd_municipio_oficial IS NOT NULL AND (c.nm_uf IS NULL OR m_cod.cd_uf = c.nm_uf) THEN m_cod.cd_municipio_oficial END,
        m_nom.cd_municipio
    ) AS cd_municipio_oficial,
    CASE
        WHEN m_cod.cd_municipio_oficial IS NOT NULL AND (c.nm_uf IS NULL OR m_cod.cd_uf = c.nm_uf) THEN 'codigo_oficial'
        WHEN m_nom.cd_municipio IS NOT NULL THEN 'de_para_nome_uf'
        ELSE 'nao_resolvido'
    END AS ds_metodo_resolucao_cidade,
    c.nm_cidade,
    c.nm_uf,
    c.nm_contratante,
    c.nm_responsavel_financeiro,
    c.ds_endereco_cobranca,
    c.ds_bairro,
    c.ds_complemento,
    c.nr_endereco,
    c.nr_cep,
    c.fl_cep_generico,
    c.tp_documento_pessoa,
    c.nr_cpf_cgc,
    c.fl_cpf_cnpj_valido,
    c.nr_telefone,
    c.fl_telefone_valido,
    c.nr_celular,
    c.fl_celular_valido,
    c.ds_email,
    c.fl_email_multiplo,
    c.fl_email_valido,
    c.ds_email_nfe,
    c.ds_email_boleto_digital,
    c.fl_mojibake,
    c.fl_dt_venda_anomala,
    c.fl_dt_vencimento_invalida,
    c.fl_dt_reajuste_invalida,
    c.fl_registro_tecnico,
    NVL(uac.qtd_usuarios_ativos, 0) AS qtd_usuarios_ativos,
    CASE
        WHEN c.sn_ativo = 'S' AND NVL(uac.qtd_usuarios_ativos, 0) = 0 THEN 1
        ELSE 0
    END AS fl_contrato_sem_usuario_ativo,
    c.carregado_em,
    c.sistema_origem
FROM {{ ref('stg_mvprd__contrato') }} c
LEFT JOIN {{ ref('int_municipio_de_para') }} m_cod
    ON m_cod.cd_municipio_origem = c.cd_cidade_origem
LEFT JOIN {{ ref('prata_municipio') }} m_nom
    ON m_nom.ds_municipio_chave = c.nm_cidade_chave
   AND m_nom.cd_uf = c.nm_uf
LEFT JOIN usuarios_ativos_por_contrato uac
    ON uac.cd_contrato = c.cd_contrato
