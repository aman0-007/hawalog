-- AQI per station and hour. CPCB rule: the highest score is the AQI, but only with
-- at least 3 pollutants, one of them PM2.5 or PM10. Otherwise the AQI is empty.
with summary as (
    select
        station_id,
        reading_at_utc,
        count(*) as pollutant_count,
        bool_or(pollutant in ('PM2.5', 'PM10')) as has_pm,
        max(score) as highest_score,
        -- the name breaks a tie, so that every rebuild gives the same answer
        arg_max(pollutant, (score, pollutant)) as highest_pollutant,
        any_value(source) as source
    from {{ ref('fct_readings') }}
    group by all
)

select
    station_id,
    reading_at_utc,
    case when pollutant_count >= 3 and has_pm then highest_score end as aqi,
    {{ aqi_category('case when pollutant_count >= 3 and has_pm then highest_score end') }} as category,
    case when pollutant_count >= 3 and has_pm then highest_pollutant end as main_pollutant,
    pollutant_count,
    source
from summary
