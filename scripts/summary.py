"""Print a short Markdown summary of the newest hour in the built database."""

import sys

import duckdb

db = duckdb.connect(sys.argv[1], read_only=True)
hour, stations, with_aqi = db.execute("""
    select reading_at_utc + interval 330 minutes, count(*), count(aqi)
    from fct_station_aqi
    where reading_at_utc = (select max(reading_at_utc) from fct_station_aqi)
    group by 1
""").fetchone()
hours, gaps = db.execute("select count(*), count(*) filter (not has_cpcb) from int_reading_hours").fetchone()

print(f"## {hour:%d %b %Y, %I:%M %p} IST\n")
print(f"- {stations} stations sent data, {with_aqi} have enough for an AQI")
print(f"- {hours} hours of history, {gaps} missed by the CPCB feed\n")
for title, order in (("Highest AQI", "desc"), ("Lowest AQI", "asc")):
    print(f"### {title}\n\n| City | AQI | Category | Main pollutant | Stations |\n| --- | --- | --- | --- | --- |")
    for row in db.execute(f"""
        select city, aqi, category, main_pollutant, stations_used || ' of ' || stations_total
        from mart_city_aqi
        where reading_at_utc = (select max(reading_at_utc) from mart_city_aqi)
        order by aqi {order}, city limit 5
    """).fetchall():
        print("| " + " | ".join(map(str, row)) + " |")
    print()
