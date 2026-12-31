-- What each station did in each hour of the last {{ var('reliability_days') }} days: received, missing or stuck.
-- Hours without any CPCB feed are left out, because that is not the station's fault.
with hours as (
    select reading_at_utc
    from {{ ref('int_reading_hours') }}
    where has_cpcb
        and reading_at_utc > (select max(reading_at_utc) from {{ ref('int_reading_hours') }})
            - interval {{ var('reliability_days') }} days
),

readings as (
    -- one text that changes when any pollutant's value changes
    select
        station_id,
        reading_at_utc,
        string_agg(concat_ws(':', pollutant, score_min, score, score_max), '|' order by pollutant) as all_values
    from {{ ref('stg_cpcb') }}
    where score is not null
    group by all
),

grid as (
    select station.station_id, hours.reading_at_utc, readings.all_values
    from {{ ref('dim_station') }} as station
    inner join hours on hours.reading_at_utc >= station.first_seen_utc
    left join readings
        on readings.station_id = station.station_id and readings.reading_at_utc = hours.reading_at_utc
),

marked as (
    select *, all_values is distinct from lag(all_values) over by_station as is_new_value
    from grid
    window by_station as (partition by station_id order by reading_at_utc)
),

grouped as (
    select *, sum(is_new_value::integer) over (
        partition by station_id order by reading_at_utc
    ) as value_group
    from marked
)

select
    station_id,
    reading_at_utc,
    case
        when all_values is null then 'missing'
        when count(*) over (partition by station_id, value_group) >= {{ var('stuck_hours') }} then 'stuck'
        else 'received'
    end as status
from grouped
