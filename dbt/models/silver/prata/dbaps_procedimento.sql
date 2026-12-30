{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_prata_proc_pk', ['codigo_procedimento'], unique=true) }}",
            "{{ oracle_create_index('ix_prata_proc_tipo', ['tipo_procedimento', 'codigo_procedimento']) }}",
            "{{ oracle_gather_stats() }}"
        ]
    )
}}

SELECT
    p.codigo_procedimento,
    p.codigo_grupo_procedimento,
    g.descricao_grupo_procedimento,
    g.codigo_tipo_grupo_procedimento,
    {{ classificar_tipo_procedimento('g.codigo_tipo_grupo_procedimento', 'p.codigo_natureza_procedimento') }} AS tipo_procedimento,
    p.codigo_grupo_carencia,
    p.codigo_grupo_direito,
    p.descricao_procedimento,
    p.descricao_sexo_permitido,
    p.codigo_tipo_guia,
    p.codigo_natureza_procedimento,
    p.codigo_item_despesa,
    p.data_inativacao,
    p.status_ativo,
    p.codigo_tipo_tabela,
    p.codigo_tipo_ato,
    p.carregado_em,
    p.sistema_origem
FROM {{ ref('stg_mvprd__procedimento') }} p
LEFT JOIN {{ ref('stg_mvprd__grupo_procedimento') }} g
    ON g.codigo_grupo_procedimento = p.codigo_grupo_procedimento
