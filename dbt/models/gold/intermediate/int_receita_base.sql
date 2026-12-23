{{ config(materialized='view') }}

WITH lancamentos_usuario_mensalidade AS (
    SELECT DISTINCT
        mu1.codigo_mensalidade_contrato,
        imu1.codigo_lancamento_mensalidade
    FROM {{ ref('dbaps_mens_usuario') }} mu1
    INNER JOIN {{ ref('dbaps_itmens_usuario') }} imu1
        ON imu1.codigo_mensalidade_beneficiario = mu1.codigo_mensalidade_beneficiario
),

itens_contrato_nao_alocados AS (
    SELECT
        imc.codigo_mensalidade_contrato,
        ROUND(
            SUM(
                CASE
                    WHEN lcm.codigo_tipo_operacao = 'C' THEN NVL(imc.valor_lancamento, 0)
                    WHEN lcm.codigo_tipo_operacao = 'D' THEN -ABS(NVL(imc.valor_lancamento, 0))
                    ELSE 0
                END
            ),
            4
        ) AS valor_lancamento_contrato
    FROM {{ ref('dbaps_itmens_contrato') }} imc
    INNER JOIN {{ ref('dbaps_lcto_mensalidade') }} lcm
        ON lcm.codigo_lancamento_mensalidade = imc.codigo_lancamento_mensalidade
    WHERE imc.codigo_lancamento_recebimento = 'N'
      AND NOT EXISTS (
          SELECT 1
          FROM lancamentos_usuario_mensalidade lum
          WHERE lum.codigo_mensalidade_contrato = imc.codigo_mensalidade_contrato
            AND lum.codigo_lancamento_mensalidade = imc.codigo_lancamento_mensalidade
      )
    GROUP BY imc.codigo_mensalidade_contrato
),

vidas_por_mensalidade_contrato AS (
    SELECT
        codigo_mensalidade_contrato,
        COUNT(codigo_beneficiario) AS quantidade_vidas
    FROM {{ ref('dbaps_mens_usuario') }}
    GROUP BY codigo_mensalidade_contrato
),

itens_usuario_agregados AS (
    SELECT
        imu.codigo_mensalidade_beneficiario,
        ROUND(
            SUM(
                CASE
                    WHEN lcm.codigo_tipo_operacao = 'C' THEN NVL(imu.valor_lancamento, 0)
                    WHEN lcm.codigo_tipo_operacao = 'D' THEN -ABS(NVL(imu.valor_lancamento, 0))
                    ELSE 0
                END
            ),
            4
        ) AS valor_lancamento_usuario
    FROM {{ ref('dbaps_itmens_usuario') }} imu
    INNER JOIN {{ ref('dbaps_lcto_mensalidade') }} lcm
        ON lcm.codigo_lancamento_mensalidade = imu.codigo_lancamento_mensalidade
    GROUP BY imu.codigo_mensalidade_beneficiario
)

SELECT
    mc.data_competencia_emissao AS data_competencia,
    TO_CHAR(mc.data_emissao, 'YYYYMM') AS codigo_periodo,
    mu.codigo_mensalidade_beneficiario,
    mc.codigo_mensalidade_contrato,
    mu.codigo_contrato,
    mu.codigo_beneficiario,
    mu.numero_carteira_beneficiario,
    mu.codigo_plano AS codigo_plano_execucao,
    mu.numero_idade_execucao,
    iua.valor_lancamento_usuario,
    NVL(imc.valor_lancamento_contrato, 0) AS valor_lancamento_contrato,
    mc.valor_mensalidade,
    NVL(vpmc.quantidade_vidas, 0) AS quantidade_vidas,
    CASE
        WHEN NVL(vpmc.quantidade_vidas, 0) = 1 THEN
            ROUND(iua.valor_lancamento_usuario + NVL(imc.valor_lancamento_contrato, 0), 4)
        ELSE
            ROUND(
                iua.valor_lancamento_usuario + NVL(
                    ROUND(
                        (
                            NVL(imc.valor_lancamento_contrato, 0) * (
                                (iua.valor_lancamento_usuario * 100) /
                                NULLIF(mc.valor_mensalidade - NVL(imc.valor_lancamento_contrato, 0), 0)
                            )
                        ) / 100,
                        4
                    ),
                    0
                ),
                4
            )
    END AS valor_total,
    CASE
        WHEN NVL(vpmc.quantidade_vidas, 0) <> 1
         AND (mc.valor_mensalidade - NVL(imc.valor_lancamento_contrato, 0)) = 0
        THEN 1
        ELSE 0
    END AS flag_divisor_zero_rateio,
    mc.carregado_em,
    mc.sistema_origem
FROM {{ ref('dbaps_mens_usuario') }} mu
INNER JOIN itens_usuario_agregados iua
    ON iua.codigo_mensalidade_beneficiario = mu.codigo_mensalidade_beneficiario
INNER JOIN {{ ref('dbaps_mens_contrato') }} mc
    ON mc.codigo_mensalidade_contrato = mu.codigo_mensalidade_contrato
INNER JOIN {{ ref('dbaps_contrato') }} con
    ON con.codigo_contrato = mu.codigo_contrato
LEFT JOIN itens_contrato_nao_alocados imc
    ON imc.codigo_mensalidade_contrato = mu.codigo_mensalidade_contrato
LEFT JOIN vidas_por_mensalidade_contrato vpmc
    ON vpmc.codigo_mensalidade_contrato = mc.codigo_mensalidade_contrato
WHERE (mc.codigo_processo_cobranca IS NOT NULL OR NVL(mc.valor_pago, 0) <> 0)
  AND mc.flag_cancelada = 0
  AND mc.tipo_receita = 'M'
  AND con.tipo_contrato NOT IN ('P', 'F', 'U')
  AND mc.data_competencia_emissao >= DATE '2022-01-01'
