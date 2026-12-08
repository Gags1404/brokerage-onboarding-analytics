with source as (
    select * from {{ source('raw_brokerage', 'users') }}
),

cleaned as (
    select
        cast(user_id as varchar)                    as user_id,
        upper(trim(country))                        as country_code,
        lower(trim(acquisition_channel))            as acquisition_channel,
        lower(trim(device_type))                    as device_type,
        cast(signup_date as timestamp)              as signed_up_at
    from source
    where user_id is not null
)

select * from cleaned