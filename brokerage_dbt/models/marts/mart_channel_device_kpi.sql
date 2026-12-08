with funnel as (
    select * from {{ ref('fct_onboarding_funnel') }}
)

select
    country_code,
    acquisition_channel,
    device_type,
    count(*)                                                          as total_users,
    sum(case when is_kyc_approved then 1 else 0 end)                  as kyc_approved_users,
    sum(case when has_kyc_failed  then 1 else 0 end)                  as kyc_failed_users,
    sum(case when is_deposited    then 1 else 0 end)                  as deposited_users,
    sum(case when is_traded       then 1 else 0 end)                  as traded_users,
    round(avg(case when is_kyc_approved then 1.0 else 0.0 end), 4)    as kyc_approval_rate,
    round(avg(case when is_deposited    then 1.0 else 0.0 end), 4)    as deposit_conversion_rate,
    round(avg(days_kyc_to_deposit), 2)                                as avg_days_kyc_to_deposit
from funnel
group by 1, 2, 3
order by 1, 2, 3