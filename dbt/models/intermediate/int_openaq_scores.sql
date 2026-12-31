-- For each hour that CPCB missed, turn OpenAQ concentrations into AQI scores.
-- CPCB method: average the last 24 hours (8 hours for CO and O3), then place that
-- average between its two breakpoints.
with averages as (
    select
        hours.station_id,
        hours.pollutant,
        gaps.reading_at_utc,
        avg(hours.concentration) as concentration,
        count(*) as hours_used
    from {{ ref('int_reading_hours') }} as gaps
    inner join {{ ref('stg_openaq') }} as hours
        on hours.hour_end_utc <= gaps.reading_at_utc
        and hours.hour_end_utc > gaps.reading_at_utc
            - case when hours.pollutant in ('CO', 'O3') then interval 8 hours else interval 24 hours end
    where not gaps.has_cpcb
    group by all
    -- CPCB needs 16 of 24 hours. For the 8-hour pollutants we ask for 6 of 8.
    having count(*) >= case when hours.pollutant in ('CO', 'O3') then 6 else 16 end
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
