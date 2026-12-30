{{ config(materialized='view') }}

WITH itens_usuario_presentes AS (
    SELECT DISTINCT codigo_mensalidade_beneficiario
    FROM {{ ref('dbaps_itmens_usuario') }}
),

receita_na_fato AS (
    SELECT DISTINCT codigo_mensalidade_beneficiario
    FROM {{ ref('fato_receita') }}
),

divisores_zero AS (
    SELECT DISTINCT codigo_mensalidade_beneficiario
    FROM {{ ref('int_receita_base') }}
    WHERE flag_divisor_zero_rateio = 1
),

ausentes AS (
    SELECT
        mu.codigo_mensalidade_beneficiario,
        mu.codigo_mensalidade_contrato,
        mu.codigo_contrato,
        mu.codigo_beneficiario,
        mu.codigo_plano,
        mc.data_competencia_emissao,
        mc.data_emissao,
        mc.data_cancelamento,
        mc.flag_cancelada,
        mc.flag_sem_cobranca_nem_pagamento,
        mc.tipo_receita,
        mc.valor_mensalidade,
        con.tipo_contrato,
        CASE WHEN mc.codigo_mensalidade_contrato IS NULL THEN 0 ELSE 1 END AS flag_tem_mens_contrato,
        CASE WHEN con.codigo_contrato IS NULL THEN 0 ELSE 1 END AS flag_tem_contrato,
        CASE WHEN iup.codigo_mensalidade_beneficiario IS NOT NULL THEN 1 ELSE 0 END AS flag_tem_item_usuario,
        CASE WHEN dz.codigo_mensalidade_beneficiario IS NOT NULL THEN 1 ELSE 0 END AS flag_divisor_zero,
        mu.sistema_origem
    FROM {{ ref('dbaps_mens_usuario') }} mu
    LEFT JOIN {{ ref('dbaps_mens_contrato') }} mc
        ON mc.codigo_mensalidade_contrato = mu.codigo_mensalidade_contrato
    LEFT JOIN {{ ref('dbaps_contrato') }} con
        ON con.codigo_contrato = mu.codigo_contrato
    LEFT JOIN itens_usuario_presentes iup
        ON iup.codigo_mensalidade_beneficiario = mu.codigo_mensalidade_beneficiario
    LEFT JOIN divisores_zero dz
        ON dz.codigo_mensalidade_beneficiario = mu.codigo_mensalidade_beneficiario
    WHERE NOT EXISTS (
        SELECT 1
        FROM receita_na_fato f
        WHERE f.codigo_mensalidade_beneficiario = mu.codigo_mensalidade_beneficiario
    )
)

SELECT
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    a.codigo_mensalidade_beneficiario,
    a.codigo_mensalidade_contrato,
    a.codigo_contrato,
    a.codigo_beneficiario,
    a.codigo_plano,
    a.data_competencia_emissao,
    a.tipo_receita,
    a.tipo_contrato,
    a.valor_mensalidade,
    CASE
        WHEN a.flag_tem_mens_contrato = 0 THEN 'MENSALIDADE_CONTRATO_NAO_ENCONTRADA'
        WHEN a.data_competencia_emissao < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN 'EMISSAO_ANTERIOR_CORTE'
        WHEN a.flag_cancelada = 1 THEN 'MENSALIDADE_CANCELADA'
        WHEN a.flag_sem_cobranca_nem_pagamento = 1 THEN 'SEM_PROCESSAMENTO_E_SEM_PAGAMENTO'
        WHEN NVL(a.tipo_receita, 'NI') <> 'M' THEN 'TIPO_RECEITA_DIFERENTE_M'
        WHEN a.flag_tem_contrato = 0 THEN 'CONTRATO_NAO_ENCONTRADO'
        WHEN a.tipo_contrato IN ('P', 'F', 'U') THEN 'CONTRATO_EXCLUIDO_REGRA'
        WHEN a.flag_tem_item_usuario = 0 THEN 'SEM_ITEM_LANCAMENTO_USUARIO'
        WHEN a.flag_divisor_zero = 1 THEN 'DIVISOR_ZERO_RATEIO'
        ELSE 'NAO_CLASSIFICADO'
    END AS codigo_motivo_quarentena,
    CASE
        WHEN a.flag_tem_mens_contrato = 0 THEN
            'Mensalidade do contrato (CD_MENS_CONTRATO) não encontrada em dbaps_mens_contrato.'
        WHEN a.data_competencia_emissao < TO_DATE('{{ var("ano_inicio_fatos", "2025") }}-01-01', 'YYYY-MM-DD') THEN
            'Data de emissão (' || TO_CHAR(a.data_emissao, 'DD/MM/YYYY') || ') anterior ao corte de 01/01/{{ var("ano_inicio_fatos", "2025") }}.'
        WHEN a.flag_cancelada = 1 THEN
            'Mensalidade cancelada (DT_CANCELAMENTO = ' || TO_CHAR(a.data_cancelamento, 'DD/MM/YYYY') || ').'
        WHEN a.flag_sem_cobranca_nem_pagamento = 1 THEN
            'Mensalidade sem processo de cobrança (CD_PROCESS_CB IS NULL) e com valor pago zerado (VL_PAGO = 0).'
        WHEN NVL(a.tipo_receita, 'NI') <> 'M' THEN
            'Tipo de receita (' || NVL(a.tipo_receita, 'NULL') || ') diferente de ''M'' (Mensalidade).'
        WHEN a.flag_tem_contrato = 0 THEN
            'Contrato (' || TO_CHAR(a.codigo_contrato) || ') não encontrado em dbaps_contrato.'
        WHEN a.tipo_contrato IN ('P', 'F', 'U') THEN
            'Contrato com tipo (' || a.tipo_contrato || ') excluído pela regra (P, F ou U).'
        WHEN a.flag_tem_item_usuario = 0 THEN
            'Mensalidade do beneficiário sem itens correspondentes em dbaps_itmens_usuario.'
        WHEN a.flag_divisor_zero = 1 THEN
            'Rateio entre múltiplas vidas resultou em divisor zero (VL_MENSALIDADE - VL_LANCAMENTO_CONT = 0).'
        ELSE
            'Registro ausente da fato_receita por motivo não classificado (verificar janela incremental).'
    END AS justificativa_ausencia,
    'int_receita_base / fato_receita' AS origem_regra,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    a.sistema_origem
FROM ausentes a
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = a.codigo_beneficiario
   AND db.origem_beneficiario = 'PROPRIO'
