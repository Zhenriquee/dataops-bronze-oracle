{{ config(materialized='table') }}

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

beneficiarios_na_fato AS (
    SELECT DISTINCT codigo_beneficiario
    FROM {{ ref('fato_movimentacao') }}
),

ciclos_validos AS (
    SELECT DISTINCT codigo_beneficiario
    FROM {{ ref('int_movimentacao_intervalos') }}
),

ausentes AS (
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
        u.sistema_origem
    FROM {{ ref('dbaps_usuario') }} u
    LEFT JOIN desligamento_resumo d
        ON d.codigo_beneficiario = u.codigo_beneficiario
    LEFT JOIN ciclos_validos cv
        ON cv.codigo_beneficiario = u.codigo_beneficiario
    WHERE NOT EXISTS (
        SELECT 1
        FROM beneficiarios_na_fato f
        WHERE f.codigo_beneficiario = u.codigo_beneficiario
    )
)

SELECT
    NVL(db.sk_beneficiario, '-1') AS sk_beneficiario,
    a.codigo_beneficiario,
    a.codigo_contrato,
    a.codigo_plano,
    a.status_ativo_prata,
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
            'Desligamento e reativação na mesma data (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || '), porém DT_REATIVACAO ficou menor que DT_DESLIGAMENTO com horário, invalidando a reativação.'
        WHEN a.flag_reativacao_invalida = 1 THEN
            'Data de reativação (' || TO_CHAR(a.ultima_data_reativacao, 'DD/MM/YYYY') || ') anterior ao desligamento (' || TO_CHAR(a.ultima_data_desligamento, 'DD/MM/YYYY') || ').'
        WHEN a.flag_possui_ciclo_valido = 1 THEN
            'Beneficiário possui ciclo válido, mas nenhuma competência carregada na fato_movimentacao cobriu o período (verificar ano inicial ou executar full-refresh).'
        ELSE
            'Ausente na fato_movimentacao por motivo não classificado; investigar ciclos em dbaps_usuario x dbaps_desligamento.'
    END AS justificativa_ausencia,
    'int_movimentacao_intervalos / fato_movimentacao' AS origem_regra,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    a.sistema_origem
FROM ausentes a
LEFT JOIN {{ ref('dim_beneficiario') }} db
    ON db.codigo_beneficiario = a.codigo_beneficiario
   AND db.sk_beneficiario <> '-1'
