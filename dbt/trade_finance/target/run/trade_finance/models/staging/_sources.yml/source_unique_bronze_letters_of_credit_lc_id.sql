
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    

select
    lc_id as unique_field,
    count(*) as n_records

from "iceberg"."bronze"."letters_of_credit"
where lc_id is not null
group by lc_id
having count(*) > 1



  
  
      
    ) dbt_internal_test