
    
    

select
    counterparty_id as unique_field,
    count(*) as n_records

from "iceberg"."silver_silver"."int_counterparties_enriched"
where counterparty_id is not null
group by counterparty_id
having count(*) > 1


