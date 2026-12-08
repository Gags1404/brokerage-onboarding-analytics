select
    transaction_id,
    amount_eur
from {{ ref('fct_transactions') }}
where amount_eur <= 0