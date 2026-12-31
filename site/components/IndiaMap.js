import Link from "next/link";
import { category } from "@/lib/aqi";
import map from "@/lib/map.json";

// Only large, well spread cities get a label, so labels do not cover each other.
// side: where the label sits next to its dot. small: also shown on phones.
// phoneRight: on phones the label moves to the right, where there is space.
const CITIES = {
  srinagar: { side: "right", small: true }, delhi: { side: "right", small: true },
  jaipur: { side: "left" }, lucknow: { side: "below" }, patna: { side: "right" },
  shillong: { side: "above", small: true }, aizawl: { side: "right" },
  kolkata: { side: "below", small: true }, ahmedabad: { side: "left", small: true, phoneRight: true },
  bhopal: { side: "below" }, mumbai: { side: "left", small: true, phoneRight: true },
  hyderabad: { side: "right" }, bengaluru: { side: "above" },
  chennai: { side: "right", small: true }, mysuru: { side: "left" },
  thiruvananthapuram: { side: "left", small: true, phoneRight: true },
};

const x = (longitude) => (longitude * map.lon[0] + map.lon[1]) / map.width * 100;
const y = (latitude) => (latitude * map.lat[0] + map.lat[1]) / map.height * 100;

export default function IndiaMap({ cities }) {
  return (
    <div className="map">
      <svg viewBox={`0 0 ${map.width} ${map.height}`} role="img" aria-label="Map of India">
        <path className="land" d={map.land} />
        {map.islands.map(([cx, cy]) => <circle key={cx} className="land" cx={cx} cy={cy} r="4" />)}
        <path className="borders" d={map.borders} />
      </svg>
      {cities.filter((city) => CITIES[city.slug] && city.lat).map((city) => {
        const { side, small, phoneRight } = CITIES[city.slug];
        const { name, token } = category(city.aqi);
        return (
          <Link key={city.slug} href={`/city/${city.slug}/`} className={`pin ${side} ${small ? "" : "wide-only"} ${phoneRight ? "phone-right" : ""}`}
            style={{ left: `${x(city.lon)}%`, top: `${y(city.lat)}%`, "--level": `var(--aqi-${token})` }}>
            <i />
            <span><small>{city.city}</small><b>{city.aqi ?? ""} {name}</b></span>
          </Link>
        );
      })}
    </div>
  );
}
