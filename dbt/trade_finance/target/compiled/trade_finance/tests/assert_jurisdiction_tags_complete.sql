-- Test: Every enriched transaction must have a valid jurisdiction group
-- Fails if any transaction has jurisdiction_group = 'OTHER' or NULL

SELECT transaction_id, jurisdiction_code, jurisdiction_group
FROM "iceberg"."silver_silver"."int_transactions_enriched"
WHERE jurisdiction_group IS NULL
   OR jurisdiction_group = 'OTHER'