
  
    

    create table "iceberg"."silver_silver"."int_transactions_enriched__dbt_tmp"
      
      
    as (
      -- Intermediate: Transactions enriched with LC, counterparty and jurisdiction context
-- This is the core Silver model with jurisdiction tags for row-level security

WITH transactions AS (
    SELECT * FROM "iceberg"."silver_silver"."stg_transactions"
),

letters_of_credit AS (
    SELECT * FROM "iceberg"."silver_silver"."stg_letters_of_credit"
),

counterparties AS (
    SELECT * FROM "iceberg"."silver_silver"."stg_counterparties"
),

jurisdictions AS (
    SELECT * FROM "iceberg"."silver_silver"."jurisdiction_mapping"
)

SELECT
    t.transaction_id,
    t.lc_id,
    t.transaction_type,
    t.currency,
    t.amount,
    t.transaction_date,
    t.value_date,
    t.settlement_lag_days,
    t.status AS transaction_status,
    t.booking_entity,

    -- LC context
    lc.product_type,
    lc.commodity_type,
    lc.incoterm,
    lc.status AS lc_status,
    lc.is_live AS lc_is_live,
    lc.tenor_days AS lc_tenor_days,
    lc.amount AS lc_amount,

    -- Applicant context
    app.counterparty_name AS applicant_name,
    app.counterparty_type AS applicant_type,
    app.risk_category AS applicant_risk,

    -- Beneficiary context
    ben.counterparty_name AS beneficiary_name,

    -- Jurisdiction tags (for row-level security)
    t.jurisdiction_code,
    j.label AS jurisdiction_label,
    j.region AS jurisdiction_region,
    j.regulatory AS regulatory_framework,
    
    CASE
        WHEN t.jurisdiction_code IN ('FR', 'BE', 'LU') THEN 'EU_WEST'
        WHEN t.jurisdiction_code IN ('DE') THEN 'EU_CENTRAL'
        WHEN t.jurisdiction_code IN ('GB') THEN 'UK'
        WHEN t.jurisdiction_code IN ('US') THEN 'AMERICAS'
        WHEN t.jurisdiction_code IN ('SG', 'HK') THEN 'APAC'
        ELSE 'OTHER'
    END AS jurisdiction_group
,

    CURRENT_TIMESTAMP AS _transformed_at

FROM transactions t
LEFT JOIN letters_of_credit lc ON t.lc_id = lc.lc_id
LEFT JOIN counterparties app ON lc.applicant_id = app.counterparty_id
LEFT JOIN counterparties ben ON lc.beneficiary_id = ben.counterparty_id
LEFT JOIN jurisdictions j ON t.jurisdiction_code = j.code
    );

  