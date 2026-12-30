{{ config(materialized='view') }}

WITH atendimentos_na_fato AS (
    SELECT DISTINCT
        data_competencia,
        origem_despesa,
        codigo_atendimento
    FROM {{ ref('fato_despesa') }}
),

vcm_contas AS (
    SELECT
        vcm.data_competencia,
        vcm.codigo_periodo,
        'PRODUCAO MEDICA' AS origem_despesa,
        vcm.codigo_conta_medica AS codigo_atendimento,
        MAX(vcm.codigo_beneficiario) AS codigo_beneficiario,
        MAX(vcm.codigo_lote) AS codigo_lote,
        MAX(vcm.numero_guia) AS numero_guia,
        MAX(vcm.tipo_fatura) AS tipo_fatura,
        MAX(vcm.codigo_refaturar) AS codigo_refaturar,
        MAX(vcm.tipo_pagamento_cobranca) AS tipo_pagamento_cobranca,
        MAX(vcm.tipo_origem) AS tipo_origem,
        MAX(CASE WHEN vcm.codigo_motivo_glosa_item IS NOT NULL THEN 1 ELSE 0 END) AS flag_item_glosado,
        MAX(CASE WHEN vcm.codigo_motivo_glosa_equipe IS NOT NULL THEN 1 ELSE 0 END) AS flag_equipe_glosada,
        MAX(CASE WHEN p_exec.codigo_prestador IS NOT NULL OR p_pag.codigo_prestador IS NOT NULL THEN 1 ELSE 0 END) AS flag_tem_prestador,
        SUM(vcm.valor_total_pago_original) AS valor_total_origem,
        MAX(vcm.sistema_origem) AS sistema_origem
    FROM {{ ref('nti_v_ctas_medicas') }} vcm
    LEFT JOIN {{ ref('dbaps_prestador') }} p_exec
        ON p_exec.codigo_prestador = vcm.codigo_prestador
    LEFT JOIN {{ ref('dbaps_prestador') }} p_pag
        ON p_pag.codigo_prestador = vcm.codigo_prestador_pagamento
    GROUP BY
        vcm.data_competencia,
        vcm.codigo_periodo,
        vcm.codigo_conta_medica
),

vcm_ausentes AS (
    SELECT
        c.data_competencia,
        c.codigo_periodo,
        c.origem_despesa,
        c.codigo_atendimento,
        c.codigo_beneficiario,
        c.codigo_lote,
        c.numero_guia,
        c.valor_total_origem,
        CASE
            WHEN c.data_competencia < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN 'COMPETENCIA_ANTERIOR_CORTE'
            WHEN c.flag_item_glosado = 1 THEN 'ITEM_GLOSADO'
            WHEN c.flag_equipe_glosada = 1 THEN 'EQUIPE_GLOSADA'
            WHEN NVL(c.codigo_refaturar, 'N') <> 'N' THEN 'CONTA_REFATURAMENTO'
            WHEN NVL(c.tipo_pagamento_cobranca, 'NI') NOT IN ('CP', 'PN') THEN 'TIPO_PAGCOB_FORA_REGRA'
            WHEN NVL(c.tipo_origem, 'NI') <> '2' THEN 'TIPO_ORIGEM_DIFERENTE_2'
            WHEN c.flag_tem_prestador = 0 THEN 'PRESTADOR_NAO_ENCONTRADO'
            ELSE 'TIPO_FATURA_OU_CENARIO_FORA_REGRA'
        END AS codigo_motivo_quarentena,
        CASE
            WHEN c.data_competencia < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN
                'Competência (' || c.codigo_periodo || ') anterior ao corte de {{ var("ano_inicio_fatos", "2025") }}-01-01.'
            WHEN c.flag_item_glosado = 1 THEN
                'Conta com item glosado (CD_MOTIVO_ITCONTA IS NOT NULL).'
            WHEN c.flag_equipe_glosada = 1 THEN
                'Conta com equipe médica glosada (CD_MOTIVO_EQUIPE IS NOT NULL).'
            WHEN NVL(c.codigo_refaturar, 'N') <> 'N' THEN
                'Conta marcada como refaturamento (SN_REFATURAR = ' || NVL(c.codigo_refaturar, 'NULL') || ').'
            WHEN NVL(c.tipo_pagamento_cobranca, 'NI') NOT IN ('CP', 'PN') THEN
                'Tipo de pagamento/cobrança (' || NVL(c.tipo_pagamento_cobranca, 'NULL') || ') fora de CP/PN.'
            WHEN NVL(c.tipo_origem, 'NI') <> '2' THEN
                'Tipo de origem (' || NVL(c.tipo_origem, 'NULL') || ') diferente de 2.'
            WHEN c.flag_tem_prestador = 0 THEN
                'Prestador executante/pagamento não encontrado em dbaps_prestador.'
            ELSE
                'Tipo de fatura (' || NVL(c.tipo_fatura, 'NULL') || ') ou combinação Unimed fora dos 4 cenários homologados.'
        END AS justificativa_ausencia,
        c.sistema_origem
    FROM vcm_contas c
    WHERE NOT EXISTS (
        SELECT 1
        FROM atendimentos_na_fato f
        WHERE f.data_competencia = c.data_competencia
          AND f.origem_despesa = c.origem_despesa
          AND f.codigo_atendimento = c.codigo_atendimento
    )
),

reembolso_ausentes AS (
    SELECT
        r.data_competencia_inclusao AS data_competencia,
        TO_CHAR(r.data_inclusao, 'YYYYMM') AS codigo_periodo,
        'REEMBOLSO' AS origem_despesa,
        r.codigo_reembolso AS codigo_atendimento,
        r.codigo_beneficiario,
        CAST(NULL AS NUMBER(10, 0)) AS codigo_lote,
        r.numero_guia,
        CAST(0 AS NUMBER(16, 4)) AS valor_total_origem,
        CASE
            WHEN r.data_competencia_inclusao < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN 'COMPETENCIA_ANTERIOR_CORTE'
            ELSE 'REEMBOLSO_SEM_ITENS'
        END AS codigo_motivo_quarentena,
        CASE
            WHEN r.data_competencia_inclusao < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN
                'Reembolso com data de inclusão anterior a 01/01/{{ var("ano_inicio_fatos", "2025") }}.'
            ELSE
                'Reembolso sem itens correspondentes em dbaps_itreembolso.'
        END AS justificativa_ausencia,
        r.sistema_origem
    FROM {{ ref('dbaps_reembolso') }} r
    WHERE NOT EXISTS (
        SELECT 1
        FROM atendimentos_na_fato f
        WHERE f.data_competencia = r.data_competencia_inclusao
          AND f.origem_despesa = 'REEMBOLSO'
          AND f.codigo_atendimento = r.codigo_reembolso
    )
),

unificada AS (
    SELECT * FROM vcm_ausentes
    UNION ALL
    SELECT * FROM reembolso_ausentes
)

SELECT
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    u.data_competencia,
    u.codigo_periodo,
    u.origem_despesa,
    u.codigo_atendimento,
    u.codigo_beneficiario,
    u.codigo_lote,
    u.numero_guia,
    u.valor_total_origem,
    u.codigo_motivo_quarentena,
    u.justificativa_ausencia,
    'int_despesa_base / fato_despesa' AS origem_regra,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    u.sistema_origem
FROM unificada u
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = u.codigo_beneficiario
   AND db.origem_beneficiario = 'PROPRIO'
