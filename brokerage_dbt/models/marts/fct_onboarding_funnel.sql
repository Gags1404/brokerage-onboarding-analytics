with users as (
    select * from {{ ref('dim_users') }}
),

funnel as (
    select * from {{ ref('int_user_onboarding_funnel') }}
)

select
    u.user_id,
    u.country_code,
    u.acquisition_channel,
    u.device_type,
    u.signed_up_at,
    u.signup_cohort_month,
    f.email_verified_at,
    f.kyc_started_at,
    f.kyc_approved_at,
    f.first_deposit_at,
    f.first_trade_at,
    (f.email_verified_at is not null)                                     as is_email_verified,
    (f.kyc_started_at    is not null)                                     as is_kyc_started,
    (f.kyc_approved_at   is not null)                                     as is_kyc_approved,
    (f.first_deposit_at  is not null)                                     as is_deposited,
    (f.first_trade_at    is not null)                                     as is_traded,
    coalesce(f.kyc_failed_attempts, 0)                                    as kyc_failed_attempts,
    (coalesce(f.kyc_failed_attempts, 0) > 0)                              as has_kyc_failed,
    (coalesce(f.kyc_failed_attempts, 0) > 0 and f.kyc_approved_at is not null) as is_kyc_recovered,
    f.first_kyc_failure_reason,
    f.days_to_kyc_approval,
    f.days_kyc_to_deposit,
    f.days_signup_to_deposit
from users u
left join funnel f
    on u.user_id = f.user_id