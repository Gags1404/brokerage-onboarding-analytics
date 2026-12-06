-- ============================================================
-- 1. Stage-by-Stage Funnel & Step Conversion
-- ============================================================
WITH stage_counts AS (
    SELECT
        event_name,
        CASE event_name
            WHEN 'signup' THEN 1
            WHEN 'email_verified' THEN 2
            WHEN 'kyc_started' THEN 3
            WHEN 'kyc_approved' THEN 4
            WHEN 'first_deposit' THEN 5
            WHEN 'first_trade' THEN 6
        END AS stage_order,
        COUNT(DISTINCT user_id) AS users
    FROM onboarding_events
    WHERE event_name <> 'kyc_failed'
    GROUP BY event_name
)
SELECT
    stage_order,
    event_name,
    users,
    ROUND(100.0 * users / LAG(users) OVER (ORDER BY stage_order), 2) AS step_conversion_pct,
    ROUND(100.0 * users / FIRST_VALUE(users) OVER (ORDER BY stage_order), 2) AS overall_conversion_pct
FROM stage_counts
ORDER BY stage_order;

-- ============================================================
-- 2. Onboarding Drop-Off & Time-to-Fund by Device & Country
-- ============================================================
WITH user_milestones AS (
    SELECT
        u.user_id,
        u.country,
        u.device_type,
        u.acquisition_channel,
        MIN(CASE WHEN e.event_name = 'signup' THEN e.event_timestamp END) AS signup_ts,
        MIN(CASE WHEN e.event_name = 'kyc_started' THEN e.event_timestamp END) AS kyc_start_ts,
        MIN(CASE WHEN e.event_name = 'kyc_approved' THEN e.event_timestamp END) AS kyc_approved_ts,
        MIN(CASE WHEN e.event_name = 'first_deposit' THEN e.event_timestamp END) AS first_deposit_ts
    FROM users u
    LEFT JOIN onboarding_events e ON u.user_id = e.user_id
    GROUP BY u.user_id, u.country, u.device_type, u.acquisition_channel
)
SELECT
    device_type,
    country,
    COUNT(*) AS total_signups,
    ROUND(100.0 * COUNT(kyc_approved_ts) / NULLIF(COUNT(kyc_start_ts), 0), 2) AS kyc_pass_rate_pct,
    ROUND(100.0 * COUNT(first_deposit_ts) / COUNT(*), 2) AS signup_to_fund_pct,
    ROUND(AVG(julianday(first_deposit_ts) - julianday(signup_ts)), 2) AS avg_days_to_fund
FROM user_milestones
GROUP BY device_type, country
ORDER BY signup_to_fund_pct ASC;

-- ============================================================
-- 3. Monthly Cohort Retention Matrix (Funded Traders)
-- ============================================================
WITH funded_cohorts AS (
    SELECT
        user_id,
        strftime('%Y-%m', MIN(tx_date)) AS cohort_month
    FROM transactions
    WHERE tx_type = 'deposit'
    GROUP BY user_id
),
monthly_activity AS (
    SELECT DISTINCT
        t.user_id,
        fc.cohort_month,
        (CAST(strftime('%Y', t.tx_date) AS INT) - CAST(substr(fc.cohort_month, 1, 4) AS INT)) * 12
        + (CAST(strftime('%m', t.tx_date) AS INT) - CAST(substr(fc.cohort_month, 6, 2) AS INT)) AS month_index
    FROM transactions t
    JOIN funded_cohorts fc ON t.user_id = fc.user_id
    WHERE t.tx_type = 'trade'
),
cohort_sizes AS (
    SELECT cohort_month, COUNT(DISTINCT user_id) AS cohort_users
    FROM funded_cohorts
    GROUP BY cohort_month
)
SELECT
    ma.cohort_month,
    cs.cohort_users,
    ma.month_index,
    COUNT(DISTINCT ma.user_id) AS active_traders,
    ROUND(100.0 * COUNT(DISTINCT ma.user_id) / cs.cohort_users, 2) AS retention_pct
FROM monthly_activity ma
JOIN cohort_sizes cs ON ma.cohort_month = cs.cohort_month
WHERE ma.month_index BETWEEN 0 AND 5
GROUP BY ma.cohort_month, cs.cohort_users, ma.month_index
ORDER BY ma.cohort_month, ma.month_index;