import { readFileSync } from "node:fs";
import CityView from "@/components/CityView";

// One plain HTML page is written for every city in the data.
const cities = () => JSON.parse(readFileSync("public/data/home.json", "utf8")).cities;

export const dynamicParams = false;
export const generateStaticParams = () => cities().map(({ slug }) => ({ slug }));

export async function generateMetadata({ params }) {
  const { slug } = await params;
  const { city, state } = cities().find((item) => item.slug === slug);
  return { title: `${city} AQI`, description: `Current AQI, pollutants and trends for ${city}, ${state}.` };
}

export default async function CityPage({ params }) {
  const { slug } = await params;
  const { city, state } = cities().find((item) => item.slug === slug);
  return <CityView slug={slug} city={city} state={state} />;
}
