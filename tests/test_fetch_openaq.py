"""Tests for the OpenAQ fetch. All values are fake. No network is used."""

import json
from datetime import datetime, timedelta, timezone

import pyarrow.parquet as pq

from hawalog import fetch_openaq as f

UTC = timezone.utc
NOW = datetime(2026, 1, 10, 3, 0, 9, tzinfo=UTC)
HOUR = datetime(2026, 1, 9, 12, 30, tzinfo=UTC)


class FakeClient:
    """Sensor 71 and 73 belong to our station 7. hours: {hour end: value}."""

    def __init__(self, hours, broken=()):
        self.hours, self.broken, self.asked = hours, broken, []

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
        return [
            {"value": value, "period": {"datetimeTo": {"utc": end.strftime("%Y-%m-%dT%H:%M:%SZ")}}}
            for end, value in self.hours.items()
        ]


def go(store, hours, now=NOW, run_id="1", broken=()):
    client = FakeClient(hours, broken)
    status = f.run(store, client, {7}, run_id, now)
    log = json.loads(next(store.glob(f"data/openaq_logs/**/*_{run_id}.json")).read_text())
    files = sorted(store.glob("data/openaq/**/*.parquet"))
    return status, log, files, client


def test_saves_our_sensors_only(tmp_path):
    old = NOW - timedelta(hours=100)
    status, log, files, client = go(tmp_path, {HOUR: 10.0, HOUR + timedelta(hours=1): None, old: 99.0})
    assert status == "ok" and files == [tmp_path / "data/openaq/2026/01/10/03.parquet"]
    assert [path for path, _ in client.asked] == ["sensors/71/hours", "sensors/73/hours"]
    assert client.asked[0][1]["datetime_from"] == "2026-01-07T03:00:09Z"  # 3 days back
    rows = pq.ParquetFile(files[0]).read().to_pylist()
    assert [(row["sensor_id"], row["value"]) for row in rows] == [(71, 10.0), (73, 10.0)]
    assert rows[0]["hour_end_utc"] == HOUR and log["rows_new"] == 2


def test_next_run_saves_only_new_rows(tmp_path):
    go(tmp_path, {HOUR: 10.0})
    later = {HOUR: 10.0, HOUR + timedelta(hours=1): 20.0}
    status, log, files, _ = go(tmp_path, later, NOW + timedelta(hours=12), "2")
    assert status == "ok" and log["rows_received"] == 4 and log["rows_new"] == 2
    assert {row["value"] for row in pq.ParquetFile(files[1]).read().to_pylist()} == {20.0}


def test_nothing_new_writes_no_file(tmp_path):
    go(tmp_path, {HOUR: 10.0})
    status, _, files, _ = go(tmp_path, {HOUR: 10.0}, NOW + timedelta(hours=12), "2")
    assert status == "empty" and len(files) == 1


def test_looks_further_back_after_a_long_break(tmp_path):
    go(tmp_path, {HOUR: 10.0})
    _, log, _, _ = go(tmp_path, {}, NOW + timedelta(days=9), "2")
    assert log["hours_from"].startswith("2026-01-09T03:00")
    _, log, _, _ = go(tmp_path, {}, NOW + timedelta(days=90), "3")
    assert log["hours_from"].startswith("2026-03-01")  # never more than 40 days


def test_mostly_failing_sensors_save_nothing(tmp_path):
    broken = ("sensors/71/hours", "sensors/73/hours")
    status, log, files, _ = go(tmp_path, {HOUR: 10.0}, broken=broken)
    assert status == "failed" and files == [] and log["sensors_failed"] == 2


def test_client_retries_once():
    class Session:
        codes = [500, 200]

        def get(self, *args, **kwargs):
            code = self.codes.pop(0)
            return type("Reply", (), {"status_code": code, "json": lambda self: {"results": [1]}})()

    waits = []
    assert f.OpenAQ("key", Session(), waits.append).get("x") == [1]
    assert waits == [f.SECONDS_PER_CALL, 60, f.SECONDS_PER_CALL]
