{{ config(materialized='view') }}

-- BLOQUEIO DE SEGURANÇA: nunca selecionar DS_SENHA, DS_SENHA_HASH, DS_SENHA_AUTORIZACAO,
-- DS_SALT, SALT, PORTAL_DS_SENHA_ALTERNATIVA nem PORTAL_CD_LOGIN_ALTERNATIVO.
WITH fonte AS (
    SELECT
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS cd_matricula,
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS cd_contrato,
        CAST(CD_CONTRATO_EMPRESARIAL_ANT AS NUMBER(10, 0)) AS cd_contrato_empresarial_ant,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS cd_plano,
        CAST(CD_MATRICULA_TEM AS NUMBER(12, 0)) AS cd_matricula_tem,
        CAST(CD_PESSOA AS NUMBER(12, 0)) AS cd_pessoa,
        CAST(CD_EMPRESA AS NUMBER(10, 0)) AS cd_empresa,
        CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS cd_multi_empresa,
        CAST(CD_PARENTESCO AS NUMBER(4, 0)) AS cd_parentesco,
        CAST(CD_DEPENDENCIA AS NUMBER(4, 0)) AS cd_dependencia,
        CAST(CD_FAMILIA AS NUMBER(10, 0)) AS cd_familia,
        TRIM(TO_CHAR(CD_FAMILIA_CONTRATO)) AS cd_familia_contrato,
        CAST(CD_MOT_DESLIGAMENTO AS NUMBER(10, 0)) AS cd_mot_desligamento_usuario,
        UPPER(TRIM(TO_CHAR(SN_ATIVO))) AS sn_ativo,
        {{ decode_sn('SN_ATIVO') }} AS ds_ativo,
        UPPER(TRIM(TO_CHAR(SN_TITULAR))) AS sn_titular,
        {{ decode_sn('SN_TITULAR') }} AS ds_titular,
        UPPER(TRIM(TO_CHAR(TP_USUARIO))) AS tp_usuario,
        {{ decode_tp_usuario('TP_USUARIO') }} AS ds_usuario,
        UPPER(TRIM(TO_CHAR(TP_SEXO))) AS tp_sexo,
        {{ decode_tp_sexo('TP_SEXO') }} AS ds_sexo,
        UPPER(TRIM(TO_CHAR(TP_ESTADO_CIVIL))) AS tp_estado_civil,
        DECODE(
            UPPER(TRIM(TO_CHAR(TP_ESTADO_CIVIL))),
            'S', 'Solteiro(a)',
            'C', 'Casado(a)',
            'D', 'Divorciado(a)',
            'V', 'Viúvo(a)',
            'U', 'União Estável',
            UPPER(TRIM(TO_CHAR(TP_ESTADO_CIVIL)))
        ) AS ds_estado_civil,
        UPPER(TRIM(TO_CHAR(SN_VIP))) AS sn_vip,
        {{ decode_sn('SN_VIP') }} AS ds_vip,
        UPPER(TRIM(TO_CHAR(SN_UNIVERSITARIO))) AS sn_universitario,
        {{ decode_sn('SN_UNIVERSITARIO') }} AS ds_universitario,
        UPPER(TRIM(TO_CHAR(SN_GERAR_BOLETO_PROPRIO))) AS sn_gerar_boleto_proprio,
        {{ decode_sn('SN_GERAR_BOLETO_PROPRIO') }} AS ds_gerar_boleto_proprio,
        UPPER(TRIM(TO_CHAR(SN_ENVIO_A1300))) AS sn_envio_a1300,
        CAST(NR_PARCELAS AS NUMBER(10, 0)) AS nr_parcelas_raw,
        {{ anular_sentinela(limpar_texto('NM_SEGURADO', upper_case=true)) }} AS nm_segurado,
        {{ anular_sentinela(limpar_texto('NM_MAE', upper_case=true)) }} AS nm_mae,
        {{ anular_sentinela(limpar_texto('NM_PAI', upper_case=true)) }} AS nm_pai,
        {{ anular_sentinela(limpar_texto('NM_CONJUGE', upper_case=true)) }} AS nm_conjuge,
        {{ anular_sentinela(limpar_texto('NM_SOCIAL', upper_case=true)) }} AS nm_social,
        {{ anular_sentinela(limpar_texto('NM_BENEFICIARIO_CARTEIRA', upper_case=true)) }} AS nm_beneficiario_carteira,
        CASE
            WHEN NR_CPF IS NOT NULL AND NR_CPF > 0 AND LENGTH(TO_CHAR(TRUNC(NR_CPF))) <= 11
            THEN LPAD(TO_CHAR(TRUNC(NR_CPF)), 11, '0')
            ELSE NULL
        END AS nr_cpf_lpad,
        {{ limpar_digitos('NR_CNS') }} AS nr_cns_digitos,
        CASE
            WHEN CD_PIS_PASEP IS NOT NULL AND CD_PIS_PASEP > 0 AND LENGTH(TO_CHAR(TRUNC(CD_PIS_PASEP))) <= 11
            THEN LPAD(TO_CHAR(TRUNC(CD_PIS_PASEP)), 11, '0')
            ELSE NULL
        END AS cd_pis_pasep,
        {{ limpar_digitos('NR_DN') }} AS nr_dn,
        {{ limpar_texto('NR_RG', upper_case=true) }} AS nr_rg,
        {{ limpar_texto('DS_ORGAO_EXPEDITOR', upper_case=true) }} AS ds_orgao_expeditor,
        CASE
            WHEN UPPER(TRIM(TO_CHAR(CD_UF_RG))) IN (
                'AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG',
                'PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'
            ) THEN UPPER(TRIM(TO_CHAR(CD_UF_RG)))
            ELSE NULL
        END AS cd_uf_rg,
        {{ limpar_digitos('NR_TELEFONE') }} AS nr_telefone,
        {{ limpar_digitos('NR_CELULAR') }} AS nr_celular,
        {{ limpar_digitos('NR_CELULAR_2') }} AS nr_celular_2,
        LOWER(TRIM(TO_CHAR(DS_EMAIL))) AS ds_email,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_2))) AS ds_email_2,
        {{ anular_sentinela(limpar_texto('DS_ENDERECO', upper_case=true)) }} AS ds_endereco,
        {{ anular_sentinela(limpar_texto('DS_BAIRRO', upper_case=true)) }} AS ds_bairro,
        {{ anular_sentinela(limpar_texto('DS_COMPLEMENTO', upper_case=true)) }} AS ds_complemento,
        {{ limpar_digitos('NR_CEP') }} AS nr_cep_digitos,
        CAST(CD_CIDADE AS NUMBER(10, 0)) AS cd_cidade_origem,
        CAST(CD_CIDADE_COM AS NUMBER(10, 0)) AS cd_cidade_com_origem,
        CAST(CD_NATURALIDADE AS NUMBER(10, 0)) AS cd_naturalidade_origem,
        {{ limpar_texto('NM_CIDADE', upper_case=true, remover_acentos=true) }} AS nm_cidade,
        {{ limpar_texto('NM_UF', upper_case=true) }} AS nm_uf,
        CAST(DT_NASCIMENTO AS DATE) AS dt_nascimento_raw,
        CAST(DT_CADASTRO AS DATE) AS dt_cadastro_raw,
        CAST(DT_COMISSAO_INICIAL AS DATE) AS dt_comissao_inicial_raw,
        CAST(DT_ADMISSAO AS DATE) AS dt_admissao_raw,
        CAST(DT_EXPEDICAO_RG AS DATE) AS dt_expedicao_rg_raw,
        CAST(DT_CASAMENTO AS DATE) AS dt_casamento_raw,
        CAST(DT_DESLIGAMENTO_PROGRAMADA AS DATE) AS dt_desligamento_programada,
        CAST(DT_CRIACAO AS DATE) AS dt_migracao_registro,
        CAST(TS_ULTIMA_SINCRONIZACAO AS TIMESTAMP) AS ts_ultima_sincronizacao,
        CASE
            WHEN REGEXP_LIKE(
                COALESCE(NM_SEGURADO, '') || ' ' || COALESCE(DS_ENDERECO, '') || ' ' || COALESCE(DS_BAIRRO, ''),
                UNISTR('\00C3[\0080-\00BF]|\00C2[\0080-\00BF]|\FFFD')
            ) THEN 1
            ELSE 0
        END AS fl_mojibake,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_usuario') }}
),

tratado AS (
    SELECT
        cd_matricula,
        cd_contrato,
        cd_contrato_empresarial_ant,
        cd_plano,
        cd_matricula_tem,
        cd_pessoa,
        cd_empresa,
        cd_multi_empresa,
        cd_parentesco,
        cd_dependencia,
        cd_familia,
        cd_familia_contrato,
        cd_mot_desligamento_usuario,
        sn_ativo,
        ds_ativo,
        sn_titular,
        ds_titular,
        tp_usuario,
        ds_usuario,
        CASE
            WHEN (sn_titular = 'S' AND tp_usuario = 'D') OR (sn_titular = 'N' AND tp_usuario = 'T') THEN 1
            ELSE 0
        END AS fl_conflito_titular_tipo,
        tp_sexo,
        ds_sexo,
        tp_estado_civil,
        ds_estado_civil,
        sn_vip,
        ds_vip,
        sn_universitario,
        ds_universitario,
        sn_gerar_boleto_proprio,
        ds_gerar_boleto_proprio,
        sn_envio_a1300,
        CASE WHEN nr_parcelas_raw = 999999 THEN NULL ELSE nr_parcelas_raw END AS nr_parcelas,
        CASE WHEN nr_parcelas_raw = 999999 THEN 1 ELSE 0 END AS fl_nr_parcelas_sentinela,
        nm_segurado,
        nm_mae,
        nm_pai,
        nm_conjuge,
        nm_social,
        nm_beneficiario_carteira,
        CASE
            WHEN nr_cpf_lpad IS NULL OR REGEXP_LIKE(nr_cpf_lpad, '^([0-9])\1{10}$') THEN NULL
            ELSE nr_cpf_lpad
        END AS nr_cpf,
        {{ validar_cpf_dv('nr_cpf_lpad') }} AS fl_cpf_valido,
        CASE
            WHEN {{ validar_cns_dv('nr_cns_digitos') }} = 1 THEN nr_cns_digitos
            ELSE NULL
        END AS nr_cns,
        {{ validar_cns_dv('nr_cns_digitos') }} AS fl_cns_valido,
        CASE
            WHEN nr_cns_digitos IS NULL THEN NULL
            WHEN {{ validar_cns_dv('nr_cns_digitos') }} = 1 THEN 'valido'
            WHEN LENGTH(nr_cns_digitos) = 11 THEN 'tamanho_11_provavel_cpf'
            WHEN NOT REGEXP_LIKE(nr_cns_digitos, '^[1-9][0-9]{14}$') THEN 'formato_invalido'
            ELSE 'dv_invalido'
        END AS tp_anomalia_cns,
        cd_pis_pasep,
        nr_dn,
        CASE
            WHEN nr_dn IS NULL THEN NULL
            WHEN REGEXP_LIKE(nr_dn, '^[0-9]{11}$') THEN 1
            ELSE 0
        END AS fl_dn_valido,
        nr_rg,
        ds_orgao_expeditor,
        cd_uf_rg,
        nr_telefone,
        CASE WHEN nr_telefone IS NULL THEN NULL WHEN LENGTH(nr_telefone) IN (10, 11) THEN 1 ELSE 0 END AS fl_telefone_valido,
        nr_celular,
        CASE WHEN nr_celular IS NULL THEN NULL WHEN LENGTH(nr_celular) = 11 THEN 1 ELSE 0 END AS fl_celular_valido,
        nr_celular_2,
        ds_email,
        CASE WHEN INSTR(ds_email, ';') > 0 OR INSTR(ds_email, ',') > 0 THEN 1 ELSE 0 END AS fl_email_multiplo,
        CASE
            WHEN ds_email IS NULL THEN NULL
            WHEN REGEXP_LIKE(ds_email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN 1
            ELSE 0
        END AS fl_email_valido,
        ds_email_2,
        ds_endereco,
        ds_bairro,
        ds_complemento,
        CASE WHEN nr_cep_digitos IS NOT NULL THEN LPAD(SUBSTR(nr_cep_digitos, 1, 8), 8, '0') ELSE NULL END AS nr_cep,
        CASE
            WHEN nr_cep_digitos IS NOT NULL AND LPAD(SUBSTR(nr_cep_digitos, 1, 8), 8, '0') LIKE '%000' THEN 1
            ELSE 0
        END AS fl_cep_generico,
        cd_cidade_origem,
        cd_cidade_com_origem,
        cd_naturalidade_origem,
        nm_cidade,
        nm_uf,
        CASE WHEN dt_nascimento_raw <= DATE '1900-01-01' THEN NULL ELSE TRUNC(dt_nascimento_raw) END AS dt_nascimento,
        CASE
            WHEN dt_nascimento_raw > DATE '1900-01-01' AND MONTHS_BETWEEN(SYSDATE, dt_nascimento_raw) / 12 > 110 THEN 1
            ELSE 0
        END AS fl_idade_acima_110,
        CASE WHEN dt_cadastro_raw = DATE '1900-01-01' THEN NULL ELSE TRUNC(dt_cadastro_raw) END AS dt_cadastro,
        CASE WHEN dt_cadastro_raw > SYSDATE THEN 1 ELSE 0 END AS fl_inclusao_futura,
        CASE WHEN dt_comissao_inicial_raw = DATE '1900-01-01' THEN NULL ELSE TRUNC(dt_comissao_inicial_raw) END AS dt_comissao_inicial,
        CASE
            WHEN dt_admissao_raw IS NOT NULL AND dt_nascimento_raw > DATE '1900-01-01' AND dt_admissao_raw < dt_nascimento_raw THEN NULL
            ELSE TRUNC(dt_admissao_raw)
        END AS dt_admissao,
        CASE
            WHEN dt_expedicao_rg_raw IS NOT NULL AND dt_nascimento_raw > DATE '1900-01-01' AND dt_expedicao_rg_raw < dt_nascimento_raw THEN NULL
            ELSE TRUNC(dt_expedicao_rg_raw)
        END AS dt_expedicao_rg,
        CASE
            WHEN dt_casamento_raw IS NOT NULL AND dt_nascimento_raw > DATE '1900-01-01' AND dt_casamento_raw < dt_nascimento_raw THEN NULL
            ELSE TRUNC(dt_casamento_raw)
        END AS dt_casamento,
        dt_desligamento_programada,
        dt_migracao_registro,
        ts_ultima_sincronizacao,
        fl_mojibake,
        CASE
            WHEN cd_matricula < 0 OR cd_plano < 0 OR cd_contrato < 0 OR cd_pessoa < 0 THEN 1
            ELSE 0
        END AS fl_registro_tecnico,
        carregado_em,
        sistema_origem
    FROM fonte
)

SELECT * FROM tratado
