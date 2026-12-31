-- CPCB feed, cleaned. One row per station, pollutant and reading hour.
-- The feed's values are AQI scores (sub-indices), not concentrations.
with raw as (
    select * from {{ read_store('data/raw/*/*/*/*.parquet', {
        'state': 'varchar', 'city': 'varchar', 'station': 'varchar', 'last_update': 'varchar',
        'latitude': 'varchar', 'longitude': 'varchar', 'pollutant_id': 'varchar',
        'min_value': 'varchar', 'max_value': 'varchar', 'avg_value': 'varchar',
        'fetched_at': 'timestamptz'}) }}
)

select
    {{ station_id('station') }} as station_id,
    case pollutant_id when 'OZONE' then 'O3' else pollutant_id end as pollutant,
    -- last_update is Indian time, 5 hours 30 minutes ahead of UTC
    strptime(last_update, '%d-%m-%Y %H:%M:%S') - interval 330 minutes as reading_at_utc,
    try_cast(avg_value as integer) as score, -- "NA" becomes null
    try_cast(min_value as integer) as score_min,
    try_cast(max_value as integer) as score_max,
    trim(station) as station,
    trim(city) as city,
    replace(trim(state), '_', ' ') as state,
    try_cast(latitude as double) as latitude,
    try_cast(longitude as double) as longitude,
    fetched_at
from raw
where station is not null and last_update is not null
-- Two files can hold the same reading hour. Keep the newest copy.
qualify row_number() over (
    partition by {{ station_id('station') }}, pollutant_id, last_update order by fetched_at desc
) = 1
