{{ config(materialized='view') }}

-- Adaptação da consulta validada historico_mensal_status_beneficiario_ativo_mantido_inativo.md
-- lendo exclusivamente da camada Prata (LAKE_PRATA) e aplicando blindagens do diagnóstico.
WITH usuarios_validos AS (
    SELECT
        codigo_beneficiario,
        codigo_contrato,
        codigo_plano,
        codigo_municipio_residencia_oficial,
        data_cadastro,
        carregado_em,
        sistema_origem
    FROM {{ ref('dbaps_usuario') }}
    WHERE flag_registro_tecnico = 0
      AND data_cadastro IS NOT NULL
      AND data_cadastro <= LAST_DAY(SYSDATE)
),

desligamentos_ordenados AS (
    SELECT
        d.codigo_beneficiario,
        d.codigo_motivo_desligamento,
        d.data_desligamento,
        d.data_hora_desligamento,
        CASE WHEN d.flag_reativacao_invalida = 0 THEN d.data_reativacao ELSE NULL END AS data_reativacao_valida,
        LAG(CASE WHEN d.flag_reativacao_invalida = 0 THEN d.data_reativacao ELSE NULL END) OVER (
            PARTITION BY d.codigo_beneficiario
            ORDER BY d.data_hora_desligamento ASC
        ) AS data_reativacao_anterior,
        LEAD(d.data_hora_desligamento) OVER (
            PARTITION BY d.codigo_beneficiario
            ORDER BY d.data_hora_desligamento ASC
        ) AS prox_data_hora_desligamento
    FROM {{ ref('dbaps_desligamento') }} d
),

ciclos_brutos AS (
    -- 1) Beneficiários nunca desligados
    SELECT
        u.codigo_beneficiario,
        u.codigo_contrato,
        u.codigo_plano,
        u.codigo_municipio_residencia_oficial,
        u.data_cadastro AS data_ativacao,
        CAST(NULL AS DATE) AS data_inativacao,
        CAST(NULL AS NUMBER(10, 0)) AS codigo_motivo_desligamento,
        'ADESAO' AS origem_ativacao,
        u.carregado_em,
        u.sistema_origem
    FROM usuarios_validos u
    WHERE NOT EXISTS (
        SELECT 1
        FROM desligamentos_ordenados d
        WHERE d.codigo_beneficiario = u.codigo_beneficiario
    )

    UNION ALL

    -- 2) Ciclos encerrados por desligamento (1º ciclo inicia na adesão; seguintes na reativação anterior)
    SELECT
        u.codigo_beneficiario,
        u.codigo_contrato,
        u.codigo_plano,
        u.codigo_municipio_residencia_oficial,
        NVL(d.data_reativacao_anterior, u.data_cadastro) AS data_ativacao,
        d.data_desligamento AS data_inativacao,
        d.codigo_motivo_desligamento,
        CASE WHEN d.data_reativacao_anterior IS NOT NULL THEN 'REATIVACAO' ELSE 'ADESAO' END AS origem_ativacao,
        u.carregado_em,
        u.sistema_origem
    FROM usuarios_validos u
    INNER JOIN desligamentos_ordenados d
        ON d.codigo_beneficiario = u.codigo_beneficiario

    UNION ALL

    -- 3) Ciclo atual aberto após a última reativação válida
    SELECT
        u.codigo_beneficiario,
        u.codigo_contrato,
        u.codigo_plano,
        u.codigo_municipio_residencia_oficial,
        d.data_reativacao_valida AS data_ativacao,
        CAST(NULL AS DATE) AS data_inativacao,
        CAST(NULL AS NUMBER(10, 0)) AS codigo_motivo_desligamento,
        'REATIVACAO' AS origem_ativacao,
        u.carregado_em,
        u.sistema_origem
    FROM usuarios_validos u
    INNER JOIN desligamentos_ordenados d
        ON d.codigo_beneficiario = u.codigo_beneficiario
    WHERE d.prox_data_hora_desligamento IS NULL
      AND d.data_reativacao_valida IS NOT NULL
)

SELECT
    codigo_beneficiario,
    codigo_contrato,
    codigo_plano,
    codigo_municipio_residencia_oficial,
    data_ativacao,
    data_inativacao,
    codigo_motivo_desligamento,
    origem_ativacao,
    carregado_em,
    sistema_origem
FROM ciclos_brutos
WHERE data_inativacao IS NULL OR data_ativacao <= data_inativacao
