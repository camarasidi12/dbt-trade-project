{% macro add_jurisdiction_tag(jurisdiction_column) %}
    CASE
        WHEN {{ jurisdiction_column }} IN ('FR', 'BE', 'LU') THEN 'EU_WEST'
        WHEN {{ jurisdiction_column }} IN ('DE') THEN 'EU_CENTRAL'
        WHEN {{ jurisdiction_column }} IN ('GB') THEN 'UK'
        WHEN {{ jurisdiction_column }} IN ('US') THEN 'AMERICAS'
        WHEN {{ jurisdiction_column }} IN ('SG', 'HK') THEN 'APAC'
        ELSE 'OTHER'
    END AS jurisdiction_group
{% endmacro %}
