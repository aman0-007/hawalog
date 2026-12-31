"""Daily gap fill: OpenAQ hourly values -> one Parquet file per day with gaps.

A gap is an hour for which the CPCB feed gave us no reading. OpenAQ gets its
values about half a day late, so this looks at finished days only, 2 to 6 days
back. A day without gaps needs no file.

OpenAQ gives concentrations. AQI scores are averages over 24 hours, so the file
also holds the 24 hours before the first gap. dbt turns them into scores.
"""

import argparse
import csv
import json
import os
import sys
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import pyarrow as pa
import pyarrow.parquet as pq
import requests

from hawalog.fetch_cpcb import HEADERS, write_parquet

API_URL = "https://api.openaq.org/v3"
IST = timezone(timedelta(hours=5, minutes=30))
PARAMETERS = {"pm25", "pm10", "no2", "o3", "so2", "co"}
SECONDS_PER_CALL = 1.9  # keeps us under OpenAQ's 60 a minute and 2,000 an hour
DAYS_BACK = range(6, 1, -1)  # oldest first
MAX_FILLS = 2  # one day takes about 80 minutes, and a GitHub job may run for 6 hours
STATION_MAP = Path(__file__).parents[2] / "dbt" / "seeds" / "seed_station_map.csv"
SCHEMA = pa.schema([
    ("location_id", pa.int64()),
    ("sensor_id", pa.int64()),
    ("parameter", pa.string()),
    ("units", pa.string()),
    ("value", pa.float64()),
    ("hour_end_utc", pa.timestamp("s", tz="UTC")),
    ("fetched_at", pa.timestamp("s", tz="UTC")),
    ("run_id", pa.string()),
])


class OpenAQ:
    """A small client that waits between calls and retries once."""

    def __init__(self, api_key, session=None, sleep=time.sleep):
        self.session = session or requests.Session()
        self.headers = {**HEADERS, "X-API-Key": api_key}
        self.sleep = sleep

    def get(self, path, **params):
        """Return the results list, or None if both tries fail."""
        for wait_after in (60, 0):
            self.sleep(SECONDS_PER_CALL)
            try:
                reply = self.session.get(
                    f"{API_URL}/{path}", params=params, headers=self.headers, timeout=60
                )
                if reply.status_code == 200:
                    return reply.json()["results"]
                if reply.status_code in (401, 403):
                    raise SystemExit(f"OpenAQ refused the key: HTTP {reply.status_code}")
            except (requests.RequestException, ValueError, KeyError):
                pass
            self.sleep(wait_after)
        return None


def to_utc(last_update):
    """'31-12-2026 10:00:00' is Indian time. Return it in UTC."""
    local = datetime.strptime(last_update, "%d-%m-%Y %H:%M:%S").replace(tzinfo=IST)
    return local.astimezone(timezone.utc)


def saved_hours(store, day):
    """Hours of this Indian day for which we hold a CPCB reading."""
    hours = set()
    # An Indian day touches two UTC days, and a reading can be saved a little late.
    for offset in (-1, 0, 1):
        folder = Path(store, "data/raw", (day + timedelta(offset)).strftime("%Y/%m/%d"))
        for file in folder.glob("*.parquet"):
            column = pq.ParquetFile(file).read(["last_update"])["last_update"]
            hours |= {to_utc(text) for text in column.unique().to_pylist() if text}
    return hours


def find_gaps(store, day):
    """Hours of this Indian day with no reading, ignoring time before we began."""
    files = sorted(Path(store, "data/raw").glob("*/*/*/*.parquet"))
    if not files:
        return []
    column = pq.ParquetFile(files[0]).read(["last_update"])["last_update"]
    began = min(to_utc(text) for text in column.unique().to_pylist() if text)
    midnight = datetime(day.year, day.month, day.day, tzinfo=IST).astimezone(timezone.utc)
    hours = [midnight + timedelta(hours=n) for n in range(24)]
    return sorted(set(h for h in hours if h > began) - saved_hours(store, day))


def fetch_sensors(client, wanted):
    """Return {sensor_id: (location_id, parameter, units)} for our stations."""
    sensors = {}
    for page in range(1, 20):
        places = client.get("locations", iso="IN", limit=1000, page=page)
        if places is None:
            raise SystemExit("OpenAQ did not return the station list")
        for place in places:
            if place["id"] in wanted:
                for sensor in place["sensors"]:
                    kind = sensor["parameter"]
                    if kind["name"] in PARAMETERS:
                        sensors[sensor["id"]] = (place["id"], kind["name"], kind["units"])
        if len(places) < 1000:
            break
    return sensors


def fetch_hours(client, sensors, start, end):
    """Return (rows, number of sensors that failed)."""
    rows, failed = [], 0
    text = "%Y-%m-%dT%H:%M:%SZ"
    for sensor_id, (location_id, parameter, units) in sensors.items():
        hours = client.get(
            f"sensors/{sensor_id}/hours",
            datetime_from=start.strftime(text), datetime_to=end.strftime(text), limit=1000,
        )
        if hours is None:
            failed += 1
            continue
        for hour in hours:
            finish = datetime.fromisoformat(hour["period"]["datetimeTo"]["utc"])
            if hour["value"] is not None and start < finish <= end:
                rows.append({
                    "location_id": location_id, "sensor_id": sensor_id,
                    "parameter": parameter, "units": units,
                    "value": float(hour["value"]), "hour_end_utc": finish,
                })
    return rows, failed


def fill_day(store, day, client, wanted, run_id):
    """Fill one day. Return its status."""
    data_file = Path(store, "data/openaq", day.strftime("%Y/%m/%d.parquet"))
    if data_file.exists():
        return "already filled"
    gaps = find_gaps(store, day)
    if not gaps:
        return "no gaps"
    sensors = fetch_sensors(client, wanted)
    print(f"{day}: {len(gaps)} gaps, asking {len(sensors)} sensors", flush=True)
    rows, failed = fetch_hours(client, sensors, gaps[0] - timedelta(hours=24), gaps[-1])
    # With most sensors failing, save nothing so that tomorrow's run tries again.
    status = "failed" if not rows or failed > len(sensors) / 2 else "ok"
    now = datetime.now(timezone.utc).replace(microsecond=0)
    if status == "ok":
        rows = [{**row, "fetched_at": now, "run_id": run_id} for row in rows]
        write_parquet(pa.Table.from_pylist(rows, schema=SCHEMA), data_file)
    log = {
        "run_id": run_id, "day_ist": day.isoformat(), "finished_at": now.isoformat(),
        "status": status, "gap_hours_utc": [gap.strftime("%Y-%m-%dT%H:%MZ") for gap in gaps],
        "sensors": len(sensors), "sensors_failed": failed, "row_count": len(rows),
    }
    log_file = Path(store, "data/openaq_logs", day.strftime("%Y/%m"), f"{day:%d}_{run_id}.json")
    log_file.parent.mkdir(parents=True, exist_ok=True)
    log_file.write_text(json.dumps(log, indent=2) + "\n")
    print(json.dumps({**log, "gap_hours_utc": len(gaps)}), flush=True)
    return status


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--store", default=".", help="folder that holds data/")
    parser.add_argument("--day", type=date.fromisoformat, help="fill only this day, YYYY-MM-DD")
    options = parser.parse_args()
    api_key = os.environ.get("OPENAQ_API_KEY", "").strip()
    if not api_key:
        sys.exit("OPENAQ_API_KEY is not set")
    with open(STATION_MAP, encoding="utf-8") as file:
        wanted = {int(row["openaq_location_id"]) for row in csv.DictReader(file)}
    today = datetime.now(IST).date()
    days = [options.day] if options.day else [today - timedelta(n) for n in DAYS_BACK]
    run_id = os.environ.get("RUN_ID") or f"local-{int(time.time())}"
    client, results = OpenAQ(api_key), []
    for day in days:
        status = fill_day(options.store, day, client, wanted, run_id)
        print(f"{day}: {status}", flush=True)
        if status in ("ok", "failed"):
            results.append(status)
        if len(results) == MAX_FILLS:
            break
    sys.exit(1 if "failed" in results else 0)


if __name__ == "__main__":
    main()
