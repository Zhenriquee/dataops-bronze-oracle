{{ config(materialized='view') }}

WITH ultimo_desligamento AS (
    SELECT
        codigo_beneficiario,
        data_desligamento,
        data_hora_desligamento,
        data_reativacao,
        flag_reativacao_invalida,
        ROW_NUMBER() OVER (
            PARTITION BY codigo_beneficiario
            ORDER BY data_hora_desligamento DESC
        ) AS rn
    FROM {{ ref('dbaps_desligamento') }}
),

desligamento_resumo AS (
    SELECT
        codigo_beneficiario,
        data_desligamento AS ultima_data_desligamento,
        data_hora_desligamento AS ultima_data_hora_desligamento,
        data_reativacao AS ultima_data_reativacao,
        flag_reativacao_invalida
    FROM ultimo_desligamento
    WHERE rn = 1
),

fato_resumo AS (
    SELECT
        codigo_beneficiario,
        COUNT(*) AS qtd_competencias_fato,
        MAX(data_competencia) AS ultima_competencia_fato,
        MAX(
            CASE
                WHEN data_competencia = TRUNC(SYSDATE, 'MM')
                 AND indicador_ativo_fim_mes = 1
                THEN 1
                ELSE 0
            END
        ) AS flag_ativo_competencia_atual
    FROM {{ ref('fato_movimentacao') }}
    GROUP BY codigo_beneficiario
),

ciclos_validos AS (
    SELECT DISTINCT codigo_beneficiario
    FROM {{ ref('int_movimentacao_intervalos') }}
),

ausentes_ou_divergentes AS (
    SELECT
        u.codigo_beneficiario,
        u.codigo_contrato,
        u.codigo_plano,
        u.status_ativo AS status_ativo_prata,
        u.data_cadastro,
        u.flag_registro_tecnico,
        u.flag_inclusao_futura,
        d.ultima_data_desligamento,
        d.ultima_data_hora_desligamento,
        d.ultima_data_reativacao,
        NVL(d.flag_reativacao_invalida, 0) AS flag_reativacao_invalida,
        CASE WHEN cv.codigo_beneficiario IS NOT NULL THEN 1 ELSE 0 END AS flag_possui_ciclo_valido,
        NVL(fr.qtd_competencias_fato, 0) AS qtd_competencias_fato,
        fr.ultima_competencia_fato,
        CASE
            WHEN NVL(fr.qtd_competencias_fato, 0) = 0 THEN 'AUSENTE_TOTAL'
            ELSE 'ATIVO_DESCONTINUADO_NA_FATO'
        END AS tipo_ocorrencia_quarentena,
        u.sistema_origem
    FROM {{ ref('dbaps_usuario') }} u
    LEFT JOIN desligamento_resumo d
        ON d.codigo_beneficiario = u.codigo_beneficiario
    LEFT JOIN ciclos_validos cv
        ON cv.codigo_beneficiario = u.codigo_beneficiario
    LEFT JOIN fato_resumo fr
        ON fr.codigo_beneficiario = u.codigo_beneficiario
    WHERE NVL(fr.qtd_competencias_fato, 0) = 0
       OR (
           u.status_ativo = 'Sim'
           AND NVL(fr.flag_ativo_competencia_atual, 0) = 0
       )
)

SELECT
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    a.codigo_beneficiario,
    a.codigo_contrato,
    a.codigo_plano,
    a.status_ativo_prata,
    a.tipo_ocorrencia_quarentena,
    a.ultima_competencia_fato,
    a.data_cadastro,
    a.ultima_data_desligamento,
    a.ultima_data_reativacao,
    a.flag_registro_tecnico,
    a.flag_inclusao_futura,
    a.flag_reativacao_invalida,
    CASE
        WHEN a.flag_registro_tecnico = 1 THEN 'REGISTRO_TECNICO'
        WHEN a.data_cadastro IS NULL THEN 'SEM_DATA_CADASTRO'
        WHEN a.flag_inclusao_futura = 1 OR a.data_cadastro > LAST_DAY(SYSDATE) THEN 'INCLUSAO_FUTURA'
        WHEN a.ultima_data_desligamento IS NOT NULL
         AND a.data_cadastro > a.ultima_data_desligamento THEN 'DESLIGAMENTO_ANTERIOR_ATIVACAO'
        WHEN a.flag_reativacao_invalida = 1
         AND a.ultima_data_reativacao IS NOT NULL
         AND TRUNC(a.ultima_data_reativacao) = a.ultima_data_desligamento THEN 'REATIVACAO_MESMO_DIA_HORA_ZERADA'
        WHEN a.flag_reativacao_invalida = 1 THEN 'REATIVACAO_ANTERIOR_DESLIGAMENTO'
        WHEN a.tipo_ocorrencia_quarentena = 'ATIVO_DESCONTINUADO_NA_FATO'
         AND a.ultima_data_desligamento IS NOT NULL
         AND a.ultima_data_reativacao IS NULL THEN 'DESLIGAMENTO_SEM_REATIVACAO_ATIVO_PRATA'
        WHEN a.flag_possui_ciclo_valido = 1 THEN 'FORA_JANELA_COMPETENCIA'
        ELSE 'NAO_CLASSIFICADO'
    END AS codigo_motivo_quarentena,
    CASE
        WHEN a.flag_registro_tecnico = 1 THEN
            'Beneficiário com código técnico/negativo (flag_registro_tecnico = 1), filtrado na camada Gold.'
        WHEN a.data_cadastro IS NULL THEN
            'Beneficiário sem data de inclusão/cadastro (data_cadastro IS NULL) na camada Prata.'
        WHEN a.flag_inclusao_futura = 1 OR a.data_cadastro > LAST_DAY(SYSDATE) THEN
            'Data de cadastro (' || TO_CHAR(a.data_cadastro, 'DD/MM/YYYY') || ') posterior ao fim do mês corrente.'
        WHEN a.ultima_data_desligamento IS NOT NULL
         AND a.data_cadastro > a.ultima_data_desligamento THEN
            'Data de desligamento (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || ') anterior à data de cadastro (' || TO_CHAR(a.data_cadastro, 'DD/MM/YYYY') || ').'
        WHEN a.flag_reativacao_invalida = 1
         AND a.ultima_data_reativacao IS NOT NULL
         AND TRUNC(a.ultima_data_reativacao) = a.ultima_data_desligamento THEN
            CASE
                WHEN a.tipo_ocorrencia_quarentena = 'ATIVO_DESCONTINUADO_NA_FATO' THEN
                    'Ativo na Prata/Dimensão, porém descontinuado na fato_movimentacao após ' || TO_CHAR(a.ultima_competencia_fato, 'YYYYMM') || ': desligamento e reativação na mesma data (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || '), com DT_REATIVACAO menor que DT_DESLIGAMENTO.'
                ELSE
                    'Desligamento e reativação na mesma data (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || '), porém DT_REATIVACAO ficou menor que DT_DESLIGAMENTO com horário, invalidando a reativação.'
            END
        WHEN a.flag_reativacao_invalida = 1 THEN
            CASE
                WHEN a.tipo_ocorrencia_quarentena = 'ATIVO_DESCONTINUADO_NA_FATO' THEN
                    'Ativo na Prata/Dimensão, porém descontinuado na fato_movimentacao após ' || TO_CHAR(a.ultima_competencia_fato, 'YYYYMM') || ': data de reativação (' || TO_CHAR(a.ultima_data_reativacao, 'DD/MM/YYYY') || ') anterior ao desligamento (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || ').'
                ELSE
                    'Data de reativação (' || TO_CHAR(a.ultima_data_reativacao, 'DD/MM/YYYY') || ') anterior ao desligamento (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || ').'
            END
        WHEN a.tipo_ocorrencia_quarentena = 'ATIVO_DESCONTINUADO_NA_FATO'
         AND a.ultima_data_desligamento IS NOT NULL
         AND a.ultima_data_reativacao IS NULL THEN
            'Ativo na Prata/Dimensão, porém possui desligamento (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || ') sem reativação na dbaps_desligamento, sendo descontinuado na fato_movimentacao após ' || TO_CHAR(a.ultima_competencia_fato, 'YYYYMM') || '.'
        WHEN a.flag_possui_ciclo_valido = 1 THEN
            'Beneficiário possui ciclo válido, mas a competência esperada não está na fato_movimentacao (verificar ano inicial ou executar full-refresh).'
        ELSE
            'Ausente ou descontinuado na fato_movimentacao por motivo não classificado; investigar ciclos em dbaps_usuario x dbaps_desligamento.'
    END AS justificativa_ausencia,
    'int_movimentacao_intervalos / fato_movimentacao' AS origem_regra,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    a.sistema_origem
FROM ausentes_ou_divergentes a
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = a.codigo_beneficiario
   AND db.sk_beneficiario <> '-1'
