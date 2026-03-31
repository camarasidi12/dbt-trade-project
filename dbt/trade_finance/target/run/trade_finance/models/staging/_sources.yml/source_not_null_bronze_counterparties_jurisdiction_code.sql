
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select jurisdiction_code
from "iceberg"."bronze"."counterparties"
where jurisdiction_code is null



  
  
      
    ) dbt_internal_test