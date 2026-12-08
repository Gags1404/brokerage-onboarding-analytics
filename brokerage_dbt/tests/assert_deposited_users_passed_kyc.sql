select
    user_id,
    is_kyc_approved,
    is_deposited
from {{ ref('fct_onboarding_funnel') }}
where is_deposited = true
  and is_kyc_approved = false