"""Tests for the daily gap fill. All values are fake. No network is used."""

import json
from datetime import date, datetime, timedelta, timezone

import pyarrow as pa
import pyarrow.parquet as pq

from hawalog import fill_gaps as g

DAY = date(2026, 1, 2)
UTC = timezone.utc


def save_reading(store, local):
    """Save a one-row CPCB file for this Indian hour, fetched 80 minutes later."""
    saved = local.replace(tzinfo=g.IST).astimezone(UTC) + timedelta(minutes=80)
    path = store / "data/raw" / saved.strftime("%Y/%m/%d/%H.parquet")
    path.parent.mkdir(parents=True, exist_ok=True)
    pq.write_table(pa.table({"last_update": [local.strftime("%d-%m-%Y %H:%M:%S")]}), path)


def save_day(store, skip=(), start=datetime(2026, 1, 1, 12)):
    for n in range(48):
        local = start + timedelta(hours=n)
        if local not in skip:
            save_reading(store, local)


class FakeClient:
    def __init__(self, broken=()):
        self.broken, self.asked = broken, []

    def get(self, path, **params):
        if path == "locations":
            sensor = lambda i, name: {"id": i, "parameter": {"name": name, "units": "µg/m³"}}
            return [
                {"id": 7, "sensors": [sensor(71, "pm25"), sensor(72, "temperature"), sensor(73, "co")]},
                {"id": 8, "sensors": [sensor(81, "pm25")]},
            ]
        self.asked.append((path, params))
        if path in self.broken:
            return None
        end = datetime.strptime(params["datetime_to"], "%Y-%m-%dT%H:%M:%SZ")
        hour = lambda n, value: {
            "value": value,
            "period": {"datetimeTo": {"utc": (end - timedelta(hours=n)).isoformat() + "Z"}},
        }
        return [hour(0, 10.0), hour(23, 20.0), hour(24, 99.0), hour(1, None)]


def test_indian_time_becomes_utc():
    assert g.to_utc("02-01-2026 05:30:00") == datetime(2026, 1, 2, tzinfo=UTC)


def test_full_day_has_no_gaps(tmp_path):
    save_day(tmp_path)
    assert g.find_gaps(tmp_path, DAY) == []
    client = FakeClient()
    assert g.fill_day(tmp_path, DAY, client, {7}, "1") == "no gaps" and client.asked == []


def test_finds_the_missing_hour(tmp_path):
    save_day(tmp_path, skip=[datetime(2026, 1, 2, 9)])
    assert g.find_gaps(tmp_path, DAY) == [datetime(2026, 1, 2, 3, 30, tzinfo=UTC)]


def test_hours_before_we_began_are_not_gaps(tmp_path):
    save_day(tmp_path, start=datetime(2026, 1, 2, 10))
    assert g.find_gaps(tmp_path, DAY) == []


def test_fill_saves_only_our_stations_and_the_needed_hours(tmp_path):
    save_day(tmp_path, skip=[datetime(2026, 1, 2, 9)])
    client = FakeClient()
    assert g.fill_day(tmp_path, DAY, client, {7}, "1") == "ok"
    assert [path for path, _ in client.asked] == ["sensors/71/hours", "sensors/73/hours"]
    assert client.asked[0][1]["datetime_from"] == "2026-01-01T03:30:00Z"  # 24 hours before
    rows = pq.ParquetFile(tmp_path / "data/openaq/2026/01/02.parquet").read().to_pylist()
    assert [row["value"] for row in rows] == [10.0, 20.0] * 2  # no nulls, nothing too old
    assert g.fill_day(tmp_path, DAY, client, {7}, "2") == "already filled"


def test_mostly_failing_sensors_save_nothing(tmp_path):
    save_day(tmp_path, skip=[datetime(2026, 1, 2, 9)])
    client = FakeClient(broken=("sensors/71/hours", "sensors/73/hours"))
    assert g.fill_day(tmp_path, DAY, client, {7}, "1") == "failed"
    assert not (tmp_path / "data/openaq").exists()
    log = json.loads((tmp_path / "data/openaq_logs/2026/01/02_1.json").read_text())
    assert log["sensors_failed"] == 2 and log["status"] == "failed"


def test_client_retries_once():
    class Session:
        codes = [500, 200]

        def get(self, *args, **kwargs):
            code = self.codes.pop(0)
            return type("Reply", (), {"status_code": code, "json": lambda self: {"results": [1]}})()

    waits = []
    assert g.OpenAQ("key", Session(), waits.append).get("x") == [1]
    assert waits == [g.SECONDS_PER_CALL, 60, g.SECONDS_PER_CALL]
