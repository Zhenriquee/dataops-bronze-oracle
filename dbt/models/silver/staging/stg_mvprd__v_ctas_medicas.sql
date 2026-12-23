{{ config(materialized='view') }}

SELECT
    TRIM(TO_CHAR(DT_COMPETENCIA)) AS codigo_periodo,
    TO_DATE(TRIM(TO_CHAR(DT_COMPETENCIA)) || '01', 'YYYYMMDD') AS data_competencia,
    CAST(CD_MATRICULA AS NUMBER(20, 0)) AS codigo_beneficiario,
    {{ anular_sentinela(limpar_texto('NR_CARTEIRA_BENEFICIARIO', upper_case=true)) }} AS numero_carteira_beneficiario,
    CAST(CD_PRESTADOR_PRINCIPAL AS NUMBER(14, 0)) AS codigo_prestador_principal,
    CAST(CD_PRESTADOR_SOLICITANTE AS NUMBER(14, 0)) AS codigo_prestador_solicitante,
    CAST(CD_PRESTADOR AS NUMBER(14, 0)) AS codigo_prestador,
    CAST(CD_PRESTADOR_PAGAMENTO AS NUMBER(14, 0)) AS codigo_prestador_pagamento,
    CAST(CD_CONTA_MEDICA AS NUMBER(12, 0)) AS codigo_conta_medica,
    UPPER(TRIM(TO_CHAR(TP_CONTA_HOSPITALAR))) AS tipo_conta_hospitalar,
    CAST(CD_LOTE AS NUMBER(10, 0)) AS codigo_lote,
    UPPER(TRIM(TO_CHAR(TP_PAGAMENTO))) AS tipo_pagamento,
    TRIM(TO_CHAR(CD_PROCEDIMENTO)) AS codigo_procedimento,
    TRIM(TO_CHAR(CD_VIA_ACESSO)) AS codigo_via_acesso,
    TRIM(TO_CHAR(CD_ATIVIDADE_MEDICA)) AS codigo_atividade_medica,
    CASE
        WHEN UPPER(TRIM(TO_CHAR(TP_CARATER_ATENDIMENTO))) = 'U' THEN 'Urgência/Emergência'
        WHEN UPPER(TRIM(TO_CHAR(TP_CARATER_ATENDIMENTO))) = 'E' THEN 'Eletiva'
        ELSE 'Não Possui'
    END AS carater_atendimento,
    CAST(DT_REALIZADO AS DATE) AS data_realizacao,
    CAST(NR_GUIA AS NUMBER(20, 0)) AS numero_guia,
    TRIM(TO_CHAR(CD_UNIMED_ORIGEM)) AS codigo_unimed_origem,
    TRIM(TO_CHAR(CD_UNIMED_EXECUTORA)) AS codigo_unimed_executora,
    CAST(CD_PLANO_EXECUCAO AS NUMBER(20, 0)) AS codigo_plano_execucao,
    CAST(NVL(QT_PAGO, 0) AS NUMBER(16, 4)) AS quantidade_paga,
    CAST(NVL(VL_TOTAL_PAGO_ORIGINAL, 0) AS NUMBER(16, 4)) AS valor_total_pago_original,
    CAST(NVL(VL_TOTAL_ADIC_PAGO_ORIGINAL, 0) AS NUMBER(16, 4)) AS valor_total_adicional_pago_original,
    UPPER(TRIM(TO_CHAR(CD_CID))) AS codigo_cid,
    CAST(CD_MOTIVO_ITCONTA AS NUMBER(10, 0)) AS codigo_motivo_glosa_item,
    CAST(CD_MOTIVO_EQUIPE AS NUMBER(10, 0)) AS codigo_motivo_glosa_equipe,
    UPPER(TRIM(TO_CHAR(TP_FATURA))) AS tipo_fatura,
    UPPER(TRIM(TO_CHAR(SN_REFATURAR))) AS codigo_refaturar,
    {{ decode_sn('SN_REFATURAR') }} AS indicador_refaturar,
    UPPER(TRIM(TO_CHAR(TP_PAGCOB))) AS tipo_pagamento_cobranca,
    TRIM(TO_CHAR(TP_ORIGEM)) AS tipo_origem,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'nti_v_ctas_medicas') }}
