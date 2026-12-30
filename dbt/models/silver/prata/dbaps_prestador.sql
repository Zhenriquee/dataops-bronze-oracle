{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_prestador_pk', ['codigo_prestador'], unique=true) }}",
            "{{ oracle_create_index('ix_prata_prest_conselho', ['codigo_conselho_prestador']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    p.codigo_prestador,
    p.codigo_prestador_pai,
    p.nome_prestador,
    p.nome_guerra_prestador,
    p.numero_cpf_cnpj,
    p.codigo_conselho_prestador,
    p.sigla_conselho,
    p.codigo_situacao_prestador,
    p.status_situacao_prestador,
    p.codigo_tipo_prestador,
    tp.nome_tipo_prestador,
    p.codigo_tipo_pessoa_prestador,
    p.tipo_pessoa_prestador,
    p.codigo_grupo_prestador,
    p.codigo_unimed,
    p.codigo_conselho_profissional,
    p.codigo_cidade_origem,
    p.nome_cidade,
    p.sigla_uf,
    p.numero_cep,
    p.data_cadastro,
    p.data_inativacao,
    p.carregado_em,
    p.sistema_origem
FROM {{ ref('stg_mvprd__prestador') }} p
LEFT JOIN {{ ref('stg_mvprd__tip_prestador') }} tp
    ON tp.codigo_tipo_prestador = p.codigo_tipo_prestador
