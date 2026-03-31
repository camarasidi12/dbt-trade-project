
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select jurisdiction_group
from "iceberg"."silver_gold"."dim_counterparties"
where jurisdiction_group is null



  
  
      
    ) dbt_internal_test