-- Test: No transaction should reference a non-existent Letter of Credit
-- Fails if any orphan transactions exist

SELECT t.transaction_id, t.lc_id
FROM {{ ref('stg_transactions') }} t
LEFT JOIN {{ ref('stg_letters_of_credit') }} lc
    ON t.lc_id = lc.lc_id
WHERE lc.lc_id IS NULL
