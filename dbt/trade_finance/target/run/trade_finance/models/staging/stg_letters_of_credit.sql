
  
    

    create table "iceberg"."silver_silver"."stg_letters_of_credit__dbt_tmp"
      
      
    as (
      -- Staging: letters of credit & guarantees
-- Cleans and deduplicates raw LC data from bronze

WITH source AS (
    SELECT * FROM "iceberg"."bronze"."letters_of_credit"
),

cleaned AS (
    SELECT
        lc_id,
        UPPER(product_type) AS product_type,
        applicant_id,
        beneficiary_id,
        issuing_bank_id,
        UPPER(currency) AS currency,
        CAST(amount AS DECIMAL(18, 2)) AS amount,
        UPPER(status) AS status,
        issue_date,
        expiry_date,
        UPPER(incoterm) AS incoterm,
        UPPER(commodity_type) AS commodity_type,
        UPPER(jurisdiction_code) AS jurisdiction_code,
        is_transferable,
        is_revolving,
        amendment_count,
        _ingested_at,
        -- Derived fields
        DATE_DIFF('day', issue_date, expiry_date) AS tenor_days,
        CASE
            WHEN status IN ('EXPIRED', 'SETTLED', 'CANCELLED') THEN FALSE
            ELSE TRUE
        END AS is_live,
        ROW_NUMBER() OVER (
            PARTITION BY lc_id
            ORDER BY _ingested_at DESC
        ) AS _row_num
    FROM source
)

SELECT * FROM cleaned WHERE _row_num = 1
    );

  