
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select counterparty_id
from "iceberg"."silver_gold"."dim_counterparties"
where counterparty_id is null



  
  
      
    ) dbt_internal_test