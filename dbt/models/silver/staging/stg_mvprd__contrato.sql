{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS cd_contrato,
        CAST(CD_VENDEDOR AS NUMBER(10, 0)) AS cd_vendedor,
        CAST(CD_METODO_VENDA AS NUMBER(10, 0)) AS cd_metodo_venda,
        CAST(DT_VENDA AS DATE) AS dt_venda,
        CAST(NR_DIA_VENCIMENTO AS NUMBER(4, 0)) AS nr_dia_vencimento,
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS cd_matricula_titular_resp,
        CAST(CD_MAT_DEPENDENTE_RESP AS NUMBER(12, 0)) AS cd_mat_dependente_resp,
        CAST(CD_EMPRESA AS NUMBER(10, 0)) AS cd_empresa,
        CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS cd_multi_empresa,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS cd_plano,
        CAST(CD_PLANO_FAT_MINIMO AS NUMBER(20, 0)) AS cd_plano_fat_minimo,
        CAST(CD_CARTEIRA_CONTRATO AS NUMBER(10, 0)) AS cd_carteira_contrato,
        CAST(CD_CONTRATO_CATEGORIA AS NUMBER(10, 0)) AS cd_contrato_categoria,
        CAST(CD_CONTRATO_TEM AS NUMBER(10, 0)) AS cd_contrato_tem,
        CAST(CD_CONTRATO_RESP_COBRANCA AS NUMBER(10, 0)) AS cd_contrato_resp_cobranca,
        CAST(CD_CONTRATO_CAMARA AS NUMBER(10, 0)) AS cd_contrato_camara,
        CAST(DT_CADASTRO AS DATE) AS dt_cadastro,
        CAST(DT_VENCIMENTO_CONTRATO AS DATE) AS dt_vencimento_contrato,
        CAST(DT_ULTIMO_REAJUSTE AS DATE) AS dt_ultimo_reajuste,
        CAST(DT_PROX_REAJUSTE AS DATE) AS dt_prox_reajuste,
        UPPER(TRIM(TO_CHAR(SN_ATIVO))) AS sn_ativo,
        {{ decode_sn('SN_ATIVO') }} AS ds_ativo,
        TRIM(TO_CHAR(TP_CONTRATO)) AS tp_contrato,
        TRIM(TO_CHAR(TP_CONTRATO_REAL)) AS tp_contrato_real,
        TRIM(TO_CHAR(TP_COBRANCA)) AS tp_cobranca,
        TRIM(TO_CHAR(TP_MENSALIDADE)) AS tp_mensalidade,
        TRIM(TO_CHAR(TP_SITUACAO_ATUAL)) AS tp_situacao_atual,
        TRIM(TO_CHAR(TP_USUARIO)) AS tp_usuario,
        UPPER(TRIM(TO_CHAR(SN_AUTO_RENOVACAO))) AS sn_auto_renovacao,
        {{ decode_sn('SN_AUTO_RENOVACAO') }} AS ds_auto_renovacao,
        UPPER(TRIM(TO_CHAR(SN_REMIDO))) AS sn_remido,
        {{ decode_sn('SN_REMIDO') }} AS ds_remido,
        UPPER(TRIM(TO_CHAR(SN_VITALICIO))) AS sn_vitalicio,
        {{ decode_sn('SN_VITALICIO') }} AS ds_vitalicio,
        UPPER(TRIM(TO_CHAR(SN_AUTO_GESTAO))) AS sn_auto_gestao,
        {{ decode_sn('SN_AUTO_GESTAO') }} AS ds_auto_gestao,
        UPPER(TRIM(TO_CHAR(SN_COBRANCA))) AS sn_cobranca,
        {{ decode_sn('SN_COBRANCA') }} AS ds_cobranca,
        UPPER(TRIM(TO_CHAR(SN_SIB))) AS sn_sib,
        {{ decode_sn('SN_SIB') }} AS ds_sib,
        UPPER(TRIM(TO_CHAR(SN_SIP))) AS sn_sip,
        {{ decode_sn('SN_SIP') }} AS ds_sip,
        UPPER(TRIM(TO_CHAR(SN_PATROCINIO))) AS sn_patrocinio,
        {{ decode_sn('SN_PATROCINIO') }} AS ds_patrocinio,
        NULLIF(UPPER(TRIM(TO_CHAR(TP_SEPARACAO_TITULO))), 'NULL') AS tp_separacao_titulo,
        CAST(VL_PERCENTUAL_MULTA AS NUMBER(10, 4)) AS vl_percentual_multa,
        CAST(VL_JUROS_MORA AS NUMBER(10, 4)) AS vl_juros_mora,
        CAST(NR_QTDE_VIDAS_INICIAL AS NUMBER(10, 0)) AS nr_qtde_vidas_inicial,
        CAST(QT_VIDAS_ESPERADAS AS NUMBER(10, 0)) AS qt_vidas_esperadas,
        CAST(CD_CIDADE AS NUMBER(10, 0)) AS cd_cidade_origem,
        {{ limpar_texto('NM_CIDADE', upper_case=true, remover_acentos=true) }} AS nm_cidade,
        {{ normalizar_chave_texto('NM_CIDADE') }} AS nm_cidade_chave,
        {{ limpar_texto('NM_UF', upper_case=true) }} AS nm_uf,
        {{ anular_sentinela(limpar_texto('NM_CONTRATANTE', upper_case=true)) }} AS nm_contratante,
        {{ anular_sentinela(limpar_texto('NM_RESPONSAVEL_FINANCEIRO', upper_case=true)) }} AS nm_responsavel_financeiro,
        {{ anular_sentinela(limpar_texto('DS_ENDERECO_COBRANCA', upper_case=true)) }} AS ds_endereco_cobranca,
        {{ anular_sentinela(limpar_texto('DS_BAIRRO', upper_case=true)) }} AS ds_bairro,
        {{ anular_sentinela(limpar_texto('DS_COMPLEMENTO', upper_case=true)) }} AS ds_complemento,
        CASE
            WHEN UPPER(TRIM(TO_CHAR(NR_ENDERECO))) IN ('0', 'S/N', 'SN', 'S N') THEN 'S/N'
            ELSE {{ anular_sentinela(limpar_texto('NR_ENDERECO', upper_case=true)) }}
        END AS nr_endereco,
        {{ limpar_digitos('NR_CEP') }} AS nr_cep_digitos,
        {{ limpar_digitos('NR_CPF_CGC') }} AS nr_cpf_cgc_digitos,
        {{ limpar_digitos('NR_TELEFONE') }} AS nr_telefone,
        {{ limpar_digitos('NR_CELULAR') }} AS nr_celular,
        LOWER(TRIM(TO_CHAR(DS_EMAIL))) AS ds_email,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_NFE))) AS ds_email_nfe,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_BOLETO_DIGITAL))) AS ds_email_boleto_digital,
        CASE
            WHEN REGEXP_LIKE(
                COALESCE(NM_RESPONSAVEL_FINANCEIRO, '') || ' ' || COALESCE(DS_ENDERECO_COBRANCA, '') || ' ' || COALESCE(DS_BAIRRO, ''),
                UNISTR('\00C3[\0080-\00BF]|\00C2[\0080-\00BF]|\FFFD')
            ) THEN 1
            ELSE 0
        END AS fl_mojibake,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_contrato') }}
    -- Excluídas: NR_CPF_CGC_BACKUP (diverge/perde zero à esquerda) e colunas 100% nulas
),

tratado AS (
    SELECT
        cd_contrato,
        cd_vendedor,
        cd_metodo_venda,
        dt_venda,
        nr_dia_vencimento,
        CASE WHEN nr_dia_vencimento NOT BETWEEN 1 AND 31 THEN 1 ELSE 0 END AS fl_dia_vencimento_atipico,
        cd_matricula_titular_resp,
        cd_mat_dependente_resp,
        cd_empresa,
        cd_multi_empresa,
        cd_plano,
        cd_plano_fat_minimo,
        cd_carteira_contrato,
        cd_contrato_categoria,
        cd_contrato_tem,
        cd_contrato_resp_cobranca,
        cd_contrato_camara,
        dt_cadastro,
        dt_vencimento_contrato,
        dt_ultimo_reajuste,
        dt_prox_reajuste,
        sn_ativo,
        ds_ativo,
        tp_contrato,
        tp_contrato_real,
        tp_cobranca,
        tp_mensalidade,
        tp_situacao_atual,
        tp_usuario,
        sn_auto_renovacao,
        ds_auto_renovacao,
        sn_remido,
        ds_remido,
        sn_vitalicio,
        ds_vitalicio,
        sn_auto_gestao,
        ds_auto_gestao,
        sn_cobranca,
        ds_cobranca,
        sn_sib,
        ds_sib,
        sn_sip,
        ds_sip,
        sn_patrocinio,
        ds_patrocinio,
        tp_separacao_titulo,
        vl_percentual_multa,
        vl_juros_mora,
        CASE WHEN vl_percentual_multa > 0 AND vl_percentual_multa < 1 THEN 1 ELSE 0 END AS fl_escala_multa_anomala,
        nr_qtde_vidas_inicial,
        qt_vidas_esperadas,
        cd_cidade_origem,
        nm_cidade,
        nm_cidade_chave,
        nm_uf,
        nm_contratante,
        nm_responsavel_financeiro,
        ds_endereco_cobranca,
        ds_bairro,
        ds_complemento,
        nr_endereco,
        CASE
            WHEN nr_cep_digitos IS NOT NULL THEN LPAD(SUBSTR(nr_cep_digitos, 1, 8), 8, '0')
            ELSE NULL
        END AS nr_cep,
        CASE
            WHEN nr_cep_digitos IS NOT NULL AND LPAD(SUBSTR(nr_cep_digitos, 1, 8), 8, '0') LIKE '%000' THEN 1
            ELSE 0
        END AS fl_cep_generico,
        CASE
            WHEN LENGTH(nr_cpf_cgc_digitos) = 11 THEN 'CPF'
            WHEN LENGTH(nr_cpf_cgc_digitos) = 14 THEN 'CNPJ'
            WHEN nr_cpf_cgc_digitos IS NOT NULL THEN 'INVALIDO'
            ELSE NULL
        END AS tp_documento_pessoa,
        nr_cpf_cgc_digitos AS nr_cpf_cgc,
        CASE
            WHEN nr_cpf_cgc_digitos IS NULL THEN NULL
            WHEN LENGTH(nr_cpf_cgc_digitos) = 11 THEN {{ validar_cpf_dv('nr_cpf_cgc_digitos') }}
            WHEN LENGTH(nr_cpf_cgc_digitos) = 14 THEN {{ validar_cnpj_dv('nr_cpf_cgc_digitos') }}
            ELSE 0
        END AS fl_cpf_cnpj_valido,
        nr_telefone,
        CASE WHEN nr_telefone IS NULL THEN NULL WHEN LENGTH(nr_telefone) IN (10, 11) THEN 1 ELSE 0 END AS fl_telefone_valido,
        nr_celular,
        CASE WHEN nr_celular IS NULL THEN NULL WHEN LENGTH(nr_celular) IN (10, 11) THEN 1 ELSE 0 END AS fl_celular_valido,
        ds_email,
        CASE WHEN INSTR(ds_email, ';') > 0 OR INSTR(ds_email, ',') > 0 THEN 1 ELSE 0 END AS fl_email_multiplo,
        CASE
            WHEN ds_email IS NULL THEN NULL
            WHEN REGEXP_LIKE(ds_email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN 1
            ELSE 0
        END AS fl_email_valido,
        ds_email_nfe,
        ds_email_boleto_digital,
        fl_mojibake,
        CASE WHEN dt_venda < DATE '1990-01-01' OR dt_venda > SYSDATE THEN 1 ELSE 0 END AS fl_dt_venda_anomala,
        CASE WHEN dt_vencimento_contrato < dt_venda THEN 1 ELSE 0 END AS fl_dt_vencimento_invalida,
        CASE
            WHEN dt_ultimo_reajuste < dt_venda OR dt_prox_reajuste < dt_ultimo_reajuste THEN 1
            ELSE 0
        END AS fl_dt_reajuste_invalida,
        CASE WHEN cd_contrato IN (-1, -2) OR cd_contrato < 0 THEN 1 ELSE 0 END AS fl_registro_tecnico,
        carregado_em,
        sistema_origem
    FROM fonte
)

SELECT * FROM tratado
