
    
    

select
    transaction_id as unique_field,
    count(*) as n_records

from "iceberg"."silver_silver"."int_transactions_enriched"
where transaction_id is not null
group by transaction_id
having count(*) > 1


