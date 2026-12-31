-- OpenAQ hourly concentrations, cleaned. One row per station, pollutant and hour.
with raw as (
    select * from {{ read_store('data/openaq/*/*/*/*.parquet', {
        'location_id': 'bigint', 'sensor_id': 'bigint', 'parameter': 'varchar', 'units': 'varchar',
        'value': 'double', 'hour_end_utc': 'timestamptz', 'fetched_at': 'timestamptz'}) }}
)

select
    {{ station_id('map.station') }} as station_id,
    case raw.parameter
        when 'pm25' then 'PM2.5' when 'pm10' then 'PM10' when 'no2' then 'NO2'
        when 'o3' then 'O3' when 'so2' then 'SO2' when 'co' then 'CO'
    end as pollutant,
    raw.hour_end_utc at time zone 'UTC' as hour_end_utc,
    -- CPCB's CO limits are in mg/m³, OpenAQ sends µg/m³
    case raw.parameter when 'co' then raw.value / 1000 else raw.value end as concentration
from raw
inner join {{ ref('seed_station_map') }} as map on map.openaq_location_id = raw.location_id
where raw.value >= 0 and raw.units = 'µg/m³'
qualify row_number() over (
    partition by raw.location_id, raw.parameter, raw.hour_end_utc
    order by raw.fetched_at desc, raw.sensor_id desc
) = 1
