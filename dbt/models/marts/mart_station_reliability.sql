-- Reliability score per station: good hours / expected hours x 100.
-- This is HawaLog's own rule, not CPCB's.
with counts as (
    select
        station_id,
        count(*) as hours_expected,
        count(*) filter (status = 'received') as hours_good,
        count(*) filter (status = 'missing') as hours_missing,
        count(*) filter (status = 'stuck') as hours_stuck,
        count(*) filter (status = 'jump') as hours_jump
    from {{ ref('fct_station_hours') }}
    group by all
),

scored as (
    -- a score from less than one day of data would mislead
    select *, case when hours_expected >= 24 then round(100.0 * hours_good / hours_expected)::integer end as score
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
    -- half a day or more away from its neighbours is worth a look
    coalesce(far.hours_far, 0) >= 12 as is_far_from_neighbours
from scored
left join {{ ref('int_far_from_neighbours') }} as far using (station_id)
