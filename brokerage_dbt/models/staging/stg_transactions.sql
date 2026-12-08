with source as (
    select * from {{ source('raw_brokerage', 'transactions') }}
),

cleaned as (
    select
        cast(tx_id as bigint)                       as transaction_id,
        cast(user_id as varchar)                    as user_id,
        cast(tx_date as date)                       as transaction_date,
        lower(trim(tx_type))                        as transaction_type,
        cast(amount_eur as double)                  as amount_eur
    from source
    where tx_id is not null
)

select * from cleaned