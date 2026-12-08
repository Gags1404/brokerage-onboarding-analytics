with source as (
    select * from {{ source('raw_brokerage', 'onboarding_events') }}
),

cleaned as (
    select
        cast(event_id as bigint)                    as event_id,
        cast(user_id as varchar)                    as user_id,
        lower(trim(event_name))                     as event_name,
        cast(event_timestamp as timestamp)          as event_at,
        nullif(lower(trim(failure_reason)), '')     as failure_reason
    from source
    where event_id is not null
)

select * from cleaned