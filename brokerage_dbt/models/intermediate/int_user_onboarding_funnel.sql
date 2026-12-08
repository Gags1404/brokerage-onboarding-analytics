with events as (
    select * from {{ ref('stg_onboarding_events') }}
),

first_failure_reason as (
    select
        user_id,
        failure_reason as first_kyc_failure_reason
    from (
        select
            user_id,
            failure_reason,
            row_number() over (
                partition by user_id
                order by event_at asc, event_id asc
            ) as rn
        from events
        where event_name = 'kyc_failed'
          and failure_reason is not null
    )
    where rn = 1
),

pivoted as (
    select
        user_id,
        min(case when event_name = 'signup'         then event_at end) as signup_at,
        min(case when event_name = 'email_verified' then event_at end) as email_verified_at,
        min(case when event_name = 'kyc_started'    then event_at end) as kyc_started_at,
        min(case when event_name = 'kyc_approved'   then event_at end) as kyc_approved_at,
        min(case when event_name = 'first_deposit'  then event_at end) as first_deposit_at,
        min(case when event_name = 'first_trade'    then event_at end) as first_trade_at,
        count(case when event_name = 'kyc_failed'   then 1 end)        as kyc_failed_attempts
    from events
    group by 1
)

select
    p.user_id,
    p.signup_at,
    p.email_verified_at,
    p.kyc_started_at,
    p.kyc_approved_at,
    p.first_deposit_at,
    p.first_trade_at,
    p.kyc_failed_attempts,
    f.first_kyc_failure_reason,
    round(date_diff('minute', p.kyc_started_at,  p.kyc_approved_at)  / 1440.0, 2) as days_to_kyc_approval,
    round(date_diff('minute', p.kyc_approved_at, p.first_deposit_at) / 1440.0, 2) as days_kyc_to_deposit,
    round(date_diff('minute', p.signup_at,       p.first_deposit_at) / 1440.0, 2) as days_signup_to_deposit
from pivoted p
left join first_failure_reason f
    on p.user_id = f.user_id