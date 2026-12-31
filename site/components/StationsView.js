"use client";

import { useState } from "react";
import { useData } from "@/lib/data";
import { day } from "@/lib/time";
import { Card, Empty, Failed, Loading, StaleNotice } from "./Parts";

const STEP = 10;
const LABELS = ["Reliable", "Watch", "Unreliable"];
const HOUR_KINDS = [
  { letter: "r", name: "Received" }, { letter: "m", name: "Missing" },
  { letter: "s", name: "Stuck" }, { letter: "j", name: "Jump" },
  { letter: "f", name: "Not read" },
];

// The feed is read about every 3 hours, so each square stands for 3 hours and shows
// the worst thing that happened in them.
const WORST_FIRST = ["m", "s", "j", "r", "f", "-"];
const inBlocks = (hours) => hours.match(/.{3}/g).map((block) => WORST_FIRST.find((letter) => block.includes(letter)));

function WeekGrid({ station, weekStart }) {
  const blocks = inBlocks(station.week);
  const count = (letter) => blocks.filter((item) => item === letter).length;
  const days = Array.from({ length: 7 }, (_, i) => ({
    name: day(new Date(weekStart).getTime() + i * 86400000), blocks: blocks.slice(i * 8, i * 8 + 8),
  }));
  const kinds = HOUR_KINDS.filter(({ letter }) => "rms".includes(letter) || count(letter));
  return (
    <>
      <div className="hours" role="img"
        aria-label={kinds.map(({ letter, name }) => `${name} ${count(letter)}`).join(", ")}>
        <span />{["12 am", "6 am", "12 pm", "6 pm"].map((time) => <small key={time}>{time}</small>)}
        {days.map(({ name, blocks }) => (
          <div key={name}><small>{name}</small>{blocks.map((letter, i) => <i key={i} className={`hour ${letter === "-" ? "none" : letter}`} />)}</div>
        ))}
      </div>
      <ul className="key">
        {kinds.map(({ letter, name }) => <li key={letter}><i className={`hour ${letter}`} />{name} {count(letter)}</li>)}
      </ul>
    </>
  );
}

export default function StationsView() {
  const { data, failed, retry } = useData(["stations.json"]);
  const all = data?.[0].stations;
  const [city, setCity] = useState("");
  const [shown, setShown] = useState(STEP);
  const [picked, setPicked] = useState(null);

  const stations = all?.filter((station) => !city || station.slug === city);
  const cities = all && [...new Map(all.map((station) => [station.slug, station.city]))].sort((a, b) => a[1].localeCompare(b[1]));
  const station = stations?.find((item) => item.id === picked) || stations?.[0];
  const scored = stations?.some((item) => item.score != null);
  const totals = [["Stations", stations?.length], ...LABELS.map((label) =>
    [label, scored ? stations.filter((item) => item.label === label).length : stations && "–"])];

  return (
    <>
      {data && <StaleNotice latest={data[0].latest} />}
      <div className="heading">
        <div>
          <h1>Station health</h1>
          <p>How complete and believable each station’s readings are, over 30 days</p>
        </div>
        <select aria-label="City" value={city} disabled={!all}
          onChange={(event) => { setCity(event.target.value); setShown(STEP); setPicked(null); }}>
          <option value="">All cities</option>
          {cities?.map(([slug, name]) => <option key={slug} value={slug}>{name}</option>)}
        </select>
      </div>
      {failed ? <Failed retry={retry} /> : (
        <>
          <dl className="totals">
            {totals.map(([name, value]) => <div key={name} className="card"><dt>{name}</dt><dd>{value ?? "…"}</dd></div>)}
          </dl>
          <div className="stations">
            <Card title="Reliability score" note={scored ? "Lowest first" : "Most problems first"}>
              {!stations ? <Loading rows={8} height={56} /> : (
                <>
                  {!scored && <p className="note">Scores appear once a station has 8 readings, about one day.</p>}
                  <ul className="scores">
                    {stations.slice(0, shown).map((item) => (
                      <li key={item.id}>
                        <button onClick={() => setPicked(item.id)} aria-pressed={item === station}>
                          <span className="place">
                            <b>{item.name}</b>
                            <small>
                              {item.missing} missing, {item.stuck} stuck{item.jump > 0 && `, ${item.jump} jumped`} of {item.expected} {item.expected === 1 ? "reading" : "readings"}
                            </small>
                            {item.far && <small>Far from nearby stations today</small>}
                          </span>
                          <span className="score"><b>{item.score ?? "–"}</b><small>{item.label}</small></span>
                          {item.score != null && <span className="bar"><i style={{ width: `${item.score}%` }} /></span>}
                        </button>
                      </li>
                    ))}
                  </ul>
                  {shown < stations.length && (
                    <button className="button" onClick={() => setShown(shown + STEP * 2)}>
                      Show more ({stations.length - shown} left)
                    </button>
                  )}
                </>
              )}
            </Card>
            <div className="stack side">
              <Card title={station ? station.name : "Last 7 days"} note="Last 7 days, 3 hours a square">
                {!stations ? <Loading rows={1} height={190} /> : station
                  ? <WeekGrid station={station} weekStart={data[0].weekStart} />
                  : <Empty title="Nothing to show" />}
              </Card>
              <Card title="How the score works" note="Our own rule">
                <div className="rules">
                  <strong>Score = good readings ÷ expected readings × 100</strong>
                  <p>We read the CPCB feed about every 3 hours. Missing: the feed came, but this station had no value.</p>
                  <p>Stuck: nothing changed for 6 hours or more, or the dust reading (PM) was flat for a whole day.</p>
                  <p>Jump: a value moved further than a long average can in that time.</p>
                  <p>Times when we could not read the feed are not counted.</p>
                  <p>Reliable 90 or more. Watch 75 to 89. Unreliable below 75.</p>
                  <p>“Far from nearby stations” is only a hint. It does not lower the score, because some places really are dirtier.</p>
                </div>
              </Card>
            </div>
          </div>
        </>
      )}
    </>
  );
}
