
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    

with all_values as (

    select
        jurisdiction_code as value_field,
        count(*) as n_records

    from "iceberg"."silver_silver"."int_transactions_enriched"
    group by jurisdiction_code

)

select *
from all_values
where value_field not in (
    'FR','BE','LU','DE','GB','US','SG','HK'
)



  
  
      
    ) dbt_internal_test