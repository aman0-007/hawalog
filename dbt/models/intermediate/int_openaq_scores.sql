-- For each hour without a CPCB reading, turn OpenAQ concentrations into AQI scores.
-- CPCB method: average the last 24 hours (8 hours for CO and O3), then place that
-- average between its two breakpoints.
with windows as (
    select
        station_id,
        pollutant,
        hour_end_utc as reading_at_utc,
        pollutant in ('CO', 'O3') as is_short,
        avg(concentration) over last_24 as average_24,
        count(*) over last_24 as hours_24,
        avg(concentration) over last_8 as average_8,
        count(*) over last_8 as hours_8
    from {{ ref('stg_openaq') }}
    window
        last_24 as (
            partition by station_id, pollutant order by hour_end_utc
            range between interval 23 hours preceding and current row
        ),
        last_8 as (
            partition by station_id, pollutant order by hour_end_utc
            range between interval 7 hours preceding and current row
        )
),

averages as (
    select
        windows.station_id,
        windows.pollutant,
        windows.reading_at_utc,
        case when is_short then average_8 else average_24 end as concentration,
        case when is_short then hours_8 else hours_24 end as hours_used
    from windows
    inner join {{ ref('int_reading_hours') }} as hours using (reading_at_utc)
    where not hours.has_cpcb
        -- CPCB needs 16 of 24 hours. For the 8-hour pollutants we ask for 6 of 8.
        and case when is_short then hours_8 >= 6 else hours_24 >= 16 end
)

select
    averages.station_id,
    averages.pollutant,
    averages.reading_at_utc,
    averages.concentration,
    averages.hours_used,
    coalesce(round(
        limits.aqi_low + (averages.concentration - limits.value_low)
        * (limits.aqi_high - limits.aqi_low) / (limits.value_high - limits.value_low)
    ), 500)::integer as score -- above the last limit, the score stays at 500
from averages
left join {{ ref('seed_aqi_breakpoints') }} as limits
    on limits.pollutant = averages.pollutant
    and averages.concentration <= limits.value_high
    and (averages.concentration > limits.value_low or limits.aqi_low = 0)
