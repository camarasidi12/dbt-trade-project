-- Gold: Daily transaction summary by jurisdiction and product type
-- Incremental with delete+insert strategy and 3-day lookback

{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['transaction_date', 'jurisdiction_code', 'product_type'],
        on_schema_change='append_new_columns',
        properties={
            "format": "'PARQUET'",
            "partitioning": "ARRAY['month(transaction_date)', 'jurisdiction_code']"
        }
    )
}}

WITH transactions AS (
    SELECT * FROM {{ ref('int_transactions_enriched') }}

    {% if is_incremental() %}
        WHERE _transformed_at > (
            SELECT COALESCE(MAX(_transformed_at), TIMESTAMP '1970-01-01')
            FROM {{ this }}
        ) - INTERVAL '3' DAY
    {% endif %}
)

SELECT
    transaction_date,
    jurisdiction_code,
    jurisdiction_region,
    product_type,

    -- Volume metrics
    COUNT(*) AS transaction_count,
    COUNT(DISTINCT lc_id) AS distinct_lc_count,
    COUNT(DISTINCT applicant_name) AS distinct_applicants,

    -- Amount metrics
    CAST(SUM(amount) AS DECIMAL(18, 2)) AS total_amount,
    CAST(AVG(amount) AS DECIMAL(18, 2)) AS avg_amount,
    CAST(MAX(amount) AS DECIMAL(18, 2)) AS max_amount,
    CAST(MIN(amount) AS DECIMAL(18, 2)) AS min_amount,

    -- Status breakdown
    COUNT(CASE WHEN transaction_status = 'COMPLETED' THEN 1 END) AS completed_count,
    COUNT(CASE WHEN transaction_status = 'PENDING' THEN 1 END) AS pending_count,
    COUNT(CASE WHEN transaction_status = 'REJECTED' THEN 1 END) AS rejected_count,

    -- Settlement performance
    CAST(AVG(settlement_lag_days) AS DECIMAL(5, 1)) AS avg_settlement_lag,

    CURRENT_TIMESTAMP AS _transformed_at

FROM transactions
GROUP BY 1, 2, 3, 4
