{{ config(materialized='view') }}

-- BLOQUEIO DE SEGURANÇA: nunca selecionar DS_SENHA, DS_SENHA_HASH, DS_SENHA_AUTORIZACAO,
-- DS_SALT, SALT, PORTAL_DS_SENHA_ALTERNATIVA nem PORTAL_CD_LOGIN_ALTERNATIVO.
WITH fonte AS (
    SELECT
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS codigo_beneficiario,
        {{ anular_sentinela(limpar_texto('CD_MAT_ALTERNATIVA', upper_case=true)) }} AS codigo_matricula_alternativa,
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS codigo_contrato,
        CAST(CD_CONTRATO_EMPRESARIAL_ANT AS NUMBER(10, 0)) AS codigo_contrato_empresarial_anterior,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
        CAST(CD_MATRICULA_TEM AS NUMBER(12, 0)) AS codigo_beneficiario_titular,
        CAST(CD_PESSOA AS NUMBER(12, 0)) AS codigo_pessoa,
        CAST(CD_EMPRESA AS NUMBER(10, 0)) AS codigo_empresa_cliente,
        CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS codigo_empresa_operadora,
        CAST(CD_PARENTESCO AS NUMBER(4, 0)) AS codigo_parentesco,
        CAST(CD_DEPENDENCIA AS NUMBER(4, 0)) AS codigo_dependencia,
        CAST(CD_FAMILIA AS NUMBER(10, 0)) AS codigo_familia,
        TRIM(TO_CHAR(CD_FAMILIA_CONTRATO)) AS codigo_familia_contrato,
        CAST(CD_MOT_DESLIGAMENTO AS NUMBER(10, 0)) AS codigo_motivo_desligamento_usuario,
        {{ decode_sn('SN_ATIVO') }} AS status_ativo,
        {{ decode_sn('SN_TITULAR') }} AS indicador_titular,
        {{ decode_tp_usuario('TP_USUARIO') }} AS tipo_beneficiario,
        {{ decode_tp_sexo('TP_SEXO') }} AS descricao_sexo,
        {{ decode_tp_estado_civil('TP_ESTADO_CIVIL') }} AS descricao_estado_civil,
        {{ decode_sn('SN_VIP') }} AS indicador_vip,
        {{ decode_sn('SN_UNIVERSITARIO') }} AS indicador_universitario,
        {{ decode_sn('SN_GERAR_BOLETO_PROPRIO') }} AS indicador_boleto_proprio,
        {{ decode_sn('SN_ENVIO_A1300') }} AS indicador_envio_a1300,
        CAST(NR_PARCELAS AS NUMBER(10, 0)) AS quantidade_parcelas_raw,
        {{ anular_sentinela(limpar_texto('NM_SEGURADO', upper_case=true)) }} AS nome_beneficiario,
        {{ anular_sentinela(limpar_texto('NM_MAE', upper_case=true)) }} AS nome_mae,
        {{ anular_sentinela(limpar_texto('NM_PAI', upper_case=true)) }} AS nome_pai,
        {{ anular_sentinela(limpar_texto('NM_CONJUGE', upper_case=true)) }} AS nome_conjuge,
        {{ anular_sentinela(limpar_texto('NM_SOCIAL', upper_case=true)) }} AS nome_social,
        {{ anular_sentinela(limpar_texto('NM_BENEFICIARIO_CARTEIRA', upper_case=true)) }} AS nome_beneficiario_carteira,
        CASE
            WHEN NR_CPF IS NOT NULL AND NR_CPF > 0 AND LENGTH(TO_CHAR(TRUNC(NR_CPF))) <= 11
            THEN LPAD(TO_CHAR(TRUNC(NR_CPF)), 11, '0')
            ELSE NULL
        END AS numero_cpf_lpad,
        {{ limpar_digitos('NR_CNS') }} AS numero_cns_digitos,
        CASE
            WHEN CD_PIS_PASEP IS NOT NULL AND CD_PIS_PASEP > 0 AND LENGTH(TO_CHAR(TRUNC(CD_PIS_PASEP))) <= 11
            THEN LPAD(TO_CHAR(TRUNC(CD_PIS_PASEP)), 11, '0')
            ELSE NULL
        END AS numero_pis_pasep,
        {{ limpar_digitos('NR_DN') }} AS numero_declaracao_nascido_vivo,
        {{ limpar_texto('NR_RG', upper_case=true) }} AS numero_rg,
        {{ limpar_texto('DS_ORGAO_EXPEDITOR', upper_case=true) }} AS nome_orgao_expeditor_rg,
        CASE
            WHEN UPPER(TRIM(TO_CHAR(CD_UF_RG))) IN (
                'AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG',
                'PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'
            ) THEN UPPER(TRIM(TO_CHAR(CD_UF_RG)))
            ELSE NULL
        END AS sigla_uf_rg,
        {{ limpar_digitos('NR_TELEFONE') }} AS numero_telefone,
        {{ limpar_digitos('NR_CELULAR') }} AS numero_celular,
        {{ limpar_digitos('NR_CELULAR_2') }} AS numero_celular_secundario,
        LOWER(TRIM(TO_CHAR(DS_EMAIL))) AS descricao_email,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_2))) AS descricao_email_secundario,
        {{ anular_sentinela(limpar_texto('DS_ENDERECO', upper_case=true)) }} AS descricao_endereco_residencial,
        {{ anular_sentinela(limpar_texto('DS_BAIRRO', upper_case=true)) }} AS nome_bairro_residencial,
        {{ anular_sentinela(limpar_texto('DS_COMPLEMENTO', upper_case=true)) }} AS descricao_complemento_residencial,
        {{ limpar_digitos('NR_CEP') }} AS numero_cep_digitos,
        CAST(CD_CIDADE AS NUMBER(10, 0)) AS codigo_cidade_residencia_origem,
        CAST(CD_CIDADE_COM AS NUMBER(10, 0)) AS codigo_cidade_comercial_origem,
        CAST(CD_NATURALIDADE AS NUMBER(10, 0)) AS codigo_cidade_naturalidade_origem,
        {{ limpar_texto('NM_CIDADE', upper_case=true, remover_acentos=true) }} AS nome_cidade_origem,
        {{ limpar_texto('NM_UF', upper_case=true) }} AS sigla_uf,
        CAST(DT_NASCIMENTO AS DATE) AS data_nascimento_raw,
        CAST(DT_CADASTRO AS DATE) AS data_cadastro_raw,
        CAST(DT_COMISSAO_INICIAL AS DATE) AS data_comissao_inicial_raw,
        CAST(DT_ADMISSAO AS DATE) AS data_admissao_raw,
        CAST(DT_EXPEDICAO_RG AS DATE) AS data_expedicao_rg_raw,
        CAST(DT_CASAMENTO AS DATE) AS data_casamento_raw,
        CAST(DT_DESLIGAMENTO_PROGRAMADA AS DATE) AS data_desligamento_programada,
        CAST(DT_CRIACAO AS DATE) AS data_migracao_registro,
        CAST(TS_ULTIMA_SINCRONIZACAO AS TIMESTAMP) AS data_hora_ultima_sincronizacao,
        CASE
            WHEN REGEXP_LIKE(
                COALESCE(NM_SEGURADO, '') || ' ' || COALESCE(DS_ENDERECO, '') || ' ' || COALESCE(DS_BAIRRO, ''),
                UNISTR('\00C3[\0080-\00BF]|\00C2[\0080-\00BF]|\FFFD')
            ) THEN 1
            ELSE 0
        END AS flag_mojibake,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_usuario') }}
)

SELECT
    codigo_beneficiario,
    codigo_matricula_alternativa,
    codigo_contrato,
    codigo_contrato_empresarial_anterior,
    codigo_plano,
    codigo_beneficiario_titular,
    codigo_pessoa,
    codigo_empresa_cliente,
    codigo_empresa_operadora,
    codigo_parentesco,
    codigo_dependencia,
    codigo_familia,
    codigo_familia_contrato,
    codigo_motivo_desligamento_usuario,
    status_ativo,
    indicador_titular,
    tipo_beneficiario,
    CASE
        WHEN (indicador_titular = 'Sim' AND tipo_beneficiario = 'Dependente')
          OR (indicador_titular = 'Não' AND tipo_beneficiario = 'Titular')
        THEN 1
        ELSE 0
    END AS flag_conflito_titular_tipo,
    descricao_sexo,
    descricao_estado_civil,
    indicador_vip,
    indicador_universitario,
    indicador_boleto_proprio,
    indicador_envio_a1300,
    CASE WHEN quantidade_parcelas_raw = 999999 THEN NULL ELSE quantidade_parcelas_raw END AS quantidade_parcelas,
    CASE WHEN quantidade_parcelas_raw = 999999 THEN 1 ELSE 0 END AS flag_parcelas_sentinela,
    nome_beneficiario,
    nome_mae,
    nome_pai,
    nome_conjuge,
    nome_social,
    nome_beneficiario_carteira,
    CASE
        WHEN numero_cpf_lpad IS NULL OR REGEXP_LIKE(numero_cpf_lpad, '^([0-9])\1{10}$') THEN NULL
        ELSE numero_cpf_lpad
    END AS numero_cpf,
    {{ validar_cpf_dv('numero_cpf_lpad') }} AS flag_cpf_valido,
    CASE
        WHEN {{ validar_cns_dv('numero_cns_digitos') }} = 1 THEN numero_cns_digitos
        ELSE NULL
    END AS numero_cns,
    {{ validar_cns_dv('numero_cns_digitos') }} AS flag_cns_valido,
    CASE
        WHEN numero_cns_digitos IS NULL THEN NULL
        WHEN {{ validar_cns_dv('numero_cns_digitos') }} = 1 THEN 'valido'
        WHEN LENGTH(numero_cns_digitos) = 11 THEN 'tamanho_11_provavel_cpf'
        WHEN NOT REGEXP_LIKE(numero_cns_digitos, '^[1-9][0-9]{14}$') THEN 'formato_invalido'
        ELSE 'dv_invalido'
    END AS tipo_anomalia_cns,
    numero_pis_pasep,
    numero_declaracao_nascido_vivo,
    CASE
        WHEN numero_declaracao_nascido_vivo IS NULL THEN NULL
        WHEN REGEXP_LIKE(numero_declaracao_nascido_vivo, '^[0-9]{11}$') THEN 1
        ELSE 0
    END AS flag_dn_valido,
    numero_rg,
    nome_orgao_expeditor_rg,
    sigla_uf_rg,
    numero_telefone,
    CASE WHEN numero_telefone IS NULL THEN NULL WHEN LENGTH(numero_telefone) IN (10, 11) THEN 1 ELSE 0 END AS flag_telefone_valido,
    numero_celular,
    CASE WHEN numero_celular IS NULL THEN NULL WHEN LENGTH(numero_celular) = 11 THEN 1 ELSE 0 END AS flag_celular_valido,
    numero_celular_secundario,
    descricao_email,
    CASE WHEN INSTR(descricao_email, ';') > 0 OR INSTR(descricao_email, ',') > 0 THEN 1 ELSE 0 END AS flag_email_multiplo,
    CASE
        WHEN descricao_email IS NULL THEN NULL
        WHEN REGEXP_LIKE(descricao_email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN 1
        ELSE 0
    END AS flag_email_valido,
    descricao_email_secundario,
    descricao_endereco_residencial,
    nome_bairro_residencial,
    descricao_complemento_residencial,
    CASE WHEN numero_cep_digitos IS NOT NULL THEN LPAD(SUBSTR(numero_cep_digitos, 1, 8), 8, '0') ELSE NULL END AS numero_cep,
    CASE
        WHEN numero_cep_digitos IS NOT NULL AND LPAD(SUBSTR(numero_cep_digitos, 1, 8), 8, '0') LIKE '%000' THEN 1
        ELSE 0
    END AS flag_cep_generico,
    codigo_cidade_residencia_origem,
    codigo_cidade_comercial_origem,
    codigo_cidade_naturalidade_origem,
    nome_cidade_origem,
    sigla_uf,
    CASE WHEN data_nascimento_raw <= DATE '1900-01-01' THEN NULL ELSE TRUNC(data_nascimento_raw) END AS data_nascimento,
    CASE
        WHEN data_nascimento_raw > DATE '1900-01-01' AND MONTHS_BETWEEN(SYSDATE, data_nascimento_raw) / 12 > 110 THEN 1
        ELSE 0
    END AS flag_idade_acima_110,
    CASE WHEN data_cadastro_raw = DATE '1900-01-01' THEN NULL ELSE TRUNC(data_cadastro_raw) END AS data_cadastro,
    CASE WHEN data_cadastro_raw > SYSDATE THEN 1 ELSE 0 END AS flag_inclusao_futura,
    CASE WHEN data_comissao_inicial_raw = DATE '1900-01-01' THEN NULL ELSE TRUNC(data_comissao_inicial_raw) END AS data_comissao_inicial,
    CASE
        WHEN data_admissao_raw IS NOT NULL AND data_nascimento_raw > DATE '1900-01-01' AND data_admissao_raw < data_nascimento_raw THEN NULL
        ELSE TRUNC(data_admissao_raw)
    END AS data_admissao,
    CASE
        WHEN data_expedicao_rg_raw IS NOT NULL AND data_nascimento_raw > DATE '1900-01-01' AND data_expedicao_rg_raw < data_nascimento_raw THEN NULL
        ELSE TRUNC(data_expedicao_rg_raw)
    END AS data_expedicao_rg,
    CASE
        WHEN data_casamento_raw IS NOT NULL AND data_nascimento_raw > DATE '1900-01-01' AND data_casamento_raw < data_nascimento_raw THEN NULL
        ELSE TRUNC(data_casamento_raw)
    END AS data_casamento,
    data_desligamento_programada,
    data_migracao_registro,
    data_hora_ultima_sincronizacao,
    flag_mojibake,
    CASE
        WHEN codigo_beneficiario < 0 OR codigo_plano < 0 OR codigo_contrato < 0 OR codigo_pessoa < 0 THEN 1
        ELSE 0
    END AS flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM fonte
