-- PM10 includes PM2.5, so a PM2.5 concentration can never be the higher one.
-- The feed holds scores, so turn them back into concentrations first. The 10% leaves
-- room for rounding. This is a warning: the source is wrong, not our code.
{{ config(severity = 'warn') }}

with concentrations as (
    select
        reading.station_id,
        reading.reading_at_utc,
        reading.pollutant,
        limits.value_low + (reading.score - limits.aqi_low)
            * (limits.value_high - limits.value_low) / (limits.aqi_high - limits.aqi_low) as amount
    from {{ ref('stg_cpcb') }} as reading
    inner join {{ ref('seed_aqi_breakpoints') }} as limits
        on limits.pollutant = reading.pollutant
        and reading.score <= limits.aqi_high
        and (reading.score > limits.aqi_low or limits.aqi_low = 0)
    where reading.pollutant in ('PM2.5', 'PM10') and reading.score < 500
)

select fine.station_id, fine.reading_at_utc, fine.amount as pm25, coarse.amount as pm10
from concentrations as fine
inner join concentrations as coarse using (station_id, reading_at_utc)
where fine.pollutant = 'PM2.5' and coarse.pollutant = 'PM10' and fine.amount > coarse.amount * 1.1
