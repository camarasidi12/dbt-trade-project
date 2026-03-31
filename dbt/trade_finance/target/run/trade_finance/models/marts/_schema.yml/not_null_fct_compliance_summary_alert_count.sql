
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select alert_count
from "iceberg"."silver_gold"."fct_compliance_summary"
where alert_count is null



  
  
      
    ) dbt_internal_test