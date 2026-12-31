-- What each station did in each CPCB reading of the last {{ var('reliability_days') }} days:
--   missing   the feed came, but this station had no reading
--   stuck     nothing changed for {{ var('stuck_hours') }} hours or more, or a dust reading was flat for a whole day
--   jump      a score moved further than an average can in that time
--   received  a normal reading
-- We read the feed about every 3 hours. Hours we did not read are left out.
with hours as (
    select reading_at_utc
    from {{ ref('int_reading_hours') }}
    where has_cpcb
        and reading_at_utc > (select max(reading_at_utc) from {{ ref('int_reading_hours') }})
            - interval {{ var('reliability_days') }} days
),

changes as (
    select
        *,
        abs(score - lag(score) over by_series) as change,
        date_diff('hour', lag(reading_at_utc) over by_series, reading_at_utc) as hours_apart
    from {{ ref('stg_cpcb') }}
    where score is not null
    window by_series as (partition by station_id, pollutant order by reading_at_utc)
),

readings as (
    select
        station_id,
        reading_at_utc,
        -- one text that changes when any pollutant's value changes
        string_agg(concat_ws(':', pollutant, score_min, score, score_max), '|' order by pollutant) as all_values,
        -- the feed's range covers a day, and real dust levels never stay equal for a day
        coalesce(bool_or(pollutant in ('PM2.5', 'PM10') and score_min = score_max), false) as is_flat,
        -- Scores stop at 500. An average of at least 16 hours can move by 500 / 16 = 31
        -- points in an hour, and one of at least 6 hours (CO and O3) by 500 / 6 = 83.
        -- Readings further apart than 4 hours are not compared.
        coalesce(bool_or(
            hours_apart <= 4
            and change > hours_apart * case when pollutant in ('CO', 'O3') then 83 else 31 end
        ), false) as has_jump
    from changes
    group by all
),

grid as (
    select station.station_id, hours.reading_at_utc, readings.all_values, readings.is_flat, readings.has_jump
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
        when is_flat then 'stuck'
        when max(reading_at_utc) over by_group - min(reading_at_utc) over by_group
            >= interval {{ var('stuck_hours') }} hours then 'stuck'
        when has_jump then 'jump'
        else 'received'
    end as status
from grouped
window by_group as (partition by station_id, value_group)
