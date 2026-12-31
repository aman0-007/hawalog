"use client";

import Link from "next/link";
import { CATEGORIES, average, category } from "@/lib/aqi";
import { useData } from "@/lib/data";
import { fullDay, moment } from "@/lib/time";
import Chart from "./Chart";
import Icon from "./Icon";
import { Aqi, Card, Empty, Failed, Loading, Scale, StaleNotice } from "./Parts";

function AqiBar({ value }) {
  return (
    <div className="aqi-bar" aria-hidden="true">
      <div>
        {CATEGORIES.map(({ name, token, to, from }) => (
          <span key={name} style={{ flexGrow: to - Math.max(from - 1, 0), background: `var(--aqi-${token})` }} />
        ))}
        <i style={{ left: `${value / 5}%` }} />
      </div>
      <p>{[0, 100, 200, 300, 400, 500].map((mark) => <span key={mark}>{mark}</span>)}</p>
    </div>
  );
}

function Pollutants({ rows }) {
  return (
    <ul className="pollutants">
      {rows.map(([name, score, low, high]) => (
        <li key={name}>
          <span className="place">
            <b>{name}</b><small>{name === "CO" || name === "O3" ? "8" : "24"}-hour average</small>
          </span>
          <span className="range">{low == null || high == null ? "–" : `${low} to ${high}`}</span>
          <Aqi value={score} />
        </li>
      ))}
    </ul>
  );
}

export default function CityView({ slug, city, state }) {
  const { data, failed, retry } = useData([`city/${slug}.json`]);
  const now = data?.[0];
  const mean = now && average(now.days.map(([, aqi]) => aqi));
  const daysKnown = now?.days.filter(([, aqi]) => aqi != null).length;
  const hoursKnown = now?.hours.filter(([, aqi]) => aqi != null).length;

  return (
    <>
      {now && <StaleNotice latest={now.latest} />}
      <div className="heading">
        <div>
          <nav className="crumbs" aria-label="Breadcrumb"><Link href="/">Home</Link> / {city}</nav>
          <h1>{city}</h1>
          <p>{state === city ? "" : `${state}. `}{now ? `24-hour AQI at ${moment(now.latest)}` : failed ? "No update to show" : "Loading readings…"}</p>
        </div>
        <Link className="button" href={`/compare/?cities=${slug}`}><Icon name="columns" size={20} />Compare this city</Link>
      </div>
      {failed ? <Failed retry={retry} /> : (
        <div className="city">
          <Card title="Current AQI">
            {!now ? <Loading rows={4} /> : now.aqi == null ? (
              <div className="no-aqi">
                <strong>No AQI right now</strong>
                <p>CPCB needs at least 3 pollutants from a station, one of them PM2.5 or PM10. No station here has that at the moment.</p>
                <Link className="button solid" href="/stations/">Check station health</Link>
              </div>
            ) : (
              <>
                <Aqi value={now.aqi} big />
                <AqiBar value={now.aqi} />
                <dl>
                  <div><dt>Main pollutant</dt><dd>{now.main}</dd></div>
                  <div><dt>Stations used</dt><dd>{now.used} of {now.total}</dd></div>
                  <div>
                    <dt>{daysKnown === 1 ? "Average today" : `Average of ${daysKnown} days`}</dt>
                    <dd>{mean} {category(mean).name}</dd>
                  </div>
                </dl>
              </>
            )}
          </Card>
          <Card title="Last 24 hours" note="AQI, by hour">
            {!now ? <Loading rows={1} height={300} /> : hoursKnown ? (
              <>
                <Chart kind="hours" points={now.hours} height={300} title={`${city}, AQI in the last 24 hours`} />
                {hoursKnown < 24 && <p className="note">Dots are readings. CPCB is read every 3 hours. OpenAQ fills the hours in between about half a day later, for the stations it covers.</p>}
              </>
            ) : <Empty title="No AQI in the last 24 hours">Too few pollutants had enough data.</Empty>}
          </Card>
          <Card title="Pollutants" note="Lowest to highest, then AQI score">
            {!now ? <Loading rows={7} /> : (
              <>
                <Pollutants rows={now.pollutants} />
                <p className="note">
                  All numbers are AQI scores, averaged over the city’s stations. The range covers every
                  station’s last 24 hours. At each station, the highest score sets the AQI.
                </p>
              </>
            )}
          </Card>
          <Card title="Last 30 days" note="Average AQI of each day">
            {!now ? <Loading rows={1} height={360} /> : daysKnown ? (
              <>
                <Chart kind="days" points={now.days} height={360} title={`${city}, daily average AQI`} />
                {daysKnown < 30 && <p className="note">Empty boxes are days without data. Records began on {fullDay(now.first)}.</p>}
                <Scale />
              </>
            ) : <Empty title="No AQI in the last 30 days" />}
          </Card>
        </div>
      )}
    </>
  );
}
