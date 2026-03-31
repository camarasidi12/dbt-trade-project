
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select transaction_id
from "iceberg"."silver_silver"."int_transactions_enriched"
where transaction_id is null



  
  
      
    ) dbt_internal_test