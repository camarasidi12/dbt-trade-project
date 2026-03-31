
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select kyc_status
from "iceberg"."silver_silver"."int_counterparties_enriched"
where kyc_status is null



  
  
      
    ) dbt_internal_test