
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  -- Test: No transaction should reference a non-existent Letter of Credit
-- Fails if any orphan transactions exist

SELECT t.transaction_id, t.lc_id
FROM "iceberg"."silver_silver"."stg_transactions" t
LEFT JOIN "iceberg"."silver_silver"."stg_letters_of_credit" lc
    ON t.lc_id = lc.lc_id
WHERE lc.lc_id IS NULL
  
  
      
    ) dbt_internal_test