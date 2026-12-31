-- Every AQI score we have. CPCB first, OpenAQ only for hours CPCB missed.
select station_id, pollutant, reading_at_utc, score, score_min, score_max, 'cpcb' as source
from {{ ref('stg_cpcb') }}
where score is not null

union all

select
    scores.station_id, scores.pollutant, scores.reading_at_utc, scores.score,
    null as score_min, null as score_max, 'openaq' as source
from {{ ref('int_openaq_scores') }} as scores
inner join {{ ref('dim_station') }} as stations using (station_id)
