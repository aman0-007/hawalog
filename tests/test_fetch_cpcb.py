"""Tests for the hourly fetch. All records here are fake. No network is used."""

import json
from datetime import datetime, timezone

import pyarrow.parquet as pq
import pytest
import requests

from hawalog import fetch_cpcb as f

KEY = "secret-test-key"
NOW = datetime(2026, 1, 2, 3, 17, 5, tzinfo=timezone.utc)


def record(number, **changes):
    row = {
        "country": "India", "state": "Test_State", "city": "Testville",
        "station": f"Fake station {number}", "last_update": "02-01-2026 08:00:00",
        "latitude": "10.5", "longitude": "70.5", "pollutant_id": "PM2.5",
        "min_value": "10", "max_value": "30", "avg_value": "NA",
    }
    return {**row, **changes}


class Reply:
    def __init__(self, body, status_code=200):
        self.body, self.status_code = body, status_code

    def json(self):
        if isinstance(self.body, Exception):
            raise self.body
        return self.body


class FakeSession:
    """Gives back the prepared replies in order and remembers each offset."""

    def __init__(self, *replies):
        self.replies, self.offsets = list(replies), []

    def get(self, url, params, headers, timeout):
        assert "HawaLog" in headers["User-Agent"]  # python-requests is blocked
        self.offsets.append(params["offset"])
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply


def page(rows, total=None):
    return Reply({"total": len(rows) if total is None else total, "records": rows})


def go(tmp_path, *replies, key=KEY):
    waits = []
    session = FakeSession(*replies)
    status = f.run(tmp_path, key, "42", session, NOW, waits.append)
    logs = list(tmp_path.glob("data/logs/2026/01/02/03_42.json"))
    log = json.loads(logs[0].read_text()) if logs else None
    files = list(tmp_path.glob("data/raw/**/*"))
    parquet = [p for p in files if p.is_file()]
    return status, log, parquet, waits, session


def test_ok_run_writes_one_file_for_the_hour(tmp_path):
    status, log, files, waits, _ = go(tmp_path, page([record(1), record(2)]))
    assert status == "ok" and waits == []
    assert files == [tmp_path / "data/raw/2026/01/02/03.parquet"]
    table = pq.ParquetFile(files[0]).read()
    assert table.num_rows == log["row_count"] == 2
    assert table["avg_value"].to_pylist() == ["NA", "NA"]  # kept as sent
    assert table["fetched_at"][0].as_py() == NOW


def test_reads_every_page(tmp_path):
    status, log, _, _, session = go(
        tmp_path, page([record(1), record(2)], 3), page([record(3)], 3)
    )
    assert status == "ok" and log["row_count"] == 3
    assert session.offsets == [0, 2]


def test_retry_then_success(tmp_path):
    status, log, files, waits, _ = go(tmp_path, Reply({}, 502), page([record(1)]))
    assert status == "ok" and log["tries"] == 2 and waits == [30] and files


def test_empty_feed_writes_no_file(tmp_path):
    status, log, files, waits, _ = go(tmp_path, page([]), page([]), page([]))
    assert status == log["status"] == "empty"
    assert files == [] and waits == [30, 120] and log["error"] is None


@pytest.mark.parametrize("bad, message", [
    (Reply({}, 500), "HTTP 500"),
    (Reply(ValueError()), "reply was not JSON"),
    (Reply({"message": "x"}), "reply had no records list"),
])
def test_three_errors_mean_failed(tmp_path, bad, message):
    status, log, files, _, _ = go(tmp_path, bad, bad, bad)
    assert status == "failed" and log["error"] == message and files == []


def test_missing_pages_mean_failed(tmp_path):
    replies = [page([record(1)], 5), page([], 5)] * 3
    status, log, files, _, _ = go(tmp_path, *replies)
    assert status == "failed" and "1 of 5" in log["error"] and files == []


def test_key_never_reaches_the_log(tmp_path, capsys):
    leak = requests.ConnectionError(f"https://x/?api-key={KEY}")
    status, log, _, _, _ = go(tmp_path, leak, leak, leak)
    assert status == "failed" and log["error"] == "network error: ConnectionError"
    assert KEY not in json.dumps(log) + capsys.readouterr().out


def test_missing_key_is_reported(tmp_path):
    status, log, _, _, _ = go(tmp_path, key="")
    assert status == "failed" and log["error"] == "DATA_GOV_API_KEY is not set"


def test_same_hour_is_not_fetched_twice(tmp_path):
    go(tmp_path, page([record(1)]))
    status, _, files, _, session = go(tmp_path)
    assert status == "skipped" and session.offsets == [] and len(files) == 1


def test_old_column_names_work(tmp_path):
    row = record(1)
    for new, old in f.OLD_NAMES.items():
        row[old] = row.pop(new)
    _, _, files, _, _ = go(tmp_path, page([row]))
    assert pq.ParquetFile(files[0]).read()["max_value"].to_pylist() == ["30"]


def test_missing_column_means_failed(tmp_path):
    row = record(1)
    del row["station"]
    status, log, files, _, _ = go(tmp_path, page([row]))
    assert status == "failed" and "station" in log["error"] and files == []
