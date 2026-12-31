"""Hourly fetch: CPCB air quality feed (data.gov.in) -> one Parquet file.

One run does this:
  1. Ask the API for every record, page by page. Up to 3 tries.
  2. Rows arrived  -> write data/raw/YYYY/MM/DD/HH.parquet, log "ok".
     No rows       -> write no data file, log "empty".
     Error         -> write no data file, log "failed", exit with code 1.

Raw means raw: values are saved as the text the API sent. Cleaning is dbt's job.
"""

import argparse
import json
import os
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import pyarrow as pa
import pyarrow.parquet as pq
import requests

API_URL = "https://api.data.gov.in/resource/3b01bcb8-0b14-4abf-b6f2-c1bfd384ba69"
# data.gov.in leaves requests named "python-requests" hanging until they fail
# with HTTP 502, so every request must carry our own name.
HEADERS = {"User-Agent": "HawaLog/1.0 (+https://github.com/aman0-007/hawalog)"}
PAGE_SIZE = 5000  # the whole feed (about 4,000 rows) fits in one reply
MAX_PAGES = 100  # safety stop, far above what the feed needs
WAITS = [30, 120]  # seconds to wait after try 1 and try 2, so 3 tries in total
TIMEOUT = (15, 90)  # seconds to connect, seconds to read

FIELDS = [
    "country", "state", "city", "station", "last_update", "latitude",
    "longitude", "pollutant_id", "min_value", "max_value", "avg_value",
]
# The feed has used both naming styles, so accept either.
OLD_NAMES = {
    "min_value": "pollutant_min",
    "max_value": "pollutant_max",
    "avg_value": "pollutant_avg",
}
SCHEMA = pa.schema(
    [(name, pa.string()) for name in FIELDS]
    + [("fetched_at", pa.timestamp("s", tz="UTC")), ("run_id", pa.string())]
)


class FeedError(Exception):
    """The feed could not be read. The message is always safe to publish."""


def fetch_page(session, api_key, offset):
    params = {"api-key": api_key, "format": "json", "limit": PAGE_SIZE, "offset": offset}
    try:
        reply = session.get(API_URL, params=params, headers=HEADERS, timeout=TIMEOUT)
    except requests.RequestException as error:
        # The key is part of the URL, and requests puts the URL in its error
        # text. Keep only the error's type, because run logs are public.
        raise FeedError(f"network error: {type(error).__name__}") from None
    if reply.status_code != 200:
        raise FeedError(f"HTTP {reply.status_code}")
    try:
        body = reply.json()
    except ValueError:
        raise FeedError("reply was not JSON") from None
    if not isinstance(body, dict) or not isinstance(body.get("records"), list):
        raise FeedError("reply had no records list")
    return body


def fetch_all(session, api_key):
    """Return every record in the feed, or an empty list if it has none."""
    records = []
    for _ in range(MAX_PAGES):
        body = fetch_page(session, api_key, offset=len(records))
        page = body["records"]
        records += page
        total = int(body.get("total") or 0)
        if not page or len(records) >= total:
            break
    if len(records) < total:
        raise FeedError(f"incomplete: got {len(records)} of {total} records")
    return records


def fetch_with_retries(session, api_key, sleep=time.sleep):
    """Return (status, records, tries, error)."""
    for tries in range(1, len(WAITS) + 2):
        try:
            records, error = fetch_all(session, api_key), None
        except FeedError as problem:
            records, error = [], str(problem)
        print(f"Try {tries}: {error or f'{len(records)} rows'}", flush=True)
        if records:
            return "ok", records, tries, None
        if tries <= len(WAITS):
            sleep(WAITS[tries - 1])
    return ("failed" if error else "empty"), [], tries, error


def to_table(records, fetched_at, run_id):
    """Turn API records into a typed table. Values stay as text."""
    columns = {}
    for name in FIELDS:
        key = name if name in records[0] else OLD_NAMES.get(name, name)
        if key not in records[0]:
            raise FeedError(f"column missing from feed: {name}")
        values = [record.get(key) for record in records]
        columns[name] = [None if v is None else str(v) for v in values]
    columns["fetched_at"] = [fetched_at] * len(records)
    columns["run_id"] = [run_id] * len(records)
    return pa.table(columns, schema=SCHEMA)


def write_parquet(table, path):
    """Write to a temporary name first, so a crash never leaves half a file."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(".tmp")
    pq.write_table(table, temporary, compression="zstd")
    temporary.replace(path)


def run(store, api_key, run_id, session=None, now=None, sleep=time.sleep):
    """Do one hourly run. Return its status."""
    started = (now or datetime.now(timezone.utc)).replace(microsecond=0)
    folder = started.strftime("%Y/%m/%d")
    data_file = Path(store) / "data" / "raw" / folder / f"{started:%H}.parquet"
    if data_file.exists():
        print("This hour is already saved. Nothing to do.")
        return "skipped"

    if api_key:
        status, records, tries, error = fetch_with_retries(
            session or requests.Session(), api_key, sleep
        )
    else:
        status, records, tries, error = "failed", [], 0, "DATA_GOV_API_KEY is not set"

    if status == "ok":
        try:
            write_parquet(to_table(records, started, run_id), data_file)
        except FeedError as problem:
            status, error = "failed", str(problem)

    log = {
        "run_id": run_id,
        "hour_utc": started.strftime("%Y-%m-%dT%H:00:00Z"),
        "started_at": started.isoformat(),
        "status": status,
        "tries": tries,
        "row_count": len(records) if status == "ok" else 0,
        "error": error,
    }
    log_file = Path(store) / "data" / "logs" / folder / f"{started:%H}_{run_id}.json"
    log_file.parent.mkdir(parents=True, exist_ok=True)
    log_file.write_text(json.dumps(log, indent=2) + "\n")
    print(json.dumps(log))
    return status


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--store", default=".", help="folder that holds data/")
    store = parser.parse_args().store
    run_id = os.environ.get("RUN_ID") or f"local-{int(time.time())}"
    status = run(store, os.environ.get("DATA_GOV_API_KEY", "").strip(), run_id)
    sys.exit(1 if status == "failed" else 0)


if __name__ == "__main__":
    main()
