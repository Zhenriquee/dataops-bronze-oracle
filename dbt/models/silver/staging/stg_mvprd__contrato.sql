{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS codigo_contrato,
        CAST(CD_VENDEDOR AS NUMBER(10, 0)) AS codigo_vendedor,
        CAST(CD_METODO_VENDA AS NUMBER(10, 0)) AS codigo_metodo_venda,
        CAST(DT_VENDA AS DATE) AS data_venda,
        CAST(NR_DIA_VENCIMENTO AS NUMBER(4, 0)) AS numero_dia_vencimento,
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS codigo_beneficiario_titular_resp,
        CAST(CD_MAT_DEPENDENTE_RESP AS NUMBER(12, 0)) AS codigo_beneficiario_dep_resp,
        CAST(CD_EMPRESA AS NUMBER(10, 0)) AS codigo_empresa_cliente,
        CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS codigo_empresa_operadora,
        CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
        CAST(CD_PLANO_FAT_MINIMO AS NUMBER(20, 0)) AS codigo_plano_faturamento_minimo,
        CAST(CD_CARTEIRA_CONTRATO AS NUMBER(10, 0)) AS codigo_carteira_contrato,
        CAST(CD_CONTRATO_CATEGORIA AS NUMBER(10, 0)) AS codigo_contrato_categoria,
        CAST(CD_CONTRATO_TEM AS NUMBER(10, 0)) AS codigo_contrato_pai,
        CAST(CD_CONTRATO_RESP_COBRANCA AS NUMBER(10, 0)) AS codigo_contrato_resp_cobranca,
        CAST(CD_CONTRATO_CAMARA AS NUMBER(10, 0)) AS codigo_contrato_camara,
        CAST(DT_CADASTRO AS DATE) AS data_cadastro,
        CAST(DT_VENCIMENTO_CONTRATO AS DATE) AS data_vencimento_contrato,
        CAST(DT_ULTIMO_REAJUSTE AS DATE) AS data_ultimo_reajuste,
        CAST(DT_PROX_REAJUSTE AS DATE) AS data_proximo_reajuste,
        {{ decode_sn('SN_ATIVO') }} AS status_ativo,
        TRIM(TO_CHAR(TP_CONTRATO)) AS tipo_contrato,
        TRIM(TO_CHAR(TP_CONTRATO_REAL)) AS tipo_contrato_real,
        TRIM(TO_CHAR(TP_COBRANCA)) AS tipo_cobranca,
        TRIM(TO_CHAR(TP_MENSALIDADE)) AS tipo_mensalidade,
        TRIM(TO_CHAR(TP_SITUACAO_ATUAL)) AS tipo_situacao_atual,
        TRIM(TO_CHAR(TP_USUARIO)) AS tipo_usuario_contrato,
        {{ decode_sn('SN_AUTO_RENOVACAO') }} AS indicador_auto_renovacao,
        {{ decode_sn('SN_REMIDO') }} AS indicador_remido,
        {{ decode_sn('SN_VITALICIO') }} AS indicador_vitalicio,
        {{ decode_sn('SN_AUTO_GESTAO') }} AS indicador_auto_gestao,
        {{ decode_sn('SN_COBRANCA') }} AS indicador_cobranca_ativa,
        {{ decode_sn('SN_SIB') }} AS indicador_envio_sib,
        {{ decode_sn('SN_SIP') }} AS indicador_envio_sip,
        {{ decode_sn('SN_PATROCINIO') }} AS indicador_patrocinio,
        NULLIF(UPPER(TRIM(TO_CHAR(TP_SEPARACAO_TITULO))), 'NULL') AS tipo_separacao_titulo,
        CAST(VL_PERCENTUAL_MULTA AS NUMBER(10, 4)) AS valor_percentual_multa,
        CAST(VL_JUROS_MORA AS NUMBER(10, 4)) AS valor_juros_mora,
        CAST(NR_QTDE_VIDAS_INICIAL AS NUMBER(10, 0)) AS quantidade_vidas_inicial,
        CAST(QT_VIDAS_ESPERADAS AS NUMBER(10, 0)) AS quantidade_vidas_esperadas,
        CAST(CD_CIDADE AS NUMBER(10, 0)) AS codigo_cidade_origem,
        {{ limpar_texto('NM_CIDADE', upper_case=true, remover_acentos=true) }} AS nome_cidade_origem,
        {{ normalizar_chave_texto('NM_CIDADE') }} AS nome_cidade_chave,
        {{ limpar_texto('NM_UF', upper_case=true) }} AS sigla_uf,
        {{ anular_sentinela(limpar_texto('NM_CONTRATANTE', upper_case=true)) }} AS nome_contratante,
        {{ anular_sentinela(limpar_texto('NM_RESPONSAVEL_FINANCEIRO', upper_case=true)) }} AS nome_responsavel_financeiro,
        {{ anular_sentinela(limpar_texto('DS_ENDERECO_COBRANCA', upper_case=true)) }} AS descricao_endereco_cobranca,
        {{ anular_sentinela(limpar_texto('DS_BAIRRO', upper_case=true)) }} AS nome_bairro,
        {{ anular_sentinela(limpar_texto('DS_COMPLEMENTO', upper_case=true)) }} AS descricao_complemento_endereco,
        CASE
            WHEN UPPER(TRIM(TO_CHAR(NR_ENDERECO))) IN ('0', 'S/N', 'SN', 'S N') THEN 'S/N'
            ELSE {{ anular_sentinela(limpar_texto('NR_ENDERECO', upper_case=true)) }}
        END AS numero_endereco,
        {{ limpar_digitos('NR_CEP') }} AS numero_cep_digitos,
        {{ limpar_digitos('NR_CPF_CGC') }} AS numero_cpf_cnpj_digitos,
        {{ limpar_digitos('NR_TELEFONE') }} AS numero_telefone,
        {{ limpar_digitos('NR_CELULAR') }} AS numero_celular,
        LOWER(TRIM(TO_CHAR(DS_EMAIL))) AS descricao_email,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_NFE))) AS descricao_email_nfe,
        LOWER(TRIM(TO_CHAR(DS_EMAIL_BOLETO_DIGITAL))) AS descricao_email_boleto_digital,
        CASE
            WHEN REGEXP_LIKE(
                COALESCE(NM_RESPONSAVEL_FINANCEIRO, '') || ' ' || COALESCE(DS_ENDERECO_COBRANCA, '') || ' ' || COALESCE(DS_BAIRRO, ''),
                UNISTR('\00C3[\0080-\00BF]|\00C2[\0080-\00BF]|\FFFD')
            ) THEN 1
            ELSE 0
        END AS flag_mojibake,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_contrato') }}
    -- Excluídas: NR_CPF_CGC_BACKUP (diverge/perde zero à esquerda) e colunas 100% nulas
)

SELECT
    codigo_contrato,
    codigo_vendedor,
    codigo_metodo_venda,
    data_venda,
    numero_dia_vencimento,
    CASE WHEN numero_dia_vencimento NOT BETWEEN 1 AND 31 THEN 1 ELSE 0 END AS flag_dia_vencimento_atipico,
    codigo_beneficiario_titular_resp,
    codigo_beneficiario_dep_resp,
    codigo_empresa_cliente,
    codigo_empresa_operadora,
    codigo_plano,
    codigo_plano_faturamento_minimo,
    codigo_carteira_contrato,
    codigo_contrato_categoria,
    codigo_contrato_pai,
    codigo_contrato_resp_cobranca,
    codigo_contrato_camara,
    data_cadastro,
    data_vencimento_contrato,
    data_ultimo_reajuste,
    data_proximo_reajuste,
    status_ativo,
    tipo_contrato,
    tipo_contrato_real,
    tipo_cobranca,
    tipo_mensalidade,
    tipo_situacao_atual,
    tipo_usuario_contrato,
    indicador_auto_renovacao,
    indicador_remido,
    indicador_vitalicio,
    indicador_auto_gestao,
    indicador_cobranca_ativa,
    indicador_envio_sib,
    indicador_envio_sip,
    indicador_patrocinio,
    tipo_separacao_titulo,
    valor_percentual_multa,
    valor_juros_mora,
    CASE WHEN valor_percentual_multa > 0 AND valor_percentual_multa < 1 THEN 1 ELSE 0 END AS flag_escala_multa_anomala,
    quantidade_vidas_inicial,
    quantidade_vidas_esperadas,
    codigo_cidade_origem,
    nome_cidade_origem,
    nome_cidade_chave,
    sigla_uf,
    nome_contratante,
    nome_responsavel_financeiro,
    descricao_endereco_cobranca,
    nome_bairro,
    descricao_complemento_endereco,
    numero_endereco,
    CASE
        WHEN numero_cep_digitos IS NOT NULL THEN LPAD(SUBSTR(numero_cep_digitos, 1, 8), 8, '0')
        ELSE NULL
    END AS numero_cep,
    CASE
        WHEN numero_cep_digitos IS NOT NULL AND LPAD(SUBSTR(numero_cep_digitos, 1, 8), 8, '0') LIKE '%000' THEN 1
        ELSE 0
    END AS flag_cep_generico,
    CASE
        WHEN LENGTH(numero_cpf_cnpj_digitos) = 11 THEN 'CPF'
        WHEN LENGTH(numero_cpf_cnpj_digitos) = 14 THEN 'CNPJ'
        WHEN numero_cpf_cnpj_digitos IS NOT NULL THEN 'INVALIDO'
        ELSE NULL
    END AS tipo_documento_pessoa,
    numero_cpf_cnpj_digitos AS numero_cpf_cnpj,
    CASE
        WHEN numero_cpf_cnpj_digitos IS NULL THEN NULL
        WHEN LENGTH(numero_cpf_cnpj_digitos) = 11 THEN {{ validar_cpf_dv('numero_cpf_cnpj_digitos') }}
        WHEN LENGTH(numero_cpf_cnpj_digitos) = 14 THEN {{ validar_cnpj_dv('numero_cpf_cnpj_digitos') }}
        ELSE 0
    END AS flag_cpf_cnpj_valido,
    numero_telefone,
    CASE WHEN numero_telefone IS NULL THEN NULL WHEN LENGTH(numero_telefone) IN (10, 11) THEN 1 ELSE 0 END AS flag_telefone_valido,
    numero_celular,
    CASE WHEN numero_celular IS NULL THEN NULL WHEN LENGTH(numero_celular) IN (10, 11) THEN 1 ELSE 0 END AS flag_celular_valido,
    descricao_email,
    CASE WHEN INSTR(descricao_email, ';') > 0 OR INSTR(descricao_email, ',') > 0 THEN 1 ELSE 0 END AS flag_email_multiplo,
    CASE
        WHEN descricao_email IS NULL THEN NULL
        WHEN REGEXP_LIKE(descricao_email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN 1
        ELSE 0
    END AS flag_email_valido,
    descricao_email_nfe,
    descricao_email_boleto_digital,
    flag_mojibake,
    CASE WHEN data_venda < DATE '1990-01-01' OR data_venda > SYSDATE THEN 1 ELSE 0 END AS flag_data_venda_anomala,
    CASE WHEN data_vencimento_contrato < data_venda THEN 1 ELSE 0 END AS flag_data_vencimento_invalida,
    CASE
        WHEN data_ultimo_reajuste < data_venda OR data_proximo_reajuste < data_ultimo_reajuste THEN 1
        ELSE 0
    END AS flag_data_reajuste_invalida,
    CASE WHEN codigo_contrato IN (-1, -2) OR codigo_contrato < 0 THEN 1 ELSE 0 END AS flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM fonte
