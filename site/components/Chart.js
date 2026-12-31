"use client";

import { CustomChart } from "echarts/charts";
import { GridComponent, TooltipComponent } from "echarts/components";
import { init, use } from "echarts/core";
import { SVGRenderer } from "echarts/renderers";
import { useEffect, useRef } from "react";
import { category } from "@/lib/aqi";
import { clock, day } from "@/lib/time";

use([CustomChart, GridComponent, TooltipComponent, SVGRenderer]);

const label = (aqi) => (aqi == null ? "No reading" : `${aqi} ${category(aqi).name}`);

function baseOptions(color, names, height) {
  const text = { color: color("text-soft"), fontFamily: "inherit", fontSize: 13 };
  return {
    animation: false,
    textStyle: { fontFamily: "'Fredoka Variable', sans-serif" },
    grid: { left: 34, right: 10, top: 34, bottom: 24 },
    tooltip: {
      trigger: "axis", backgroundColor: color("card"), borderColor: color("text-soft"),
      textStyle: { color: color("text"), fontSize: 13 }, extraCssText: "box-shadow:none;border-radius:12px",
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

// One standing weasel per reading: a round-topped bar with two ears and two eyes.
function weasel(x, top, bottom, width, fur, ink) {
  const half = width / 2, circle = (cx, cy, r, fill) => ({ type: "circle", shape: { cx, cy, r }, style: { fill } });
  const children = [{
    type: "rect", shape: { x: x - half, y: top, width, height: Math.max(bottom - top, width), r: [half, half, 0, 0] }, style: { fill: fur },
  }];
  if (width >= 5) for (const side of [-1, 1]) children.push(circle(x + side * width * 0.3, top + width * 0.1, width * 0.2, fur));
  if (width >= 8) for (const side of [-1, 1]) children.push(circle(x + side * width * 0.17, top + width * 0.6, width * 0.08, ink));
  return { type: "group", children };
}

function options(color, kind, points, height) {
  const names = points.map(([time, aqi]) => (kind === "days"
    ? { aqi, short: day(time), long: day(time) }
    : { aqi, short: clock(time), long: `${day(time)}, ${clock(time)}` }));
  let last = points.length - 1;
  while (last > 0 && points[last][1] == null) last -= 1;
  // With gaps between readings there is room for wider weasels, but they must not overlap.
  const known = points.flatMap(([, aqi], i) => (aqi == null ? [] : [i]));
  const gap = kind === "hours" ? Math.min(3, ...known.slice(1).map((i, n) => i - known[n])) : 1;
  return {
    ...baseOptions(color, names, height),
    series: [{
      type: "custom", data: points.map(([, aqi], i) => [i, aqi ?? 0]), encode: { x: 0, y: 1 }, clip: false,
      renderItem: (_, api) => {
        const i = api.value(0), aqi = points[i][1];
        const [x, top] = api.coord([i, aqi ?? 0]), bottom = api.coord([i, 0])[1], slot = api.size([1, 0])[0];
        if (aqi == null) {
          return kind === "days" ? { type: "rect", shape: { x: x - slot * 0.3, y: bottom - 5, width: slot * 0.6, height: 2 }, style: { fill: color("text-soft") } } : null;
        }
        const width = Math.min(slot * gap * 0.82, 24);
        const group = weasel(x, top, bottom, width, color(i === last ? "pink" : "fur"), color("eye"));
        if (i === last) {
          group.children.push({ type: "text", style: {
            text: label(aqi), x: x + (i > points.length / 2 ? width / 2 : -width / 2), y: top - 8, align: i > points.length / 2 ? "right" : "left",
            verticalAlign: "bottom", fill: color("text"), font: "600 14px 'Fredoka Variable', sans-serif",
          } });
        }
        return group;
      },
    }],
  };
}

export default function Chart({ kind, points, height = 240, title }) {
  const box = useRef(null);

  useEffect(() => {
    const chart = init(box.current, null, { renderer: "svg" });
    const draw = () => {
      const style = getComputedStyle(box.current);
      const color = (name) => style.getPropertyValue(`--${name}`).trim();
      chart.setOption(options(color, kind, points, height), true);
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
