import { CATEGORIES, category } from "@/lib/aqi";

const level = (aqi) => CATEGORIES.indexOf(category(aqi));

// The head, with its nose tip at 0,0. The eyes get more tired as the air gets worse.
export function Face({ mood }) {
  const line = { stroke: "var(--eye)", strokeWidth: 3.4, strokeLinecap: "round", strokeLinejoin: "round", fill: "none" };
  return (
    <>
      {[-39, -24].map((x) => (
        <g key={x}><circle cx={x} cy="-20" r="7.5" fill="var(--fur)" /><circle cx={x} cy="-23" r="3.2" fill="var(--pink)" /></g>
      ))}
      <path d="M-30 -20C-14 -20 0 -8 0 2C0 12 -12 17 -30 17C-44 17 -50 8 -50 -2C-50 -13 -42 -20 -30 -20Z" fill="var(--fur)" />
      {mood < 2 && <circle cx="-17" cy="-4" r="3.4" fill="var(--eye)" />}
      {mood === 2 && <path d="M-22 -4h9" {...line} />}
      {mood === 3 && <><path d="M-23 -5l9 -3.5" {...line} /><circle cx="-17" cy="0" r="2.6" fill="var(--eye)" /></>}
      {mood > 3 && <path d="M-22 -8l8 4-8 4" {...line} />}
      <circle cx="-2" cy="1" r="4.4" fill="var(--pink)" />
    </>
  );
}

// A bar made of weasel. --f is its share of the scale, and the nose marks the value.
export function WeaselBar({ aqi }) {
  const mood = level(aqi);
  return (
    <span className="weasel" aria-hidden="true">
      <svg className="tail" viewBox="-46 0 56 60">
        <path d="M8 34C-12 36 -18 22 -34 22" /><path className="tip" d="M-28 22.4C-30 22 -32 22 -34 22" />
      </svg>
      <i className="leg l1" /><i className="leg l2" /><i className="leg l3" /><i className="leg l4" />
      <i className="body" />
      <svg className="face" viewBox="-56 -27 58 46"><Face mood={mood} /></svg>
      {mood >= 3 && <svg className="wheeze" viewBox="0 0 16 30"><path d="M2 8l9-5M4 16h11M2 24l9 5" /></svg>}
    </span>
  );
}

// The long weasel on a city page: 3.4 units of body for each AQI point, folded into rows.
const UNIT = 3.4, LEFT = 76, RIGHT = 300, FOLD = 46, ROW = 92;

function* pieces() {
  let y = 46, x = 50, right = true;
  while (true) {
    const end = right ? RIGHT : LEFT;
    yield { line: true, from: x, to: end, y, size: Math.abs(end - x) };
    yield { x: end, y: y + FOLD, right, size: Math.PI * FOLD };
    x = end; y += ROW; right = !right;
  }
}

// Walk along the folds. Returns the drawn path and the point and direction reached.
function walk(length) {
  let path = "M50 46", left = length;
  for (const piece of pieces()) {
    const part = Math.min(left, piece.size);
    let spot;
    if (piece.line) {
      const sign = piece.to > piece.from ? 1 : -1;
      spot = { x: piece.from + sign * part, y: piece.y, angle: sign > 0 ? 0 : 180 };
      path += `H${spot.x.toFixed(1)}`;
    } else {
      const turn = part / FOLD, sign = piece.right ? 1 : -1;
      spot = {
        x: piece.x + sign * FOLD * Math.sin(turn), y: piece.y - FOLD * Math.cos(turn),
        angle: piece.right ? turn * 180 / Math.PI : 180 - turn * 180 / Math.PI,
      };
      path += `A${FOLD} ${FOLD} 0 0 ${piece.right ? 1 : 0} ${spot.x.toFixed(1)} ${spot.y.toFixed(1)}`;
    }
    left -= part;
    if (left <= 0) return { path, ...spot };
  }
}

export function LongWeasel({ aqi }) {
  const length = Math.max(aqi * UNIT, 100);
  const nose = walk(length), neck = walk(length - 62);
  const marks = CATEGORIES.map((item) => item.to).filter((mark) => mark * UNIT < length - 95);
  const back = nose.angle > 90;
  const puffs = level(aqi) >= 3;
  return (
    <svg className="long-weasel" viewBox={`0 0 390 ${Math.ceil(nose.y) + 46}`} aria-hidden="true">
      <path className="tail" d="M50 46C30 46 34 20 14 22" /><path className="tail tip" d="M18 22L14 22" />
      <path className="body" d={neck.path} />
      {marks.map((mark) => {
        const { x, y } = walk(mark * UNIT);
        return <text key={mark} x={x} y={y + 5} textAnchor="middle">{mark}</text>;
      })}
      <g transform={`translate(${nose.x} ${nose.y}) rotate(${nose.angle}) scale(1.5 ${back ? -1.5 : 1.5}) translate(0 -2)`}>
        <Face mood={level(aqi)} />
        {puffs && <path className="wheeze" d="M8 -6l7 -4M10 1h9M8 8l7 4" />}
      </g>
    </svg>
  );
}
