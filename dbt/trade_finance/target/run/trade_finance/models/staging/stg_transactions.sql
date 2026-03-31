
  
    

    create table "iceberg"."silver_silver"."stg_transactions__dbt_tmp"
      
      
    as (
      -- Staging: transactions
-- Cleans raw transaction data from bronze

WITH source AS (
    SELECT * FROM "iceberg"."bronze"."transactions"
),

cleaned AS (
    SELECT
        transaction_id,
        lc_id,
        UPPER(transaction_type) AS transaction_type,
        UPPER(currency) AS currency,
        CAST(amount AS DECIMAL(18, 2)) AS amount,
        transaction_date,
        value_date,
        UPPER(jurisdiction_code) AS jurisdiction_code,
        UPPER(status) AS status,
        UPPER(booking_entity) AS booking_entity,
        _ingested_at,
        -- Derived
        DATE_DIFF('day', transaction_date, value_date) AS settlement_lag_days,
        ROW_NUMBER() OVER (
            PARTITION BY transaction_id
            ORDER BY _ingested_at DESC
        ) AS _row_num
    FROM source
)

SELECT * FROM cleaned WHERE _row_num = 1
    );

  