"use client";

import { useEffect, useState } from "react";
import { average, category } from "@/lib/aqi";
import { useData } from "@/lib/data";
import { fullDay, moment } from "@/lib/time";
import Chart from "./Chart";
import CitySearch from "./CitySearch";
import Icon from "./Icon";
import { Aqi, Card, Failed, Loading, StaleNotice, Weasels } from "./Parts";

const MIN = 2, MAX = 4;
const USUAL = ["delhi", "mumbai", "bengaluru"];

// The chosen cities live in the address, so a comparison can be shared as a link.
function readChoice(known) {
  const asked = (new URLSearchParams(window.location.search).get("cities") || "").split(",");
  const chosen = [...new Set(asked)].filter((slug) => known.has(slug)).slice(0, MAX);
  for (const slug of [...USUAL, ...known]) {
    if (chosen.length >= (chosen.length && asked[0] ? MIN : USUAL.length)) break;
    if (known.has(slug) && !chosen.includes(slug)) chosen.push(slug);
  }
  return chosen;
}

export default function CompareView() {
  const home = useData(["home.json"]);
  const list = home.data?.[0].cities;
  const [chosen, setChosen] = useState([]);
  const [adding, setAdding] = useState(false);

  useEffect(() => {
    if (list) setChosen(readChoice(new Set(list.map((city) => city.slug))));
  }, [list]);

  const choose = (slugs) => {
    setChosen(slugs);
    setAdding(false);
    window.history.replaceState(null, "", `?cities=${slugs.join(",")}`);
  };

  const detail = useData(chosen.map((slug) => `city/${slug}.json`));
  const cities = chosen.length ? detail.data : null;
  const latest = home.data?.[0].latest;
  const failed = home.failed || detail.failed;

  return (
    <>
      {latest && <StaleNotice latest={latest} />}
      <div className="heading">
        <div>
          <h1>Compare cities</h1>
          <p>{latest ? `24-hour AQI at ${moment(latest)}` : failed ? "No update to show" : "Loading readings…"}</p>
        </div>
      </div>
      <div className="chosen">
        {chosen.map((slug) => {
          const name = list.find((city) => city.slug === slug).city;
          return chosen.length > MIN ? (
            <button key={slug} className="button" onClick={() => choose(chosen.filter((item) => item !== slug))} aria-label={`Remove ${name}`}>
              {name}<Icon name="close" size={18} />
            </button>
          ) : <span key={slug} className="button">{name}</span>;
        })}
        {list && chosen.length < MAX && !adding && (
          <button className="button" onClick={() => setAdding(true)}><Icon name="plus" size={18} />Add city</button>
        )}
        {adding && (
          <CitySearch autoFocus label="Add a city" cities={list.filter((city) => !chosen.includes(city.slug))}
            onPick={(city) => choose([...chosen, city.slug])} />
        )}
        {list && (
          <span className="note">
            {chosen.length} of {MAX} cities.{chosen.length === MAX && " Remove one to add another."}{chosen.length === MIN && " Keep at least 2."}
          </span>
        )}
      </div>
      {failed ? <Failed retry={() => { home.retry(); detail.retry(); }} /> : (
        <div className="compare">
          <section className="full" aria-label="AQI now, cleanest air first">
            {!cities ? <Loading rows={3} /> : (
              <>
                <Weasels cities={cities.filter((city) => city.aqi != null).sort((a, b) => a.aqi - b.aqi)} />
                {cities.filter((city) => city.aqi == null).map((city) => <p key={city.slug}>{city.city} has no AQI right now.</p>)}
              </>
            )}
          </section>
          <Card title="Pollutants" note="AQI score" className="full">
            {!cities ? <Loading rows={7} /> : (
              <div className="table" tabIndex={0} role="region" aria-label="Pollutant scores by city">
                <table>
                  <thead><tr><td />{cities.map((city) => <th key={city.slug} scope="col">{city.city}</th>)}</tr></thead>
                  <tbody>
                    {cities[0].pollutants.map(([name], i) => (
                      <tr key={name}>
                        <th scope="row">{name}</th>
                        {cities.map((city) => <td key={city.slug}><Aqi value={city.pollutants[i][1]} /></td>)}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>
          <Card title="Last 30 days" note="Average AQI of each day" className="night full">
            {!cities ? <Loading rows={1} height={220} /> : (
              <>
                <div className="trends">
                  {cities.map((city) => {
                    const mean = average(city.days.map(([, aqi]) => aqi));
                    return (
                      <div key={city.slug}>
                        <h3>{city.city} <span className="note">Average {mean ?? ""} {category(mean).name}</span></h3>
                        <Chart kind="days" points={city.days} height={220} title={`${city.city}, daily average AQI`} />
                      </div>
                    );
                  })}
                </div>
                <p className="note">
                  Every chart uses the same 0 to 500 scale. A dash means a day without data. Records began on {fullDay(cities[0].first)}.
                </p>
              </>
            )}
          </Card>
        </div>
      )}
    </>
  );
}
