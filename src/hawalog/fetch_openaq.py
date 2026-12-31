"""Twice a day: OpenAQ hourly values -> one Parquet file of new rows.

The CPCB feed is read every 3 hours, so most hours have no CPCB reading. OpenAQ
keeps history, so its values fill the hours in between. It gets them about half
a day late, and not all stations at once. So each run asks again for the last
3 days and saves only the rows we do not hold yet.

OpenAQ gives concentrations. dbt turns them into AQI scores.
"""

import argparse
import csv
import json
import os
import sys
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pyarrow as pa
import pyarrow.parquet as pq
import requests

from hawalog.fetch_cpcb import HEADERS, write_parquet

API_URL = "https://api.openaq.org/v3"
PARAMETERS = {"pm25", "pm10", "no2", "o3", "so2", "co"}
SECONDS_PER_CALL = 1.9  # keeps us under OpenAQ's 60 a minute and 2,000 an hour
LOOK_BACK = timedelta(hours=72)
MAX_LOOK_BACK = timedelta(days=40)  # one call returns at most 1,000 hours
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


def saved_rows(store, start):
    """Return the (sensor, hour) pairs we already hold for hours after start."""
    pairs = set()
    for file in Path(store, "data/openaq").glob("*/*/*/*.parquet"):
        # A file cannot hold hours later than the day it was saved.
        if "/".join(file.parts[-4:-1]) >= start.strftime("%Y/%m/%d"):
            table = pq.ParquetFile(file).read(["sensor_id", "hour_end_utc"])
            pairs.update(zip(table["sensor_id"].to_pylist(), table["hour_end_utc"].to_pylist()))
    return pairs


def find_start(store, now):
    """Look back 3 days, or further if the last file is older than that."""
    start = now - LOOK_BACK
    files = sorted(Path(store, "data/openaq").glob("*/*/*/*.parquet"))
    if files:
        saved_at = datetime.strptime("/".join(files[-1].with_suffix("").parts[-4:]), "%Y/%m/%d/%H")
        start = min(start, saved_at.replace(tzinfo=timezone.utc) - timedelta(hours=24))
    return max(start, now - MAX_LOOK_BACK)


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


def run(store, client, wanted, run_id, now=None):
    """Do one run. Return its status."""
    now = (now or datetime.now(timezone.utc)).replace(microsecond=0)
    start = find_start(store, now)
    sensors = fetch_sensors(client, wanted)
    print(f"Asking {len(sensors)} sensors for hours since {start:%d %b %H:%M} UTC", flush=True)
    rows, failed = fetch_hours(client, sensors, start, now)
    # Values that OpenAQ gets later are picked up by the next run.
    held = saved_rows(store, start)
    new = [row for row in rows if (row["sensor_id"], row["hour_end_utc"]) not in held]
    status = "failed" if failed > len(sensors) / 2 else "ok" if new else "empty"
    if status == "ok":
        new = [{**row, "fetched_at": now, "run_id": run_id} for row in new]
        write_parquet(
            pa.Table.from_pylist(new, schema=SCHEMA),
            Path(store, "data/openaq", now.strftime("%Y/%m/%d/%H.parquet")),
        )
    log = {
        "run_id": run_id, "started_at": now.isoformat(), "status": status,
        "hours_from": start.isoformat(), "sensors": len(sensors), "sensors_failed": failed,
        "rows_received": len(rows), "rows_new": len(new) if status == "ok" else 0,
    }
    log_file = Path(store, "data/openaq_logs", now.strftime("%Y/%m/%d"), f"{now:%H}_{run_id}.json")
    log_file.parent.mkdir(parents=True, exist_ok=True)
    log_file.write_text(json.dumps(log, indent=2) + "\n")
    print(json.dumps(log), flush=True)
    return status


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--store", default=".", help="folder that holds data/")
    store = parser.parse_args().store
    api_key = os.environ.get("OPENAQ_API_KEY", "").strip()
    if not api_key:
        sys.exit("OPENAQ_API_KEY is not set")
    with open(STATION_MAP, encoding="utf-8") as file:
        wanted = {int(row["openaq_location_id"]) for row in csv.DictReader(file)}
    run_id = os.environ.get("RUN_ID") or f"local-{int(time.time())}"
    sys.exit(1 if run(store, OpenAQ(api_key), wanted, run_id) == "failed" else 0)


if __name__ == "__main__":
    main()
