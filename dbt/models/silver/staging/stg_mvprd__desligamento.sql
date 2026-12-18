{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_MATRICULA AS NUMBER(12, 0)) AS codigo_beneficiario,
        CAST(CD_MOT_DESLIGAMENTO AS NUMBER(10, 0)) AS codigo_motivo_desligamento,
        CAST(DT_DESLIGAMENTO AS DATE) AS data_hora_desligamento,
        TRUNC(CAST(DT_DESLIGAMENTO AS DATE)) AS data_desligamento,
        {{ anular_sentinela(limpar_texto('DS_MOTIVO', upper_case=true)) }} AS descricao_motivo_desligamento,
        CAST(DT_REATIVACAO AS DATE) AS data_reativacao,
        CAST(CD_MATRICULA_NOVO_TITULAR AS NUMBER(12, 0)) AS codigo_beneficiario_novo_titular,
        {{ decode_sn('SN_EXPORTA_VALORES') }} AS indicador_exporta_valores,
        UPPER(TRIM(TO_CHAR(CD_USUARIO_DESLIGAMENTO))) AS codigo_usuario_desligamento,
        UPPER(TRIM(TO_CHAR(CD_USUARIO_REATIVACAO))) AS codigo_usuario_reativacao,
        CAST(DT_EXECUCAO_DESLIGAMENTO AS DATE) AS data_execucao_desligamento,
        CAST(DT_EXECUCAO_REATIVACAO AS DATE) AS data_execucao_reativacao,
        CAST(CD_CONTRATO AS NUMBER(10, 0)) AS codigo_contrato,
        CAST(DT_DESLIGA_CONTRATO AS DATE) AS data_desligamento_contrato,
        {{ decode_sn('SN_CANCELA_MENSALIDADES') }} AS indicador_cancela_mensalidades,
        {{ decode_sn("NVL(UPPER(TRIM(TO_CHAR(SN_DESLIGA_DEPENDENTE))), 'N')") }} AS indicador_desliga_dependente,
        CAST(DT_OBITO AS DATE) AS data_obito,
        CAST(CD_AGENDAMENTO AS NUMBER(10, 0)) AS codigo_agendamento,
        CAST(CD_MOT_DESLIGAMENTO_DEPENDENTE AS NUMBER(10, 0)) AS codigo_motivo_desligamento_dependente,
        {{ decode_sn('SN_MANTER_TIT_RESP_FINANC') }} AS indicador_manter_titular_resp_financeiro,
        {{ decode_sn('SN_REGERAR_CARENCIA') }} AS indicador_regerar_carencia,
        {{ decode_sn('SN_DESLIGA_RECIPROCIDADE') }} AS indicador_desliga_reciprocidade,
        CAST(DT_REATIVACAO_A1300 AS DATE) AS data_reativacao_a1300,
        {{ limpar_digitos('NR_PROTOCOLO_ANS') }} AS numero_protocolo_ans,
        {{ limpar_digitos('NR_PROTOCOLO_ANS_RE') }} AS numero_protocolo_ans_reativacao,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_desligamento') }}
    -- Excluídas: 4 colunas 100% nulas e 12 colunas PII espúrias preenchidas em 1 única linha
)

SELECT
    codigo_beneficiario,
    codigo_motivo_desligamento,
    data_hora_desligamento,
    data_desligamento,
    descricao_motivo_desligamento,
    data_reativacao,
    CASE
        WHEN data_reativacao IS NOT NULL AND data_reativacao < data_hora_desligamento THEN 1
        ELSE 0
    END AS flag_reativacao_invalida,
    codigo_beneficiario_novo_titular,
    indicador_exporta_valores,
    codigo_usuario_desligamento,
    codigo_usuario_reativacao,
    data_execucao_desligamento,
    data_execucao_reativacao,
    codigo_contrato,
    data_desligamento_contrato,
    CASE
        WHEN (codigo_contrato IS NOT NULL AND data_desligamento_contrato IS NULL)
          OR (codigo_contrato IS NULL AND data_desligamento_contrato IS NOT NULL)
        THEN 1
        ELSE 0
    END AS flag_par_desliga_contrato_incompleto,
    indicador_cancela_mensalidades,
    indicador_desliga_dependente,
    data_obito,
    CASE
        WHEN data_obito IS NOT NULL AND data_obito > data_desligamento THEN 1
        ELSE 0
    END AS flag_obito_posterior_desligamento,
    codigo_agendamento,
    codigo_motivo_desligamento_dependente,
    indicador_manter_titular_resp_financeiro,
    indicador_regerar_carencia,
    indicador_desliga_reciprocidade,
    data_reativacao_a1300,
    numero_protocolo_ans,
    CASE
        WHEN numero_protocolo_ans IS NULL THEN NULL
        WHEN REGEXP_LIKE(numero_protocolo_ans, '^[0-9]{20}$') THEN 1
        ELSE 0
    END AS flag_protocolo_ans_valido,
    numero_protocolo_ans_reativacao,
    CASE
        WHEN numero_protocolo_ans_reativacao IS NULL THEN NULL
        WHEN REGEXP_LIKE(numero_protocolo_ans_reativacao, '^[0-9]{20}$') THEN 1
        ELSE 0
    END AS flag_protocolo_ans_reativacao_valido,
    carregado_em,
    sistema_origem
FROM fonte
