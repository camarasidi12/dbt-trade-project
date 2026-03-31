-- Intermediate: Counterparties with jurisdiction tags and risk enrichment

WITH counterparties AS (
    SELECT * FROM {{ ref('stg_counterparties') }}
),

jurisdictions AS (
    SELECT * FROM {{ ref('jurisdiction_mapping') }}
)

SELECT
    c.counterparty_id,
    c.counterparty_name,
    c.counterparty_type,
    c.risk_category,
    c.lei_code,
    c.is_active,
    c.onboarding_date,
    c.last_kyc_review,

    -- Jurisdiction enrichment
    c.jurisdiction_code,
    j.label AS jurisdiction_label,
    j.region AS jurisdiction_region,
    j.regulatory AS regulatory_framework,
    {{ add_jurisdiction_tag('c.jurisdiction_code') }},

    -- KYC health
    DATE_DIFF('day', c.last_kyc_review, CURRENT_DATE) AS days_since_kyc,
    CASE
        WHEN DATE_DIFF('day', c.last_kyc_review, CURRENT_DATE) > 365 THEN 'OVERDUE'
        WHEN DATE_DIFF('day', c.last_kyc_review, CURRENT_DATE) > 270 THEN 'DUE_SOON'
        ELSE 'CURRENT'
    END AS kyc_status,

    CURRENT_TIMESTAMP AS _transformed_at

FROM counterparties c
LEFT JOIN jurisdictions j ON c.jurisdiction_code = j.code
