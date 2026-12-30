{% macro oracle_create_index(index_name, columns, unique=false) -%}
{%- set idx_name = index_name | upper -%}
{%- set col_list = columns if columns is string else (columns | join(', ')) -%}
{%- set unique_kw = 'UNIQUE ' if unique else '' -%}
DECLARE
    v_exists NUMBER := 0;
BEGIN
    SELECT COUNT(*)
      INTO v_exists
      FROM USER_INDEXES
     WHERE INDEX_NAME = '{{ idx_name }}';

    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE {{ unique_kw }}INDEX {{ this.schema | upper }}.{{ idx_name }} ON {{ this }} ({{ col_list }})';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE NOT IN (-955, -1408) THEN
            RAISE;
        END IF;
END;
{%- endmacro %}


{% macro oracle_gather_stats(estimate_percent='DBMS_STATS.AUTO_SAMPLE_SIZE', degree=2) -%}
BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(
        ownname          => UPPER('{{ this.schema }}'),
        tabname          => UPPER('{{ this.identifier }}'),
        estimate_percent => {{ estimate_percent }},
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE,
        degree           => {{ degree }}
    );
END;
{%- endmacro %}
