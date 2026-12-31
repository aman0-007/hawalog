"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import CitySearch from "@/components/CitySearch";
import IndiaMap from "@/components/IndiaMap";
import { Card, CityRows, Empty, Failed, Loading, Scale, StaleNotice } from "@/components/Parts";
import { useData } from "@/lib/data";
import { moment } from "@/lib/time";

export default function Home() {
  const router = useRouter();
  const { data, failed, retry } = useData(["home.json"]);
  const home = data?.[0];
  const cities = home?.cities ?? [];
  const ranked = cities.filter((city) => city.aqi != null).sort((a, b) => b.aqi - a.aqi);
  const lists = [
    { title: "Worst cities", note: "Highest AQI first", cities: ranked.slice(0, 5) },
    { title: "Best cities", note: "Lowest AQI first", cities: ranked.slice(-5).reverse() },
  ];

  return (
    <>
      {home && <StaleNotice latest={home.latest} />}
      <div className="heading">
        <div>
          <h1>Air quality in India</h1>
          <p>{home ? `24-hour AQI at ${moment(home.latest)}` : failed ? "No update to show" : "Loading readings…"}</p>
        </div>
        <CitySearch cities={cities} onPick={(city) => router.push(`/city/${city.slug}/`)} />
      </div>
      {failed ? <Failed retry={retry} /> : (
        <div className="home">
          <Card title="City map" note={home && `${ranked.length} cities have an AQI`}>
            <div className="map-area">
              <IndiaMap cities={cities} />
              {home && !ranked.length && (
                <div className="over-map">
                  <strong>No readings to show</strong>
                  <p>CPCB sent no usable data for this hour, and OpenAQ had none to fill the gap.</p>
                  <Link className="button solid" href="/stations/">Check station health</Link>
                </div>
              )}
            </div>
            <Scale withNoData />
          </Card>
          <div className="stack">
            {lists.map((list) => (
              <Card key={list.title} title={list.title} note={list.note}>
                {!home ? <Loading /> : ranked.length ? <CityRows cities={list.cities} /> : <Empty title="No cities to rank yet" />}
              </Card>
            ))}
          </div>
        </div>
      )}
    </>
  );
}
