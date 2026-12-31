// CPCB's six AQI categories, plus one for "no data".
export const CATEGORIES = [
  { name: "Good", token: "good", from: 0, to: 50 },
  { name: "Satisfactory", token: "satisfactory", from: 51, to: 100 },
  { name: "Moderate", token: "moderate", from: 101, to: 200 },
  { name: "Poor", token: "poor", from: 201, to: 300 },
  { name: "Very poor", token: "very-poor", from: 301, to: 400 },
  { name: "Severe", token: "severe", from: 401, to: 500 },
];

const NO_DATA = { name: "No data", token: "no-data" };

export function category(aqi) {
  if (aqi == null) return NO_DATA;
  return CATEGORIES.find((item) => aqi <= item.to) || CATEGORIES[5];
}

export function average(values) {
  const known = values.filter((value) => value != null);
  if (!known.length) return null;
  return Math.round(known.reduce((sum, value) => sum + value, 0) / known.length);
}
