-- Score per city, pollutant and hour: the average of its stations.
-- score_min and score_max are the lowest and highest hourly scores at any station.
select
    station.state,
    station.city,
    reading.pollutant,
    reading.reading_at_utc,
    round(avg(reading.score))::integer as score,
    min(reading.score_min) as score_min,
    max(reading.score_max) as score_max,
    count(*) as stations_used
from {{ ref('fct_readings') }} as reading
inner join {{ ref('dim_station') }} as station using (station_id)
group by all
