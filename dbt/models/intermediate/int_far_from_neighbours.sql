-- Readings in the last day when a station's PM2.5 score was far from its city's other stations.
-- Dirty corners are real, so this only asks for a closer look. It never lowers the score.
with recent as (
    select reading.station_id, station.state, station.city, reading.reading_at_utc, reading.score
    from {{ ref('stg_cpcb') }} as reading
    inner join {{ ref('dim_station') }} as station using (station_id)
    where reading.pollutant = 'PM2.5'
        and reading.score is not null
        and reading.reading_at_utc > (select max(reading_at_utc) from {{ ref('stg_cpcb') }}) - interval 24 hours
),

compared as (
    select mine.station_id, mine.reading_at_utc, mine.score, median(other.score) as others
    from recent as mine
    inner join recent as other
        on other.state = mine.state and other.city = mine.city
        and other.reading_at_utc = mine.reading_at_utc
        and other.station_id <> mine.station_id
    group by all
    having count(*) >= 3
)

select
    station_id,
    count(*) as readings_compared,
    count(*) filter (abs(score - others) > {{ var('far_points') }}) as readings_far
from compared
group by all
