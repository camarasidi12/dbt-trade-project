{% snapshot snap_counterparties %}
{{
    config(
        target_schema='silver',
        unique_key='counterparty_id',
        strategy='timestamp',
        updated_at='_ingested_at',
        invalidate_hard_deletes=True
    )
}}

SELECT
    counterparty_id,
    counterparty_name,
    counterparty_type,
    jurisdiction_code,
    risk_category,
    lei_code,
    is_active,
    onboarding_date,
    last_kyc_review,
    _ingested_at
FROM {{ source('bronze', 'counterparties') }}

{% endsnapshot %}
