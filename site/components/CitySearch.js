"use client";

import { useId, useState } from "react";
import { category } from "@/lib/aqi";
import Icon from "./Icon";

function findCities(cities, text) {
  const wanted = text.trim().toLowerCase();
  if (!wanted) return [];
  const starts = [], contains = [];
  for (const city of cities) {
    const name = city.city.toLowerCase();
    if (name.startsWith(wanted)) starts.push(city);
    else if (name.includes(wanted) || city.state.toLowerCase().startsWith(wanted)) contains.push(city);
  }
  return [...starts, ...contains].slice(0, 7);
}

export default function CitySearch({ cities, onPick, autoFocus = false, label = "Search a city" }) {
  const id = useId();
  const [text, setText] = useState("");
  const [active, setActive] = useState(0);
  const [open, setOpen] = useState(false);
  const found = findCities(cities, text);
  const showList = open && text.trim() !== "";

  const pick = (city) => { setText(""); setOpen(false); onPick(city); };
  const onKeyDown = (event) => {
    if (event.key === "Escape") setOpen(false);
    if (!showList || !found.length) return;
    if (event.key === "ArrowDown") { event.preventDefault(); setActive((active + 1) % found.length); }
    if (event.key === "ArrowUp") { event.preventDefault(); setActive((active + found.length - 1) % found.length); }
    if (event.key === "Enter") { event.preventDefault(); pick(found[active]); }
  };

  return (
    <div className="search" onBlur={(event) => !event.currentTarget.contains(event.relatedTarget) && setOpen(false)}>
      <Icon name="search" size={20} />
      <input
        type="text" role="combobox" aria-label={label} placeholder={label} autoComplete="off"
        autoFocus={autoFocus} value={text} disabled={!cities.length}
        aria-expanded={showList} aria-controls={`${id}-list`}
        aria-activedescendant={showList && found.length ? `${id}-${active}` : undefined}
        onChange={(event) => { setText(event.target.value); setActive(0); setOpen(true); }}
        onFocus={() => setOpen(true)} onKeyDown={onKeyDown}
      />
      {showList && (
        <ul role="listbox" id={`${id}-list`} aria-label="Cities">
          {found.map((city, i) => (
            <li key={city.slug} id={`${id}-${i}`} role="option" aria-selected={i === active}
              onMouseDown={(event) => { event.preventDefault(); pick(city); }} onMouseEnter={() => setActive(i)}>
              <span>{city.city}<small>{city.state}</small></span>
              <span>{city.aqi ?? ""} {category(city.aqi).name}</span>
            </li>
          ))}
          {!found.length && <li className="none">No city found. CPCB has no station there.</li>}
        </ul>
      )}
    </div>
  );
}
