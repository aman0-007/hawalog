-- Every hour since the first reading, and whether we hold a CPCB reading for it.
with covered as (
    select distinct reading_at_utc from {{ ref('stg_cpcb') }}
),

every_hour as (
    select unnest(generate_series(min(reading_at_utc), max(reading_at_utc), interval 1 hour)) as reading_at_utc
    from covered
)

select
    every_hour.reading_at_utc,
    covered.reading_at_utc is not null as has_cpcb
from every_hour
left join covered using (reading_at_utc)
