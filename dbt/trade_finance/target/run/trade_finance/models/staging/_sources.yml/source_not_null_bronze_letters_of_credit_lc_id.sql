
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select lc_id
from "iceberg"."bronze"."letters_of_credit"
where lc_id is null



  
  
      
    ) dbt_internal_test