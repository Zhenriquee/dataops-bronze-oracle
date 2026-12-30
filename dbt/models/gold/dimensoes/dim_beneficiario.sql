{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_beneficiario_sk', ['sk_beneficiario'], unique=true) }}",
            "{{ oracle_create_index('ix_dim_benef_proprio', ['origem_beneficiario', 'codigo_beneficiario']) }}",
            "{{ oracle_create_index('ix_dim_benef_transito', ['origem_beneficiario', 'codigo_beneficiario_transito']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_beneficiario,
    'SENTINELA' AS origem_beneficiario,
    CAST(-1 AS NUMBER(12, 0)) AS codigo_beneficiario,
    CAST(NULL AS NUMBER(32, 0)) AS codigo_beneficiario_transito,
    CAST(NULL AS VARCHAR2(30)) AS numero_carteira_beneficiario,
    CAST(NULL AS VARCHAR2(3)) AS codigo_unimed,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_contrato,
    CAST(NULL AS NUMBER(20, 0)) AS codigo_plano,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_municipio_residencia_oficial,
    'Não informado' AS status_ativo,
    'Não informado' AS indicador_titular,
    'Não informado' AS tipo_beneficiario,
    'Não informado' AS descricao_sexo,
    'Não informado' AS descricao_estado_civil,
    'Não informado' AS indicador_vip,
    'Não informado' AS indicador_universitario,
    CAST(NULL AS DATE) AS data_nascimento,
    'Não informado' AS faixa_etaria,
    CAST(NULL AS DATE) AS data_cadastro,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_motivo_desligamento_oficial,
    CAST(0 AS NUMBER(1, 0)) AS flag_inclusao_futura,
    CAST(1 AS NUMBER(1, 0)) AS flag_registro_tecnico,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_beneficiario']) }} AS sk_beneficiario,
    'PROPRIO' AS origem_beneficiario,
    codigo_beneficiario,
    CAST(NULL AS NUMBER(32, 0)) AS codigo_beneficiario_transito,
    SUBSTR(codigo_matricula_alternativa, 1, 30) AS numero_carteira_beneficiario,
    '174' AS codigo_unimed,
    codigo_contrato,
    codigo_plano,
    codigo_municipio_residencia_oficial,
    status_ativo,
    indicador_titular,
    tipo_beneficiario,
    descricao_sexo,
    descricao_estado_civil,
    indicador_vip,
    indicador_universitario,
    data_nascimento,
    CASE
        WHEN data_nascimento IS NULL THEN 'Não informado'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 19 THEN '00-18 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 24 THEN '19-23 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 29 THEN '24-28 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 34 THEN '29-33 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 39 THEN '34-38 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 44 THEN '39-43 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 49 THEN '44-48 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 54 THEN '49-53 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 59 THEN '54-58 anos'
        ELSE '59+ anos'
    END AS faixa_etaria,
    data_cadastro,
    codigo_motivo_desligamento_oficial,
    flag_inclusao_futura,
    flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_usuario') }}

UNION ALL

SELECT
    {{ gerar_sk(["'TRANSITO'", 'codigo_beneficiario_transito']) }} AS sk_beneficiario,
    'TRANSITO' AS origem_beneficiario,
    CAST(NULL AS NUMBER(12, 0)) AS codigo_beneficiario,
    codigo_beneficiario_transito,
    SUBSTR(numero_carteira_beneficiario, 1, 30) AS numero_carteira_beneficiario,
    codigo_unimed,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_contrato,
    TO_NUMBER(codigo_plano DEFAULT NULL ON CONVERSION ERROR) AS codigo_plano,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_municipio_residencia_oficial,
    'Trânsito' AS status_ativo,
    'Não informado' AS indicador_titular,
    CASE
        WHEN codigo_tipo_beneficiario = 'S' THEN 'Saúde Ocupacional'
        WHEN codigo_tipo_beneficiario = 'M' THEN 'Medicina Assistencial'
        ELSE 'Intercâmbio / Trânsito'
    END AS tipo_beneficiario,
    descricao_sexo,
    'Não informado' AS descricao_estado_civil,
    'Não' AS indicador_vip,
    'Não' AS indicador_universitario,
    data_nascimento,
    CASE
        WHEN data_nascimento IS NULL THEN 'Não informado'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 19 THEN '00-18 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 24 THEN '19-23 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 29 THEN '24-28 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 34 THEN '29-33 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 39 THEN '34-38 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 44 THEN '39-43 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 49 THEN '44-48 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 54 THEN '49-53 anos'
        WHEN MONTHS_BETWEEN(SYSDATE, data_nascimento) / 12 < 59 THEN '54-58 anos'
        ELSE '59+ anos'
    END AS faixa_etaria,
    CAST(NULL AS DATE) AS data_cadastro,
    CAST(NULL AS NUMBER(10, 0)) AS codigo_motivo_desligamento_oficial,
    CAST(0 AS NUMBER(1, 0)) AS flag_inclusao_futura,
    CAST(0 AS NUMBER(1, 0)) AS flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_beneficiario_transito') }}
