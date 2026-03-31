
  
    

    create table "iceberg"."silver_gold"."dim_counterparties__dbt_tmp"
      
      
    as (
      -- Gold: Counterparty dimension with risk and exposure metrics

WITH counterparties AS (
    SELECT * FROM "iceberg"."silver_silver"."int_counterparties_enriched"
),

-- Aggregate exposure per counterparty from transactions
exposure AS (
    SELECT
        applicant_name AS counterparty_name,
        COUNT(DISTINCT lc_id) AS total_lcs,
        COUNT(*) AS total_transactions,
        CAST(SUM(amount) AS DECIMAL(18, 2)) AS total_exposure,
        CAST(AVG(amount) AS DECIMAL(18, 2)) AS avg_transaction_amount,
        MIN(transaction_date) AS first_transaction_date,
        MAX(transaction_date) AS last_transaction_date
    FROM "iceberg"."silver_silver"."int_transactions_enriched"
    GROUP BY 1
)

SELECT
    c.counterparty_id,
    c.counterparty_name,
    c.counterparty_type,
    c.risk_category,
    c.lei_code,
    c.is_active,
    c.onboarding_date,
    c.last_kyc_review,
    c.kyc_status,
    c.days_since_kyc,

    -- Jurisdiction
    c.jurisdiction_code,
    c.jurisdiction_label,
    c.jurisdiction_region,
    c.regulatory_framework,
    c.jurisdiction_group,

    -- Exposure (from transactions)
    COALESCE(e.total_lcs, 0) AS total_lcs,
    COALESCE(e.total_transactions, 0) AS total_transactions,
    COALESCE(e.total_exposure, 0) AS total_exposure,
    e.avg_transaction_amount,
    e.first_transaction_date,
    e.last_transaction_date,

    CURRENT_TIMESTAMP AS _transformed_at

FROM counterparties c
LEFT JOIN exposure e ON c.counterparty_name = e.counterparty_name
    );

  