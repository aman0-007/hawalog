-- AQI per city and hour: the average of its stations, as in CPCB's daily bulletin.
with stations as (
    select state, city, count(*) as stations_total
    from {{ ref('dim_station') }}
    group by all
),

cities as (
    select
        station.state,
        station.city,
        aqi.reading_at_utc,
        round(avg(aqi.aqi))::integer as aqi,
        mode(aqi.main_pollutant order by aqi.main_pollutant) as main_pollutant,
        count(*) as stations_used
    from {{ ref('fct_station_aqi') }} as aqi
    inner join {{ ref('dim_station') }} as station using (station_id)
    where aqi.aqi is not null
    group by all
)

select
    cities.state,
    cities.city,
    cities.reading_at_utc,
    cities.aqi,
    {{ aqi_category('cities.aqi') }} as category,
    cities.main_pollutant,
    cities.stations_used,
    stations.stations_total
from cities
inner join stations using (state, city)
