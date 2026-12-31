-- Reliability score per station: good readings / expected readings x 100.
-- This is HawaLog's own rule, not CPCB's.
with counts as (
    select
        station_id,
        count(*) as readings_expected,
        count(*) filter (status = 'received') as readings_good,
        count(*) filter (status = 'missing') as readings_missing,
        count(*) filter (status = 'stuck') as readings_stuck,
        count(*) filter (status = 'jump') as readings_jump
    from {{ ref('fct_station_hours') }}
    group by all
),

scored as (
    -- a score from less than a day of readings (8, one every 3 hours) would mislead
    select *, case when readings_expected >= 8 then round(100.0 * readings_good / readings_expected)::integer end as score
    from counts
)

select
    scored.*,
    case
        when score is null then 'Too new'
        when score >= 90 then 'Reliable'
        when score >= 75 then 'Watch'
        else 'Unreliable'
    end as label,
    -- far from its neighbours in at least half of the day's readings is worth a look
    coalesce(far.readings_compared >= 4 and far.readings_far * 2 >= far.readings_compared, false) as is_far_from_neighbours
from scored
left join {{ ref('int_far_from_neighbours') }} as far using (station_id)
