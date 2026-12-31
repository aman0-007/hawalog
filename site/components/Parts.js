"use client";

import Link from "next/link";
import { CATEGORIES, category } from "@/lib/aqi";
import { STALE_AFTER_HOURS, age, moment } from "@/lib/time";
import Icon from "./Icon";
import { WeaselBar } from "./Weasel";

export function Card({ title, note, className = "", children }) {
  return (
    <section className={`card ${className}`}>
      <header><h2>{title}</h2>{note && <span className="note">{note}</span>}</header>
      {children}
    </section>
  );
}

// An AQI is never shown by colour alone: the number and the label come with it.
export function Aqi({ value, big = false }) {
  const { name, token } = category(value);
  return (
    <span className={big ? "aqi big" : "aqi"} style={{ "--level": `var(--aqi-${token})` }}>
      <b>{value ?? "–"}</b> <span><i />{name}</span>
    </span>
  );
}

export function Scale({ withNoData = false }) {
  return (
    <ul className="scale" aria-label="AQI scale">
      {CATEGORIES.map(({ name, token, from, to }) => (
        <li key={name} style={{ "--level": `var(--aqi-${token})` }}>{name} {from}–{to}</li>
      ))}
      {withNoData && <li style={{ "--level": "var(--aqi-no-data)" }}>No data</li>}
    </ul>
  );
}

export function StaleNotice({ latest }) {
  const { hours, text } = age(latest);
  if (hours < STALE_AFTER_HOURS) return null;
  return (
    <div className="stale" role="status">
      <Icon name="clock" />
      <div>
        <strong>These readings are {text} old</strong>
        <p>Last update: {moment(latest)}. Newer data has not arrived yet.</p>
      </div>
    </div>
  );
}

// Weasels as bars: the longer the weasel, the worse the air.
export function Weasels({ cities }) {
  const highest = Math.max(...cities.map((city) => city.aqi));
  const max = [300, 400].find((top) => highest <= top) || 500;
  return (
    <div className="weasels">
      <ul className="axis" aria-hidden="true">
        {CATEGORIES.filter(({ to }) => to <= max).map(({ name, from, to }) => (
          <li key={name} style={{ left: `${Math.max(from - 1, 0) / max * 100}%`, width: `${(to - Math.max(from - 1, 0)) / max * 100}%` }}>
            <b>{name}</b><small>{from} to {to}</small>
          </li>
        ))}
      </ul>
      <ul>
        {cities.map((city) => (
          <li key={city.slug} style={{ "--f": city.aqi / max }}>
            <Link href={`/city/${city.slug}/`}>
              <b className="name">{city.city}</b>
              <span className="track"><WeaselBar aqi={city.aqi} /></span>
              <Aqi value={city.aqi} />
            </Link>
          </li>
        ))}
      </ul>
    </div>
  );
}

export function Loading({ rows = 5, height = 48 }) {
  return (
    <div className="loading" aria-hidden="true">
      {Array.from({ length: rows }, (_, i) => <span key={i} style={{ height }} />)}
    </div>
  );
}

export function Empty({ title, children }) {
  return <div className="empty"><strong>{title}</strong>{children && <p>{children}</p>}</div>;
}

export function Failed({ retry }) {
  return (
    <div className="card empty" role="alert">
      <strong>The data did not load</strong>
      <p>Check your connection, then try again.</p>
      <button className="button solid" onClick={retry}>Try again</button>
    </div>
  );
}

export function CityRows({ cities, ranked = true }) {
  return (
    <ol className="rows">
      {cities.map((city, i) => (
        <li key={city.slug}>
          <Link href={`/city/${city.slug}/`}>
            <span className="rank">{ranked && city.aqi != null ? i + 1 : "–"}</span>
            <span className="place"><b>{city.city}</b><small>{city.state}</small></span>
            <Aqi value={city.aqi} />
          </Link>
        </li>
      ))}
    </ol>
  );
}
