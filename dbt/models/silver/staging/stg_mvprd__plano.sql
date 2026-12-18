{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_PLANO AS NUMBER(20, 0)) AS codigo_plano,
        CAST(CD_TIP_ACOMODACAO AS NUMBER(2, 0)) AS codigo_tipo_acomodacao,
        CAST(CD_TIP_PLANO AS NUMBER(2, 0)) AS codigo_tipo_plano,
        CAST(CD_CATEGORIA AS NUMBER(4, 0)) AS codigo_categoria,
        {{ limpar_texto('DS_PLANO', upper_case=true) }} AS nome_plano,
        {{ normalizar_chave_texto('DS_PLANO') }} AS nome_plano_chave,
        {{ limpar_texto('DS_PLANO_CARTEIRA', upper_case=true) }} AS nome_plano_carteira,
        {{ decode_sn('SN_ATIVO') }} AS status_ativo,
        {{ decode_sn('SN_FATOR_MODERADOR') }} AS indicador_fator_moderador,
        UPPER(TRIM(TO_CHAR(SN_REGISTRADO_ANS))) AS sn_registrado_ans_raw,
        {{ decode_sn('SN_REGISTRADO_ANS') }} AS possui_registro_ans,
        TRIM(TO_CHAR(CD_REGISTRO_MS)) AS numero_registro_ans_raw,
        {{ limpar_digitos('CD_REGISTRO_MS') }} AS numero_registro_ans_digitos,
        {{ decode_tp_natureza_juridica('TP_NATUREZA_JURIDICA') }} AS tipo_natureza_juridica,
        CASE
            WHEN TP_COBERTURA_OFERECIDA IS NULL THEN NULL
            WHEN TRIM(TO_CHAR(TP_COBERTURA_OFERECIDA)) = '90' THEN 'Não mapeado (90)'
            ELSE TRIM(TO_CHAR(TP_COBERTURA_OFERECIDA))
        END AS tipo_cobertura_oferecida,
        {{ decode_tp_abrangencia('TP_ABRANGENCIA_GEOGRAFICA') }} AS tipo_abrangencia_geografica,
        {{ decode_sn('SN_SIB') }} AS indicador_envio_sib,
        {{ decode_sn('SN_SIP') }} AS indicador_envio_sip,
        {{ decode_sn('SN_DIOPS') }} AS indicador_envio_diops,
        {{ decode_sn('SN_ODONTOLOGICO', valor_a='A (Pendente Negócio)') }} AS indicador_odontologico,
        {{ decode_sn('SN_ADAPTADO') }} AS indicador_plano_adaptado,
        {{ decode_sn('SN_IMPEDIR_ADESAO') }} AS indicador_impedir_adesao,
        {{ decode_sn('SN_MONITORAMENTO_TISS') }} AS indicador_monitoramento_tiss,
        {{ decode_sn('SN_ENVIA_DMED_IR') }} AS indicador_envio_dmed,
        {{ decode_sn('SN_GUIA_MEDICO') }} AS indicador_guia_medico,
        {{ decode_sn('SN_PLANO_APS') }} AS indicador_plano_aps,
        {{ decode_sn('SN_LOW_COST') }} AS indicador_low_cost,
        CAST(CD_MULTI_EMPRESA AS NUMBER(4, 0)) AS codigo_empresa_operadora,
        TRIM(TO_CHAR(CD_PLANO_OPERADORA)) AS codigo_plano_operadora,
        CAST(CD_MODELO_CARTEIRA AS NUMBER(10, 0)) AS codigo_modelo_carteira,
        CAST(CD_REGRA_COBRANCA AS NUMBER(10, 0)) AS codigo_regra_cobranca,
        CAST(CD_REDE_REFERENCIADA AS NUMBER(10, 0)) AS codigo_rede_referenciada,
        {{ limpar_texto('CD_USUARIO_INCLUSAO', upper_case=true) }} AS codigo_usuario_inclusao,
        CAST(DT_INCLUSAO AS DATE) AS data_inclusao,
        CAST(DT_INICIO_VIGENCIA AS DATE) AS data_inicio_vigencia_raw,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_plano') }}
)

SELECT
    codigo_plano,
    codigo_tipo_acomodacao,
    codigo_tipo_plano,
    codigo_categoria,
    nome_plano,
    nome_plano_chave,
    nome_plano_carteira,
    status_ativo,
    indicador_fator_moderador,
    possui_registro_ans,
    numero_registro_ans_raw AS numero_registro_ans,
    CASE
        WHEN (sn_registrado_ans_raw = 'S' AND (numero_registro_ans_digitos IS NULL OR LENGTH(numero_registro_ans_digitos) <> 9))
          OR (sn_registrado_ans_raw = 'N' AND numero_registro_ans_digitos IS NOT NULL)
        THEN 1
        ELSE 0
    END AS flag_registro_ans_invalido,
    tipo_natureza_juridica,
    tipo_cobertura_oferecida,
    tipo_abrangencia_geografica,
    indicador_envio_sib,
    indicador_envio_sip,
    indicador_envio_diops,
    indicador_odontologico,
    indicador_plano_adaptado,
    indicador_impedir_adesao,
    indicador_monitoramento_tiss,
    indicador_envio_dmed,
    indicador_guia_medico,
    indicador_plano_aps,
    indicador_low_cost,
    codigo_empresa_operadora,
    codigo_plano_operadora,
    codigo_modelo_carteira,
    codigo_regra_cobranca,
    codigo_rede_referenciada,
    codigo_usuario_inclusao,
    data_inclusao,
    CASE
        WHEN data_inicio_vigencia_raw = DATE '1900-01-01' THEN NULL
        ELSE data_inicio_vigencia_raw
    END AS data_inicio_vigencia,
    CASE WHEN codigo_plano IN (-1, -2) OR codigo_plano < 0 THEN 1 ELSE 0 END AS flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM fonte
