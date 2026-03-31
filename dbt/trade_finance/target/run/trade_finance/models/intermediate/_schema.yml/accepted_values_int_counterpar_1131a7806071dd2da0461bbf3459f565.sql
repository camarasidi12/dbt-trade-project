
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    

with all_values as (

    select
        kyc_status as value_field,
        count(*) as n_records

    from "iceberg"."silver_silver"."int_counterparties_enriched"
    group by kyc_status

)

select *
from all_values
where value_field not in (
    'CURRENT','DUE_SOON','OVERDUE'
)



  
  
      
    ) dbt_internal_test