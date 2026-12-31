# HawaLog

An India air quality tracker. It saves official station readings every hour, because the
government feed only shows the latest values and keeps no history.

**Status:** stage 3 of 6. The hourly fetch is built. dbt models and the website come next.

## How the hourly fetch works

1. GitHub Actions starts a run at minute 20 of every hour (GitHub may start it late).
2. Python asks the [CPCB feed on data.gov.in](https://www.data.gov.in/resource/real-time-air-quality-index-various-locations) for every record, up to 3 tries.
3. The rows are saved as one new Parquet file. Old files are never changed.
4. A small log records what happened, including empty and failed runs.

| Result | Data file | Log | Run on GitHub |
| --- | --- | --- | --- |
| Rows arrived | Saved | `ok` | Green |
| No rows after 3 tries | None | `empty` | Green |
| Error after 3 tries | None | `failed` | Red |

## Where things are

| Branch | What | Path |
| --- | --- | --- |
| `main` | Code | `src/hawalog/fetch_cpcb.py` |
| `data` | Readings | `data/raw/YYYY/MM/DD/HH.parquet` (hours in UTC) |
| `data` | Run logs | `data/logs/YYYY/MM/DD/HH_<run id>.json` |

Raw values are kept exactly as text, including `NA`. Cleaning happens later in dbt.

The feed's values look like AQI scores (0 to 500), not concentrations. For example, PM2.5 is often
higher than PM10, which real concentrations cannot be.

## Run the tests

```
pip install -r requirements-dev.txt
pytest
```

The tests use fake records and no network.

## Set up your own copy

Get a free API key from [data.gov.in](https://www.data.gov.in) and save it as a GitHub Actions
secret named `DATA_GOV_API_KEY`. Create an empty `data` branch, then run "Hourly fetch" from the
Actions tab.

## Credits

Data: Central Pollution Control Board (CPCB), Government of India, through data.gov.in.
