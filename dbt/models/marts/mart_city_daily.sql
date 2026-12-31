-- AQI per city and Indian calendar day: the average of that day's hours.
select
    state,
    city,
    (reading_at_utc + interval 330 minutes)::date as day_ist,
    round(avg(aqi))::integer as aqi,
    count(*) as hours_used
from {{ ref('mart_city_aqi') }}
group by all
