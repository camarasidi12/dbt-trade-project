
  
    

    create table "iceberg"."silver_silver"."stg_compliance_alerts__dbt_tmp"
      
      
    as (
      -- Staging: compliance alerts
-- Cleans raw AML/compliance alert data from bronze

WITH source AS (
    SELECT * FROM "iceberg"."bronze"."compliance_alerts"
),

cleaned AS (
    SELECT
        alert_id,
        transaction_id,
        counterparty_id,
        UPPER(alert_type) AS alert_type,
        UPPER(alert_status) AS alert_status,
        UPPER(severity) AS severity,
        alert_date,
        assigned_to,
        UPPER(jurisdiction_code) AS jurisdiction_code,
        resolution_date,
        _ingested_at,
        -- Derived
        CASE
            WHEN resolution_date IS NOT NULL
            THEN DATE_DIFF('day', CAST(alert_date AS DATE), resolution_date)
            ELSE NULL
        END AS resolution_days,
        CASE
            WHEN alert_status IN ('CLOSED_TRUE_POSITIVE', 'CLOSED_FALSE_POSITIVE') THEN TRUE
            ELSE FALSE
        END AS is_resolved,
        ROW_NUMBER() OVER (
            PARTITION BY alert_id
            ORDER BY _ingested_at DESC
        ) AS _row_num
    FROM source
)

SELECT * FROM cleaned WHERE _row_num = 1
    );

  