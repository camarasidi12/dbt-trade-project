
  
    

    create table "iceberg"."silver_gold"."fct_compliance_summary__dbt_tmp"
      
      
    as (
      -- Gold: Compliance alert dashboard metrics

WITH alerts AS (
    SELECT * FROM "iceberg"."silver_silver"."stg_compliance_alerts"
),

counterparties AS (
    SELECT * FROM "iceberg"."silver_silver"."int_counterparties_enriched"
)

SELECT
    a.jurisdiction_code,
    c.jurisdiction_label,
    c.jurisdiction_region,
    a.alert_type,
    a.severity,

    -- Volume
    COUNT(*) AS alert_count,
    COUNT(CASE WHEN a.is_resolved THEN 1 END) AS resolved_count,
    COUNT(CASE WHEN NOT a.is_resolved THEN 1 END) AS open_count,

    -- Resolution metrics
    CAST(AVG(a.resolution_days) AS DECIMAL(5, 1)) AS avg_resolution_days,
    MAX(a.resolution_days) AS max_resolution_days,

    -- False positive rate
    CAST(
        COUNT(CASE WHEN a.alert_status = 'CLOSED_FALSE_POSITIVE' THEN 1 END) * 100.0
        / NULLIF(COUNT(CASE WHEN a.is_resolved THEN 1 END), 0)
    AS DECIMAL(5, 1)) AS false_positive_rate_pct,

    -- Risk distribution of alerted counterparties
    COUNT(DISTINCT CASE WHEN c.risk_category = 'HIGH' THEN c.counterparty_id END) AS high_risk_counterparties,
    COUNT(DISTINCT CASE WHEN c.risk_category = 'SANCTIONED' THEN c.counterparty_id END) AS sanctioned_counterparties,

    CURRENT_TIMESTAMP AS _transformed_at

FROM alerts a
LEFT JOIN counterparties c ON a.counterparty_id = c.counterparty_id
GROUP BY 1, 2, 3, 4, 5
    );

  