-- One row per station, with its newest details.
select
    {{ station_id('latest.station') }} as station_id,
    latest.station,
    latest.city,
    latest.state,
    latest.latitude,
    latest.longitude,
    latest.first_seen_utc,
    latest.last_seen_utc,
    map.openaq_location_id
from (
    select
        arg_max(station, reading_at_utc) as station,
        arg_max(city, reading_at_utc) as city,
        arg_max(state, reading_at_utc) as state,
        arg_max(latitude, reading_at_utc) as latitude,
        arg_max(longitude, reading_at_utc) as longitude,
        min(reading_at_utc) as first_seen_utc,
        max(reading_at_utc) as last_seen_utc
    from {{ ref('stg_cpcb') }}
    group by station_id
) as latest
left join {{ ref('seed_station_map') }} as map on map.station = latest.station
