{{
    config(
        materialized='incremental',
        unique_key='transaction_id',
        incremental_strategy='delete+insert',
        on_schema_change='fail'
    )
}}

with tx as (
    select * from {{ ref('stg_transactions') }}
    {% if is_incremental() %}
    where transaction_date >= (
        select coalesce(cast(max(transaction_date) - interval 3 day as date), date '1900-01-01')
        from {{ this }}
    )
    {% endif %}
),

users as (
    select
        user_id,
        country_code,
        acquisition_channel,
        device_type,
        signup_cohort_month
    from {{ ref('dim_users') }}
)

select
    t.transaction_id,
    t.user_id,
    t.transaction_date,
    cast(date_trunc('month', t.transaction_date) as date) as transaction_month,
    t.transaction_type,
    t.amount_eur,
    u.country_code,
    u.acquisition_channel,
    u.device_type,
    u.signup_cohort_month,
    date_diff(
        'month',
        u.signup_cohort_month,
        cast(date_trunc('month', t.transaction_date) as date)
    ) as months_since_signup
from tx t
inner join users u
    on t.user_id = u.user_id