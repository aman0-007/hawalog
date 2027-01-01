<img src="docs/brand/social-preview.png" alt="Wheezel: the longer the weasel, the worse the air" width="100%">

# Wheezel

[![Website](https://github.com/aman0-007/wheezel/actions/workflows/website.yml/badge.svg)](https://github.com/aman0-007/wheezel/actions/workflows/website.yml)
[![Tests](https://github.com/aman0-007/wheezel/actions/workflows/tests.yml/badge.svg)](https://github.com/aman0-007/wheezel/actions/workflows/tests.yml)
[![Android app](https://img.shields.io/github/v/release/aman0-007/wheezel?label=android%20app)](https://github.com/aman0-007/wheezel/releases/latest)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-20174f)](LICENSE)

Air quality in India, day by day, and which stations you can trust.

**Live site: https://aman0-007.github.io/wheezel/** · **[Download the Android app](https://github.com/aman0-007/wheezel/releases/latest/download/Wheezel.apk)**

The longer the weasel, the worse the air. (The project began as HawaLog, so the Python package keeps that name.)

![Wheezel home page: white weasels as bars, longer for cities with worse air](docs/home.png)

The government's air quality feed shows only the latest reading. Once an hour passes, that reading is
gone. Wheezel saves the feed every 3 hours and fills the hours in between from a second source, so it can
show trends and spot stations that stop reporting, freeze or misbehave. It covers about 565 stations in 290 cities, runs by itself and costs nothing.

The Android app has the same screens and a home-screen widget. It is built with Flutter: see [`app/`](app/README.md).

## How it works

```mermaid
flowchart LR
    cpcb[CPCB feed] -->|every 3 hours| raw[(Parquet files<br>data branch)]
    openaq[OpenAQ API] -->|twice a day| raw
    raw --> dbt[dbt + DuckDB<br>models and tests]
    dbt -->|tests pass| json[JSON files] --> site[Next.js static site] --> pages[GitHub Pages]
```

GitHub Actions runs every step. There is no server and no database to look after.

| Workflow | When | What it does |
| --- | --- | --- |
| CPCB fetch | Every 3 hours | Saves the feed as one new Parquet file, with up to 3 tries |
| OpenAQ fill | 8:22 am and 8:22 pm IST | Saves OpenAQ values for the hours in between |
| Website | After a fetch, a new app release, or a change to the site or models | Builds and tests the models, then publishes the site |
| Android app | On every change to the app | Tests and builds the APK, then publishes it as a new release |
| Tests | On every push | Runs the Python tests |

If a dbt test fails, nothing is published and the last good site stays online. When the newest reading
is over 9 hours old, the site says so.

## Why these tools

| Choice | Reason |
| --- | --- |
| Parquet files on a `data` branch | Small, typed and free to keep. Raw files are never changed, so any model can be rebuilt. |
| DuckDB | Reads the Parquet files directly. The data is far too small to need Spark or a warehouse. |
| dbt | Every rule is a tested SQL model, in clear steps. |
| GitHub Actions | Two small jobs do not need Airflow. |
| Static site | Free, fast and nothing to keep running. |

## Why every 3 hours and not every hour

GitHub often starts scheduled runs late or skips them, so an hourly design would leave random holes. CPCB
scores are averages over 24 hours and change slowly, so 3 hours apart is close enough to follow them. OpenAQ
keeps history, so it fills the hours in between. It gets its values about half a day late, so each run asks
again for the last 3 days and saves only the rows that are new.

## What I found in the data

**The feed holds AQI scores, not concentrations.** Its page does not say so, but CO values of 40 or more
could not be mg/m³. I tested it on about 35 stations: I took OpenAQ's hourly µg/m³ values, applied CPCB's
breakpoints and compared the result with the feed for the same hour (30 Dec 2026, 10 pm IST).

| Pollutant | Average over | Typical (median) difference |
| --- | --- | --- |
| NO2, SO2 | 24 hours | 0 points |
| PM10 | 24 hours | 1 point |
| PM2.5 | 24 hours | 3.5 points |
| CO | 8 hours | 1 point |
| O3 | 8 hours | 0 points |

**The feed ignores Python's default name.** Requests called `python-requests` hang until they fail with
HTTP 502, while the same request from curl works. Sending the project's own User-Agent fixed it.

## How AQI is worked out

This follows CPCB's [National Air Quality Index](https://smartnet.niua.org/sites/default/files/resources/Air%20Quality%20Index.pdf) method.

- **Station:** the highest pollutant score, only if there are at least 3 pollutants and one is PM2.5 or PM10.
- **City:** the average of its stations, as in CPCB's daily bulletin.
- **Hours without a CPCB reading:** OpenAQ concentrations are averaged and turned into scores with CPCB's breakpoints. CPCB gives
  no upper limit for "Severe", so scores there use a common extension and stop at 500.

## How faulty sensors are found

Each station gets a reliability score: good readings ÷ expected readings × 100, over 30 days. This is the
project's own rule, not CPCB's.

| Problem | Rule | Why |
| --- | --- | --- |
| Missing | The feed came, but the station had no value | |
| Stuck | Nothing changed for 6 hours or more, or PM was flat for a whole day | Real dust levels always move |
| Jump | A score moved over 31 points for each hour between readings (83 for CO and O3) | Scores stop at 500, so an average of 16 hours cannot move more than 500 ÷ 16 in an hour |

Two more checks do not lower the score. A station far from others in its city in half of a day's readings is marked for a
closer look, because dirty corners are real. PM2.5 above PM10 gives a test warning, because PM10 includes PM2.5.

## Models

| Model | One row per |
| --- | --- |
| `stg_cpcb`, `stg_openaq` | station, pollutant and hour |
| `stg_runs` | fetch run |
| `int_reading_hours` | hour, and whether it has a CPCB reading |
| `int_openaq_scores` | station, pollutant and hour without a CPCB reading |
| `int_far_from_neighbours` | station |
| `dim_station` | station |
| `fct_readings` | station, pollutant and hour, from both sources |
| `fct_station_aqi` | station and hour |
| `fct_station_hours` | station and CPCB reading: received, missing, stuck or jump |
| `mart_city_aqi`, `mart_city_pollutants`, `mart_city_daily` | city and hour, pollutant or day |
| `mart_station_reliability` | station |

## Known limits

- GitHub can start a scheduled run late or skip it. OpenAQ covers most of those hours, half a day later.
- About 415 stations are matched to OpenAQ. The others have only the 3-hourly CPCB readings.
- In a city where only some stations are matched, the hours from OpenAQ average fewer stations.
- Records began on 31 December 2026, so long trends will take time.
- Many small files build up. Old ones will need combining into monthly files.

## Run it yourself

Python 3.13 and Node 22.

```
pip install -r requirements-dev.txt -r requirements-dbt.txt
pytest

git fetch origin data && git worktree add store data
cd dbt && dbt build --profiles-dir . && cd ..

python scripts/export_site.py dbt/hawalog.duckdb site/public/data
cd site && npm install && npm run dev
```

To run your own copy on GitHub:

1. Save a free key from [data.gov.in](https://www.data.gov.in) as the Actions secret `DATA_GOV_API_KEY`, and one
   from [OpenAQ](https://explore.openaq.org/register) as `OPENAQ_API_KEY`.
2. Create an empty `data` branch.
3. In **Settings > Pages**, set the source to **GitHub Actions**.
4. Run "CPCB fetch" from the Actions tab.

## Licence and brand

The code is under the [MIT licence](LICENSE). The data, map, icons and font keep their own licences, listed below.
Logo, colours, font and the social preview are in the [brand kit](docs/brand/README.md).

## Credits

- Data: Central Pollution Control Board (CPCB), Government of India, through data.gov.in. Gaps from [OpenAQ](https://openaq.org).
- Map: state boundaries from [DataMeet](https://github.com/datameet/maps), CC BY 4.0, simplified.
- Icons: [Lucide](https://lucide.dev), ISC licence. Font: Fredoka, SIL Open Font License.
