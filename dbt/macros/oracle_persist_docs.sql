{% macro oracle__alter_relation_comment(relation, model) -%}
  {%- if model.description -%}
    {%- set escaped = model.description | replace("'", "''") -%}
    COMMENT ON TABLE {{ relation }} IS '{{ escaped[:3900] }}'
  {%- else -%}
    SELECT 1 FROM DUAL
  {%- endif -%}
{%- endmacro %}

{% macro oracle__alter_column_comment(relation, column_dict) -%}
  {%- set stmts = [] -%}
  {%- for col_name, col_info in column_dict.items() -%}
    {%- if col_info.description -%}
      {%- set escaped = col_info.description | replace("'", "''") -%}
      {%- do stmts.append("EXECUTE IMMEDIATE 'COMMENT ON COLUMN " ~ relation ~ "." ~ col_name ~ " IS ''" ~ (escaped[:3900] | replace("'", "''")) ~ "''';") -%}
    {%- endif -%}
  {%- endfor -%}
  {%- if stmts -%}
    BEGIN
      {{ stmts | join('\n      ') }}
    END;
  {%- else -%}
    SELECT 1 FROM DUAL
  {%- endif -%}
{%- endmacro %}
