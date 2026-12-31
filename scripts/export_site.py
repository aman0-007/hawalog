"""Write the website's data files from the built dbt database.

home.json      every city with its newest AQI
city/<slug>.json   one city: pollutants, last 24 hours, last 30 days
stations.json  reliability of every station, and its last 7 days hour by hour

All times are UTC. The website shows them in Indian time.
"""

import json
import re
import shutil
import sys
from collections import Counter, defaultdict
from datetime import timedelta
from pathlib import Path

IST = timedelta(hours=5, minutes=30)
POLLUTANTS = ["PM2.5", "PM10", "NO2", "O3", "CO", "SO2", "NH3"]
STATUS_LETTER = {"received": "r", "missing": "m", "stuck": "s", "jump": "j"}


def make_slugs(places):
    """Give every (state, city) a short web name, adding the state if two cities share one."""
    def clean(text):
        return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")

    shared = Counter(clean(city) for _, city in places)
    return {
        (state, city): clean(city) if shared[clean(city)] == 1 else clean(f"{city} {state}")
        for state, city in places
    }


def iso(moment):
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ") if moment else None


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False), encoding="utf-8")


def export(db, out):
    def rows(query):
        return db.execute(query).fetchall()

    first, latest = rows("select min(reading_at_utc), max(reading_at_utc) from fct_station_aqi")[0]
    places = rows("""
        select state, city, avg(latitude), avg(longitude), count(*)
        from dim_station group by all order by city, state
    """)
    slugs = make_slugs([(state, city) for state, city, *_ in places])

    now = {(r[0], r[1]): r[2:] for r in rows("""
        select state, city, aqi, main_pollutant, stations_used from mart_city_aqi
        where reading_at_utc = (select max(reading_at_utc) from fct_station_aqi)
    """)}
    hours, days, pollutants = defaultdict(dict), defaultdict(dict), defaultdict(dict)
    for state, city, moment, aqi in rows("""
        select state, city, reading_at_utc, aqi from mart_city_aqi
        where reading_at_utc > (select max(reading_at_utc) from fct_station_aqi) - interval 24 hours
    """):
        hours[state, city][moment] = aqi
    for state, city, day, aqi in rows("select state, city, day_ist, aqi from mart_city_daily"):
        days[state, city][day] = aqi
    for state, city, name, *values in rows("""
        select state, city, pollutant, score, score_min, score_max, stations_used
        from mart_city_pollutants
        where reading_at_utc = (select max(reading_at_utc) from fct_station_aqi)
    """):
        pollutants[state, city][name] = values

    last_24 = [latest - timedelta(hours=n) for n in range(23, -1, -1)]
    today = (latest + IST).date()
    last_30 = [today - timedelta(days=n) for n in range(29, -1, -1)]

    shutil.rmtree(out, ignore_errors=True)
    cities = []
    for state, city, latitude, longitude, total in places:
        place = (state, city)
        aqi, main, used = now.get(place, (None, None, 0))
        summary = {
            "slug": slugs[place], "city": city, "state": state, "aqi": aqi,
            "main": main, "used": used, "total": total,
        }
        cities.append({
            **summary,
            "lat": latitude and round(latitude, 3), "lon": longitude and round(longitude, 3),
        })
        write(out / "city" / f"{slugs[place]}.json", {
            **summary,
            "latest": iso(latest), "first": iso(first),
            "pollutants": [
                [name, *pollutants[place].get(name, [None, None, None, 0])] for name in POLLUTANTS
            ],
            "hours": [[iso(moment), hours[place].get(moment)] for moment in last_24],
            "days": [[day.isoformat(), days[place].get(day)] for day in last_30],
        })
    write(out / "home.json", {"latest": iso(latest), "first": iso(first), "cities": cities})

    # Last 7 Indian days, one letter per hour: r received, m missing, s stuck, j jump,
    # f an hour we did not read, - before we began or still in the future.
    midnight = latest + IST
    midnight = midnight.replace(hour=0) - timedelta(days=6) - IST
    week = [midnight + timedelta(hours=n) for n in range(7 * 24)]
    feed = dict(rows("select reading_at_utc, has_cpcb from int_reading_hours"))
    status = defaultdict(dict)
    for station_id, moment, name in rows("""
        select station_id, reading_at_utc, status from fct_station_hours
        where reading_at_utc > (select max(reading_at_utc) from fct_station_aqi) - interval 8 days
    """):
        status[station_id][moment] = STATUS_LETTER[name]
    stations = [
        {
            "id": station_id, "name": name, "city": city, "slug": slugs[state, city],
            "score": score, "label": label, "expected": expected, "missing": missing, "stuck": stuck, "jump": jump, "far": far,
            "week": "".join(
                status[station_id].get(h, "f" if feed.get(h) is False else "-") for h in week
            ),
        }
        for station_id, name, city, state, score, label, expected, missing, stuck, jump, far in rows("""
            select station_id, station, city, state, score, label,
                readings_expected, readings_missing, readings_stuck, readings_jump, is_far_from_neighbours
            from mart_station_reliability inner join dim_station using (station_id)
            order by score nulls last, readings_missing + readings_stuck + readings_jump desc, station
        """)
    ]
    write(out / "stations.json", {
        "latest": iso(latest), "first": iso(first), "weekStart": iso(week[0]), "stations": stations,
    })
    return len(cities), len(stations)


if __name__ == "__main__":
    import duckdb

    database, folder = sys.argv[1:3]
    print("%d cities, %d stations" % export(duckdb.connect(database, read_only=True), Path(folder)))
