
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    

select
    counterparty_id as unique_field,
    count(*) as n_records

from "iceberg"."silver_silver"."int_counterparties_enriched"
where counterparty_id is not null
group by counterparty_id
having count(*) > 1



  
  
      
    ) dbt_internal_test