with cohort_sizes as (
    select
        signup_cohort_month,
        count(distinct user_id) as cohort_size
    from {{ ref('dim_users') }}
    group by 1
),

monthly_activity as (
    select
        signup_cohort_month,
        months_since_signup,
        count(distinct user_id) as active_users,
        round(sum(amount_eur), 2) as total_volume_eur
    from {{ ref('fct_transactions') }}
    where months_since_signup >= 0
    group by 1, 2
)

select
    a.signup_cohort_month,
    a.months_since_signup,
    c.cohort_size,
    a.active_users,
    round(a.active_users * 1.0 / c.cohort_size, 4) as retention_rate,
    a.total_volume_eur
from monthly_activity a
inner join cohort_sizes c
    on a.signup_cohort_month = c.signup_cohort_month
order by 1, 2