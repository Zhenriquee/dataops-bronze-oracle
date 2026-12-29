{{ config(materialized='view') }}

WITH contas_com_diaria AS (
    SELECT DISTINCT
        ich.codigo_conta_hospitalar,
        ch.codigo_lote
    FROM {{ ref('dbaps_itconta_hospitalar') }} ich
    INNER JOIN {{ ref('dbaps_conta_hospitalar') }} ch
        ON ch.codigo_conta_hospitalar = ich.codigo_conta_hospitalar
    INNER JOIN {{ ref('dbaps_procedimento') }} pr
        ON pr.codigo_procedimento = ich.codigo_procedimento
    WHERE pr.tipo_procedimento = 'DIÁRIA'
),

prestador_por_conselho AS (
    SELECT
        codigo_conselho_prestador,
        MIN(codigo_prestador) AS codigo_prestador
    FROM {{ ref('dbaps_prestador') }}
    WHERE codigo_conselho_prestador IS NOT NULL
    GROUP BY codigo_conselho_prestador
),

vcm_enriquecida AS (
    SELECT
        vcm.codigo_periodo,
        vcm.data_competencia,
        vcm.codigo_beneficiario,
        vcm.numero_carteira_beneficiario,
        vcm.codigo_prestador_principal,
        vcm.codigo_prestador_solicitante,
        vcm.codigo_conta_medica,
        vcm.tipo_conta_hospitalar,
        vcm.codigo_lote,
        vcm.tipo_pagamento,
        vcm.codigo_procedimento,
        vcm.codigo_via_acesso,
        vcm.codigo_atividade_medica,
        vcm.carater_atendimento,
        vcm.data_realizacao,
        vcm.numero_guia,
        vcm.codigo_unimed_origem,
        vcm.codigo_unimed_executora,
        vcm.codigo_plano_execucao,
        vcm.quantidade_paga,
        vcm.valor_total_pago_original,
        vcm.valor_total_adicional_pago_original,
        vcm.codigo_cid,
        vcm.tipo_fatura,
        vcm.carregado_em,
        vcm.sistema_origem,
        CASE
            WHEN vcm.codigo_unimed_origem = '174'
             AND vcm.tipo_fatura IN ('P', 'G')
             AND (
                 vcm.codigo_unimed_executora = '174'
                 OR (NVL(p_exec.codigo_grupo_prestador, p_pag.codigo_grupo_prestador) = 75
                     AND NVL(p_exec.codigo_tipo_prestador, p_pag.codigo_tipo_prestador) = 32)
             ) THEN 'LOCAL_174_174'
            WHEN vcm.codigo_unimed_origem = '174'
             AND vcm.codigo_unimed_executora <> '174'
             AND vcm.tipo_fatura = 'C' THEN 'INTERCAMBIO_174_FORA'
            WHEN vcm.codigo_unimed_origem <> '174'
             AND (
                 vcm.codigo_unimed_executora = '174'
                 OR (NVL(p_exec.codigo_grupo_prestador, p_pag.codigo_grupo_prestador) = 75
                     AND NVL(p_exec.codigo_tipo_prestador, p_pag.codigo_tipo_prestador) = 32)
             ) THEN 'INTERCAMBIO_FORA_174'
            WHEN vcm.codigo_unimed_origem <> '174'
             AND vcm.codigo_unimed_executora <> '174'
             AND vcm.tipo_fatura = 'C' THEN 'TERCEIROS_FORA_FORA'
            ELSE NULL
        END AS tipo_cenario_intercambio,
        CASE
            WHEN vcm.codigo_unimed_origem <> '174' AND vcm.codigo_unimed_executora <> '174' THEN p_pag.codigo_prestador
            WHEN p_exec.codigo_tipo_prestador IN (37, 9) THEN p_exec.codigo_prestador
            ELSE p_pag.codigo_prestador
        END AS codigo_prestador_executante,
        CASE
            WHEN vcm.codigo_unimed_origem <> '174' AND vcm.codigo_unimed_executora <> '174' THEN p_pag.nome_tipo_prestador
            WHEN p_exec.codigo_tipo_prestador IN (37, 9) THEN p_exec.nome_tipo_prestador
            ELSE p_pag.nome_tipo_prestador
        END AS nome_tipo_prestador_executante,
        p_solic.codigo_tipo_pessoa_prestador AS tipo_pessoa_solicitante,
        g.codigo_prestador_solicitado,
        g.numero_registro_conselho_solicitante,
        g.nome_profissional_solicitante,
        g.numero_carteira_beneficiario AS numero_carteira_guia,
        pc.codigo_prestador AS codigo_prestador_conselho,
        rp.numero_carteira_beneficiario_log,
        CASE WHEN ccd.codigo_conta_hospitalar IS NOT NULL THEN 'Sim' ELSE 'Não' END AS indicador_possui_diaria,
        COALESCE(pr.tipo_procedimento, 'INDEFINIDO') AS tipo_procedimento,
        u.codigo_matricula_alternativa AS carteira_usuario_local,
        u.data_nascimento AS dt_nasc_usuario_local,
        u.codigo_plano AS plano_usuario_local,
        bt.codigo_beneficiario_transito,
        bt.numero_carteira_beneficiario AS carteira_transito,
        bt.data_nascimento AS dt_nasc_transito,
        bt.codigo_plano AS plano_transito
    FROM {{ ref('nti_v_ctas_medicas') }} vcm
    LEFT JOIN {{ ref('dbaps_prestador') }} p_exec
        ON p_exec.codigo_prestador = vcm.codigo_prestador
    LEFT JOIN {{ ref('dbaps_prestador') }} p_pag
        ON p_pag.codigo_prestador = vcm.codigo_prestador_pagamento
    LEFT JOIN {{ ref('dbaps_prestador') }} p_solic
        ON p_solic.codigo_prestador = vcm.codigo_prestador_solicitante
    LEFT JOIN {{ ref('dbaps_guia') }} g
        ON g.numero_guia = vcm.numero_guia
    LEFT JOIN prestador_por_conselho pc
        ON pc.codigo_conselho_prestador = g.numero_registro_conselho_solicitante
    LEFT JOIN {{ ref('dbaps_remessa_prestador') }} rp
        ON rp.codigo_remessa = vcm.codigo_conta_medica
    LEFT JOIN contas_com_diaria ccd
        ON ccd.codigo_conta_hospitalar = vcm.codigo_conta_medica
       AND ccd.codigo_lote = vcm.codigo_lote
    LEFT JOIN {{ ref('dbaps_procedimento') }} pr
        ON pr.codigo_procedimento = vcm.codigo_procedimento
    LEFT JOIN {{ ref('dbaps_usuario') }} u
        ON u.codigo_beneficiario = vcm.codigo_beneficiario
    LEFT JOIN {{ ref('dbaps_beneficiario_transito') }} bt
        ON bt.numero_carteira_beneficiario = vcm.numero_carteira_beneficiario
    WHERE vcm.codigo_motivo_glosa_item IS NULL
      AND vcm.codigo_motivo_glosa_equipe IS NULL
      AND vcm.codigo_refaturar = 'N'
      AND vcm.tipo_pagamento_cobranca IN ('CP', 'PN')
      AND vcm.tipo_origem = '2'
      AND vcm.data_competencia >= DATE '2022-01-01'
),

producao_medica_agregada AS (
    SELECT
        v.data_competencia,
        v.codigo_periodo,
        'PRODUCAO MEDICA' AS origem_despesa,
        v.tipo_cenario_intercambio,
        v.codigo_beneficiario,
        v.codigo_beneficiario_transito,
        CASE
            WHEN v.codigo_unimed_origem = '174' THEN
                COALESCE(v.numero_carteira_beneficiario, v.carteira_usuario_local, v.numero_carteira_beneficiario_log, v.numero_carteira_guia)
            ELSE
                COALESCE(v.numero_carteira_beneficiario, v.carteira_transito, v.numero_carteira_beneficiario_log, v.numero_carteira_guia)
        END AS numero_carteira_beneficiario,
        v.codigo_prestador_principal AS codigo_prestador_capa,
        NVL(v.codigo_prestador_solicitado, v.codigo_prestador_solicitante) AS codigo_prestador_solicitado,
        CASE
            WHEN v.codigo_prestador_solicitante IS NOT NULL AND NVL(v.tipo_pessoa_solicitante, 'F') <> 'J'
                THEN v.codigo_prestador_solicitante
            WHEN v.codigo_prestador_conselho IS NOT NULL AND NVL(v.tipo_pessoa_solicitante, 'F') <> 'J'
                THEN v.codigo_prestador_conselho
            ELSE NULL
        END AS codigo_prestador_solicitante,
        v.numero_registro_conselho_solicitante AS codigo_conselho_solicitante,
        v.nome_profissional_solicitante,
        v.codigo_prestador_executante,
        CASE WHEN v.tipo_pagamento = 'FI' THEN '0' ELSE v.codigo_procedimento END AS codigo_procedimento,
        v.tipo_procedimento,
        v.codigo_via_acesso,
        v.codigo_atividade_medica AS codigo_grau_participacao,
        v.carater_atendimento,
        v.codigo_conta_medica AS codigo_atendimento,
        v.tipo_conta_hospitalar,
        v.codigo_lote,
        v.data_realizacao,
        v.numero_guia,
        v.codigo_unimed_origem,
        v.codigo_unimed_executora AS codigo_unimed_destino,
        v.indicador_possui_diaria,
        v.nome_tipo_prestador_executante AS tipo_prestador,
        CASE
            WHEN v.codigo_unimed_origem = '174' AND v.dt_nasc_usuario_local IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(v.data_realizacao, v.dt_nasc_usuario_local) / 12)
            WHEN v.codigo_unimed_origem <> '174' AND v.dt_nasc_transito IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(v.data_realizacao, v.dt_nasc_transito) / 12)
            ELSE NULL
        END AS numero_idade_execucao,
        CASE
            WHEN v.codigo_unimed_origem = '174' THEN NVL(v.codigo_plano_execucao, v.plano_usuario_local)
            ELSE NVL(v.codigo_plano_execucao, TO_NUMBER(v.plano_transito DEFAULT NULL ON CONVERSION ERROR))
        END AS codigo_plano_execucao,
        SUM(v.quantidade_paga) AS quantidade_paga,
        SUM(
            CASE
                WHEN v.tipo_cenario_intercambio IN ('LOCAL_174_174', 'INTERCAMBIO_FORA_174')
                    THEN v.valor_total_pago_original
                ELSE v.valor_total_adicional_pago_original
            END
        ) AS valor_pago,
        v.codigo_cid,
        MAX(v.carregado_em) AS carregado_em,
        MAX(v.sistema_origem) AS sistema_origem
    FROM vcm_enriquecida v
    WHERE v.tipo_cenario_intercambio IS NOT NULL
      AND v.codigo_prestador_executante IS NOT NULL
    GROUP BY
        v.data_competencia,
        v.codigo_periodo,
        v.tipo_cenario_intercambio,
        v.codigo_beneficiario,
        v.codigo_beneficiario_transito,
        CASE
            WHEN v.codigo_unimed_origem = '174' THEN
                COALESCE(v.numero_carteira_beneficiario, v.carteira_usuario_local, v.numero_carteira_beneficiario_log, v.numero_carteira_guia)
            ELSE
                COALESCE(v.numero_carteira_beneficiario, v.carteira_transito, v.numero_carteira_beneficiario_log, v.numero_carteira_guia)
        END,
        v.codigo_prestador_principal,
        NVL(v.codigo_prestador_solicitado, v.codigo_prestador_solicitante),
        CASE
            WHEN v.codigo_prestador_solicitante IS NOT NULL AND NVL(v.tipo_pessoa_solicitante, 'F') <> 'J'
                THEN v.codigo_prestador_solicitante
            WHEN v.codigo_prestador_conselho IS NOT NULL AND NVL(v.tipo_pessoa_solicitante, 'F') <> 'J'
                THEN v.codigo_prestador_conselho
            ELSE NULL
        END,
        v.numero_registro_conselho_solicitante,
        v.nome_profissional_solicitante,
        v.codigo_prestador_executante,
        CASE WHEN v.tipo_pagamento = 'FI' THEN '0' ELSE v.codigo_procedimento END,
        v.tipo_procedimento,
        v.codigo_via_acesso,
        v.codigo_atividade_medica,
        v.carater_atendimento,
        v.codigo_conta_medica,
        v.tipo_conta_hospitalar,
        v.codigo_lote,
        v.data_realizacao,
        v.numero_guia,
        v.codigo_unimed_origem,
        v.codigo_unimed_executora,
        v.indicador_possui_diaria,
        v.nome_tipo_prestador_executante,
        CASE
            WHEN v.codigo_unimed_origem = '174' AND v.dt_nasc_usuario_local IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(v.data_realizacao, v.dt_nasc_usuario_local) / 12)
            WHEN v.codigo_unimed_origem <> '174' AND v.dt_nasc_transito IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(v.data_realizacao, v.dt_nasc_transito) / 12)
            ELSE NULL
        END,
        CASE
            WHEN v.codigo_unimed_origem = '174' THEN NVL(v.codigo_plano_execucao, v.plano_usuario_local)
            ELSE NVL(v.codigo_plano_execucao, TO_NUMBER(v.plano_transito DEFAULT NULL ON CONVERSION ERROR))
        END,
        v.codigo_cid
),

reembolso_agregado AS (
    SELECT
        reb.data_competencia_inclusao AS data_competencia,
        TO_CHAR(reb.data_inclusao, 'YYYYMM') AS codigo_periodo,
        'REEMBOLSO' AS origem_despesa,
        'REEMBOLSO' AS tipo_cenario_intercambio,
        reb.codigo_beneficiario,
        CAST(NULL AS NUMBER(32, 0)) AS codigo_beneficiario_transito,
        NVL(reb.numero_carteira_beneficiario, us.codigo_matricula_alternativa) AS numero_carteira_beneficiario,
        CAST(NULL AS NUMBER(14, 0)) AS codigo_prestador_capa,
        CAST(NULL AS NUMBER(22, 0)) AS codigo_prestador_solicitado,
        CAST(NULL AS NUMBER(14, 0)) AS codigo_prestador_solicitante,
        reb.codigo_conselho_solicitante,
        reb.nome_prestador_reembolso AS nome_profissional_solicitante,
        reb.codigo_prestador AS codigo_prestador_executante,
        itreb.codigo_procedimento,
        COALESCE(pr.tipo_procedimento, 'INDEFINIDO') AS tipo_procedimento,
        itreb.codigo_via_acesso,
        itreb.codigo_atividade_medica AS codigo_grau_participacao,
        reb.carater_atendimento,
        reb.codigo_reembolso AS codigo_atendimento,
        reb.tipo_internacao AS tipo_conta_hospitalar,
        CAST(NULL AS NUMBER(10, 0)) AS codigo_lote,
        itreb.data_realizacao,
        reb.numero_guia,
        reb.codigo_unimed_origem,
        reb.codigo_unimed_executora AS codigo_unimed_destino,
        'Não' AS indicador_possui_diaria,
        'REEMBOLSO' AS tipo_prestador,
        CASE
            WHEN reb.data_atendimento IS NOT NULL AND us.data_nascimento IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(reb.data_atendimento, us.data_nascimento) / 12)
            ELSE NULL
        END AS numero_idade_execucao,
        us.codigo_plano AS codigo_plano_execucao,
        itreb.quantidade_cobrada AS quantidade_paga,
        SUM(NVL(itreb.valor_procedimento, 0)) AS valor_pago,
        CAST(NULL AS VARCHAR2(10)) AS codigo_cid,
        MAX(reb.carregado_em) AS carregado_em,
        MAX(reb.sistema_origem) AS sistema_origem
    FROM {{ ref('dbaps_reembolso') }} reb
    INNER JOIN {{ ref('dbaps_itreembolso') }} itreb
        ON itreb.codigo_reembolso = reb.codigo_reembolso
    LEFT JOIN {{ ref('dbaps_procedimento') }} pr
        ON pr.codigo_procedimento = itreb.codigo_procedimento
    LEFT JOIN {{ ref('dbaps_usuario') }} us
        ON us.codigo_beneficiario = reb.codigo_beneficiario
    WHERE reb.data_competencia_inclusao >= DATE '2022-01-01'
    GROUP BY
        reb.data_competencia_inclusao,
        TO_CHAR(reb.data_inclusao, 'YYYYMM'),
        reb.codigo_beneficiario,
        NVL(reb.numero_carteira_beneficiario, us.codigo_matricula_alternativa),
        reb.codigo_conselho_solicitante,
        reb.nome_prestador_reembolso,
        reb.codigo_prestador,
        itreb.codigo_procedimento,
        COALESCE(pr.tipo_procedimento, 'INDEFINIDO'),
        itreb.codigo_via_acesso,
        itreb.codigo_atividade_medica,
        reb.carater_atendimento,
        reb.codigo_reembolso,
        reb.tipo_internacao,
        itreb.data_realizacao,
        reb.numero_guia,
        reb.codigo_unimed_origem,
        reb.codigo_unimed_executora,
        CASE
            WHEN reb.data_atendimento IS NOT NULL AND us.data_nascimento IS NOT NULL
                THEN TRUNC(MONTHS_BETWEEN(reb.data_atendimento, us.data_nascimento) / 12)
            ELSE NULL
        END,
        us.codigo_plano,
        itreb.quantidade_cobrada
),

unificada AS (
    SELECT * FROM producao_medica_agregada
    UNION ALL
    SELECT * FROM reembolso_agregado
)

SELECT
    u.*,
    ROW_NUMBER() OVER (
        PARTITION BY u.data_competencia, u.origem_despesa, u.codigo_atendimento
        ORDER BY u.codigo_procedimento, u.codigo_prestador_executante, u.data_realizacao, u.codigo_grau_participacao
    ) AS codigo_lancamento,
    CASE
        WHEN u.numero_idade_execucao IS NULL THEN 'Não informada'
        WHEN u.numero_idade_execucao BETWEEN 0 AND 18 THEN '0-18'
        WHEN u.numero_idade_execucao BETWEEN 19 AND 23 THEN '19-23'
        WHEN u.numero_idade_execucao BETWEEN 24 AND 28 THEN '24-28'
        WHEN u.numero_idade_execucao BETWEEN 29 AND 33 THEN '29-33'
        WHEN u.numero_idade_execucao BETWEEN 34 AND 38 THEN '34-38'
        WHEN u.numero_idade_execucao BETWEEN 39 AND 43 THEN '39-43'
        WHEN u.numero_idade_execucao BETWEEN 44 AND 48 THEN '44-48'
        WHEN u.numero_idade_execucao BETWEEN 49 AND 53 THEN '49-53'
        WHEN u.numero_idade_execucao BETWEEN 54 AND 58 THEN '54-58'
        ELSE '59+'
    END AS faixa_etaria
FROM unificada u
