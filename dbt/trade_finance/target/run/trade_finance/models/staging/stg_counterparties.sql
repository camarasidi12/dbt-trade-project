
  
    

    create table "iceberg"."silver_silver"."stg_counterparties__dbt_tmp"
      
      
    as (
      -- Staging: counterparties
-- Cleans and deduplicates raw counterparty data from bronze

WITH source AS (
    SELECT * FROM "iceberg"."bronze"."counterparties"
),

cleaned AS (
    SELECT
        counterparty_id,
        TRIM(counterparty_name) AS counterparty_name,
        UPPER(counterparty_type) AS counterparty_type,
        UPPER(jurisdiction_code) AS jurisdiction_code,
        UPPER(risk_category) AS risk_category,
        UPPER(lei_code) AS lei_code,
        is_active,
        onboarding_date,
        last_kyc_review,
        _ingested_at,
        ROW_NUMBER() OVER (
            PARTITION BY counterparty_id
            ORDER BY _ingested_at DESC
        ) AS _row_num
    FROM source
)

SELECT * FROM cleaned WHERE _row_num = 1
    );

  