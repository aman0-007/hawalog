# HawaLog

An India air quality tracker. It saves official station readings every hour, because the
government feed only shows the latest values and keeps no history.

**Live site:** https://aman0-007.github.io/hawalog/

**Status:** stage 5 of 6. Next: more faulty-sensor checks.

```
CPCB feed  -- hourly -->  data/raw     --+
                                         +-->  dbt + DuckDB  -->  JSON  -->  Next.js site on GitHub Pages
OpenAQ API -- daily  -->  data/openaq  --+
```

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

## The feed holds AQI scores, not concentrations

I checked this for about 35 stations. I took OpenAQ's hourly µg/m³ values, applied CPCB's breakpoints
and compared the result with the feed for the same hour (30 Dec 2026, 10 pm IST).

| Pollutant | Average over | Typical difference from the feed |
| --- | --- | --- |
| NO2, SO2 | 24 hours | 0 points |
| PM10 | 24 hours | 1 point |
| PM2.5 | 24 hours | 3.5 points |
| CO | 8 hours | 1 point |
| O3 | 8 hours | 0 points |

"Typical" is the median. So a station's AQI is simply its highest score in the feed.

## How AQI is worked out

This follows CPCB's [National Air Quality Index](https://smartnet.niua.org/sites/default/files/resources/Air%20Quality%20Index.pdf) method.

- **Station:** the highest pollutant score, only if there are at least 3 pollutants and one is PM2.5 or PM10.
- **City:** the average of its stations, as in CPCB's daily bulletin.
- **Gaps:** when CPCB's feed misses an hour, OpenAQ concentrations are averaged and turned into scores with CPCB's breakpoints. CPCB gives no upper limit for "Severe", so scores there use a common extension and stop at 500.

## Models

| Model | One row per |
| --- | --- |
| `stg_cpcb`, `stg_openaq` | station, pollutant and hour |
| `dim_station` | station |
| `fct_readings` | station, pollutant and hour, from both sources |
| `fct_station_aqi` | station and hour |
| `mart_city_aqi` | city and hour |
| `mart_city_pollutants` | city, pollutant and hour |
| `mart_city_daily` | city and Indian day |
| `fct_station_hours` | station and hour: received, missing or stuck |
| `mart_station_reliability` | station, over the last 30 days |

The reliability score is this project's own rule: good hours ÷ expected hours × 100. A station is
"stuck" when none of its values change for 6 hours. Hours when the whole feed was missing do not count.

## Run the tests

```
pip install -r requirements-dev.txt
pytest
```

The tests use fake records and no network. To build the models on real data:

```
pip install -r requirements-dbt.txt
git worktree add store data
cd dbt && dbt build --profiles-dir . && cd ..
```

To see the website on your computer, after building the models:

```
python scripts/export_site.py dbt/hawalog.duckdb site/public/data
cd site && npm install && npm run dev
```

## How the website stays fresh

There is no server. After every hourly fetch, GitHub Actions rebuilds the models, writes them as small
JSON files, builds plain HTML pages and publishes them to GitHub Pages. If a dbt test fails, nothing is
published and the last good version stays online. When the newest reading is over 6 hours old, the site
says so.

## Set up your own copy

Get a free API key from [data.gov.in](https://www.data.gov.in) and save it as a GitHub Actions
secret named `DATA_GOV_API_KEY`, and a free [OpenAQ](https://explore.openaq.org/register) key named
`OPENAQ_API_KEY`. Create an empty `data` branch. In **Settings > Pages**, set the source to
**GitHub Actions**. Then run "Hourly fetch" from the Actions tab.

## Credits

Data: Central Pollution Control Board (CPCB), Government of India, through data.gov.in.
Gaps are filled from [OpenAQ](https://openaq.org).
Map: state boundaries from [DataMeet](https://github.com/datameet/maps), CC BY 4.0, simplified.
Icons: [Lucide](https://lucide.dev), ISC licence. Font: Poppins, SIL Open Font License.
