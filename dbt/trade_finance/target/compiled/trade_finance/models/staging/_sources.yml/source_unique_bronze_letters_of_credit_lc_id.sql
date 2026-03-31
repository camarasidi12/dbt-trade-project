
    
    

select
    lc_id as unique_field,
    count(*) as n_records

from "iceberg"."bronze"."letters_of_credit"
where lc_id is not null
group by lc_id
having count(*) > 1


