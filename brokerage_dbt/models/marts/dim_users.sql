with users as (
    select * from {{ ref('stg_users') }}
)

select
    user_id,
    country_code,
    acquisition_channel,
    device_type,
    signed_up_at,
    cast(date_trunc('month', signed_up_at) as date) as signup_cohort_month
from users