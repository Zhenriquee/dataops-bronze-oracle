{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS cd_matricula,
        CAST(CD_MOT_DESLIGAMENTO AS NUMBER(10, 0)) AS cd_mot_desligamento,
        CAST(DT_DESLIGAMENTO AS DATE) AS dt_desligamento_ts,
        TRUNC(CAST(DT_DESLIGAMENTO AS DATE)) AS dt_desligamento,
        {{ anular_sentinela(limpar_texto('DS_MOTIVO', upper_case=true)) }} AS ds_motivo,
        CAST(DT_REATIVACAO AS DATE) AS dt_reativacao,
        CAST(CD_MATRICULA_NOVO_TITULAR AS NUMBER(12, 0)) AS cd_matricula_novo_titular,
        UPPER(TRIM(TO_CHAR(SN_EXPORTA_VALORES))) AS sn_exporta_valores,
        {{ decode_sn('SN_EXPORTA_VALORES') }} AS ds_exporta_valores,
        UPPER(TRIM(TO_CHAR(CD_USUARIO_DESLIGAMENTO))) AS cd_usuario_desligamento,
        UPPER(TRIM(TO_CHAR(CD_USUARIO_REATIVACAO))) AS cd_usuario_reativacao,
        CAST(DT_EXECUCAO_DESLIGAMENTO AS DATE) AS dt_execucao_desligamento,
        CAST(DT_EXECUCAO_REATIVACAO AS DATE) AS dt_execucao_reativacao,
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS cd_contrato,
        CAST(DT_DESLIGA_CONTRATO AS DATE) AS dt_desliga_contrato,
        UPPER(TRIM(TO_CHAR(SN_CANCELA_MENSALIDADES))) AS sn_cancela_mensalidades,
        {{ decode_sn('SN_CANCELA_MENSALIDADES') }} AS ds_cancela_mensalidades,
        UPPER(TRIM(TO_CHAR(SN_DESLIGA_DEPENDENTE))) AS sn_desliga_dependente,
        NVL(UPPER(TRIM(TO_CHAR(SN_DESLIGA_DEPENDENTE))), 'N') AS sn_desliga_dependente_tratado,
        {{ decode_sn("NVL(UPPER(TRIM(TO_CHAR(SN_DESLIGA_DEPENDENTE))), 'N')") }} AS ds_desliga_dependente_tratado,
        CAST(DT_OBITO AS DATE) AS dt_obito,
        CAST(CD_AGENDAMENTO AS NUMBER(10, 0)) AS cd_agendamento,
        CAST(CD_MOT_DESLIGAMENTO_DEPENDENTE AS NUMBER(10, 0)) AS cd_mot_desligamento_dependente,
        UPPER(TRIM(TO_CHAR(SN_MANTER_TIT_RESP_FINANC))) AS sn_manter_tit_resp_financ,
        {{ decode_sn('SN_MANTER_TIT_RESP_FINANC') }} AS ds_manter_tit_resp_financ,
        UPPER(TRIM(TO_CHAR(SN_REGERAR_CARENCIA))) AS sn_regerar_carencia,
        UPPER(TRIM(TO_CHAR(SN_DESLIGA_RECIPROCIDADE))) AS sn_desliga_reciprocidade,
        CAST(DT_REATIVACAO_A1300 AS DATE) AS dt_reativacao_a1300,
        {{ limpar_digitos('NR_PROTOCOLO_ANS') }} AS nr_protocolo_ans,
        {{ limpar_digitos('NR_PROTOCOLO_ANS_RE') }} AS nr_protocolo_ans_re,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_desligamento') }}
    -- Excluídas: 4 colunas 100% nulas (CD_CID, NR_TELEFONE, DS_COMPLEMENTO, DS_EMAIL)
    -- e colunas PII espúrias de linha única (NM_RESPONSAVEL_FINANCEIRO, NR_CPF, DT_NASCIMENTO, NR_CELULAR, NR_CEP, TP_LOGRADOURO, DS_ENDERECO, CD_MUNICIPIO, DS_MUNICIPIO, CD_UF, NR_ENDERECO, DS_BAIRRO)
)

SELECT
    cd_matricula,
    cd_mot_desligamento,
    dt_desligamento_ts,
    dt_desligamento,
    ds_motivo,
    dt_reativacao,
    CASE
        WHEN dt_reativacao IS NOT NULL AND dt_reativacao < dt_desligamento_ts THEN 1
        ELSE 0
    END AS fl_reativacao_invalida,
    cd_matricula_novo_titular,
    sn_exporta_valores,
    ds_exporta_valores,
    cd_usuario_desligamento,
    cd_usuario_reativacao,
    dt_execucao_desligamento,
    dt_execucao_reativacao,
    cd_contrato,
    dt_desliga_contrato,
    CASE
        WHEN (cd_contrato IS NOT NULL AND dt_desliga_contrato IS NULL)
          OR (cd_contrato IS NULL AND dt_desliga_contrato IS NOT NULL)
        THEN 1
        ELSE 0
    END AS fl_par_desliga_contrato_incompleto,
    sn_cancela_mensalidades,
    ds_cancela_mensalidades,
    sn_desliga_dependente,
    sn_desliga_dependente_tratado,
    ds_desliga_dependente_tratado,
    dt_obito,
    CASE
        WHEN dt_obito IS NOT NULL AND dt_obito > dt_desligamento THEN 1
        ELSE 0
    END AS fl_obito_maior_desligamento,
    cd_agendamento,
    cd_mot_desligamento_dependente,
    sn_manter_tit_resp_financ,
    ds_manter_tit_resp_financ,
    sn_regerar_carencia,
    sn_desliga_reciprocidade,
    dt_reativacao_a1300,
    nr_protocolo_ans,
    CASE
        WHEN nr_protocolo_ans IS NULL THEN NULL
        WHEN REGEXP_LIKE(nr_protocolo_ans, '^[0-9]{20}$') THEN 1
        ELSE 0
    END AS fl_protocolo_ans_valido,
    nr_protocolo_ans_re,
    CASE
        WHEN nr_protocolo_ans_re IS NULL THEN NULL
        WHEN REGEXP_LIKE(nr_protocolo_ans_re, '^[0-9]{20}$') THEN 1
        ELSE 0
    END AS fl_protocolo_ans_re_valido,
    carregado_em,
    sistema_origem
FROM fonte
