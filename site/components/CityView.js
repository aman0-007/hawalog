"use client";

import Link from "next/link";
import { average, category } from "@/lib/aqi";
import { useData } from "@/lib/data";
import { fullDay, moment } from "@/lib/time";
import Chart from "./Chart";
import Icon from "./Icon";
import { Aqi, Card, Empty, Failed, Loading, StaleNotice } from "./Parts";
import { LongWeasel } from "./Weasel";

function Pollutants({ rows }) {
  return (
    <ul className="pollutants">
      {rows.map(([name, score, low, high]) => (
        <li key={name}>
          <span className="place">
            <b>{name}</b><small>{name === "CO" || name === "O3" ? "8" : "24"}-hour average</small>
          </span>
          <Aqi value={score} />
          <span className="meter" aria-hidden="true"><i style={{ width: `${(score ?? 0) / 5}%` }} /></span>
          <small className="range">{low == null || high == null ? "" : `Stations: ${low} to ${high}`}</small>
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
          <section className="now" aria-label="Current AQI">
            {!now ? <Loading rows={4} /> : now.aqi == null ? (
              <div className="no-aqi">
                <strong>No AQI right now</strong>
                <p>CPCB needs at least 3 pollutants from a station, one of them PM2.5 or PM10. No station here has that at the moment.</p>
                <Link className="button solid" href="/stations/">Check station health</Link>
              </div>
            ) : (
              <>
                <LongWeasel aqi={now.aqi} />
                <div>
                  <Aqi value={now.aqi} big />
                  <dl>
                    <div><dt>Main pollutant</dt><dd>{now.main}</dd></div>
                    <div><dt>Stations used</dt><dd>{now.used} of {now.total}</dd></div>
                    <div>
                      <dt>{daysKnown === 1 ? "Average today" : `Average of ${daysKnown} days`}</dt>
                      <dd>{mean} {category(mean).name}</dd>
                    </div>
                  </dl>
                </div>
              </>
            )}
          </section>
          <Card title="Last 24 hours" note="Taller means worse air" className="night">
            {!now ? <Loading rows={1} height={300} /> : hoursKnown ? (
              <>
                <Chart kind="hours" points={now.hours} height={300} title={`${city}, AQI in the last 24 hours`} />
                {hoursKnown < 24 && <p className="note">Each weasel is one reading. CPCB is read every 3 hours. OpenAQ fills the hours in between about half a day later, for the stations it covers.</p>}
              </>
            ) : <Empty title="No AQI in the last 24 hours">Too few pollutants had enough data.</Empty>}
          </Card>
          <Card title="Pollutants" note="AQI score of each" className="scores-card">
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
          <Card title="Last 30 days" note="Average AQI of each day" className="night">
            {!now ? <Loading rows={1} height={360} /> : daysKnown ? (
              <>
                <Chart kind="days" points={now.days} height={360} title={`${city}, daily average AQI`} />
                {daysKnown < 30 && <p className="note">A dash means a day without data. Records began on {fullDay(now.first)}.</p>}
              </>
            ) : <Empty title="No AQI in the last 30 days" />}
          </Card>
        </div>
      )}
    </>
  );
}
