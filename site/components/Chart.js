"use client";

import { BarChart, LineChart } from "echarts/charts";
import { GridComponent, TooltipComponent } from "echarts/components";
import { init, use } from "echarts/core";
import { SVGRenderer } from "echarts/renderers";
import { useEffect, useRef } from "react";
import { category } from "@/lib/aqi";
import { clock, day } from "@/lib/time";

use([BarChart, LineChart, GridComponent, TooltipComponent, SVGRenderer]);

const label = (aqi) => (aqi == null ? "No reading" : `${aqi} ${category(aqi).name}`);

function baseOptions(color, names, height) {
  const text = { color: color("text-soft"), fontFamily: "inherit", fontSize: 12 };
  return {
    animation: false,
    textStyle: { fontFamily: "Poppins, sans-serif" },
    grid: { left: 34, right: 6, top: 26, bottom: 24 },
    tooltip: {
      trigger: "axis", backgroundColor: color("card"), borderColor: color("text-soft"),
      textStyle: { color: color("text"), fontSize: 13 }, extraCssText: "box-shadow:none;border-radius:4px",
      axisPointer: { type: "line", lineStyle: { color: color("text-soft"), type: "solid" } },
      formatter: ([point]) => `${names[point.dataIndex].long}<br><b>${label(names[point.dataIndex].aqi)}</b>`,
    },
    xAxis: {
      type: "category", data: names.map((name) => name.short), axisTick: { show: false },
      axisLine: { lineStyle: { color: color("text-soft") } },
      axisLabel: {
        ...text, interval: (i) => i === 0 || i === names.length - 1 || i === Math.floor(names.length / 2),
        alignMinLabel: "left", alignMaxLabel: "right",
      },
    },
    yAxis: {
      type: "value", min: 0, max: 500, interval: height < 200 ? 200 : 100,
      axisLabel: { ...text, margin: 8 }, splitLine: { lineStyle: { color: color("line") } },
    },
  };
}

function dayOptions(color, points, height) {
  const names = points.map(([date, aqi]) => ({ aqi, short: day(date), long: day(date) }));
  const last = points.length - 1;
  return {
    ...baseOptions(color, names, height),
    series: [{
      type: "bar", barCategoryGap: "20%", barMaxWidth: 24,
      data: points.map(([, aqi], i) => aqi == null
        // a small empty box marks a day without data
        ? { value: 9, itemStyle: { color: "transparent", borderColor: color("aqi-no-data"), borderWidth: 1 } }
        : {
          value: aqi, itemStyle: { color: color(`aqi-${category(aqi).token}`), borderRadius: [3, 3, 0, 0] },
          label: { show: i === last, position: "top", align: "right", offset: [8, 0], formatter: label(aqi),
            color: color("text"), fontWeight: 600, fontSize: 12 },
        }),
    }],
  };
}

// Readings come about every 3 hours. Join them with a line when they are at most 4 hours
// apart, and leave a real hole when more is missing.
function joinShortGaps(values) {
  const joined = [...values];
  for (let i = 0; i < values.length; i++) {
    if (values[i] == null) continue;
    let next = i + 1;
    while (next < values.length && values[next] == null) next += 1;
    if (next === values.length || next - i > 4) continue;
    for (let k = i + 1; k < next; k++) joined[k] = values[i] + (values[next] - values[i]) * (k - i) / (next - i);
  }
  return joined;
}

function hourOptions(color, points, height) {
  const joined = joinShortGaps(points.map(([, aqi]) => aqi));
  const names = points.map(([time, aqi]) => ({ aqi, short: clock(time), long: `${day(time)}, ${clock(time)}` }));
  let last = points.length - 1;
  while (last > 0 && points[last][1] == null) last -= 1;
  return {
    ...baseOptions(color, names, height),
    series: [{
      type: "line", symbol: "circle", lineStyle: { width: 2, color: color("action") }, connectNulls: false,
      data: points.map(([, aqi], i) => ({
        value: joined[i] ?? "-", symbolSize: aqi == null ? 0 : i === last ? 11 : 5,
        itemStyle: { color: color(i === last ? `aqi-${category(aqi).token}` : "action"), opacity: 1 },
        label: { show: i === last && aqi != null, position: "top", align: "right", offset: [6, 0],
          formatter: label(aqi), color: color("text"), fontWeight: 600, fontSize: 12 },
      })),
    }],
  };
}

export default function Chart({ kind, points, height = 240, title }) {
  const box = useRef(null);

  useEffect(() => {
    const chart = init(box.current, null, { renderer: "svg" });
    const draw = () => {
      const style = getComputedStyle(document.documentElement);
      const color = (name) => style.getPropertyValue(`--${name}`).trim();
      chart.setOption((kind === "days" ? dayOptions : hourOptions)(color, points, height), true);
    };
    draw();
    const resize = new ResizeObserver(() => chart.resize());
    resize.observe(box.current);
    const theme = new MutationObserver(draw); // redraw when light or dark changes
    theme.observe(document.documentElement, { attributeFilter: ["data-theme"] });
    return () => { resize.disconnect(); theme.disconnect(); chart.dispose(); };
  }, [kind, points, height]);

  return (
    <figure>
      <div ref={box} style={{ height }} aria-hidden="true" />
      <div className="hidden"><table>
        <caption>{title}</caption>
        <tbody>
          {points.map(([time, aqi]) => (
            <tr key={time}><th scope="row">{kind === "days" ? day(time) : `${day(time)}, ${clock(time)}`}</th><td>{label(aqi)}</td></tr>
          ))}
        </tbody>
      </table></div>
    </figure>
  );
}
