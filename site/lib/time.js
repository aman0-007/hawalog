// Data times are in UTC. People in India read them in IST.
// The feed is read every 3 hours, so 9 hours means that about two runs were missed.
export const STALE_AFTER_HOURS = 9;

const format = (options) => {
  const formatter = new Intl.DateTimeFormat("en-IN", { timeZone: "Asia/Kolkata", ...options });
  return (value) => formatter.format(new Date(value));
};

export const day = format({ day: "numeric", month: "short" });
export const fullDay = format({ day: "numeric", month: "short", year: "numeric" });
export const clock = format({ hour: "numeric", hour12: true });
const exact = format({ hour: "numeric", minute: "2-digit", hour12: true });

export const moment = (value) => `${fullDay(value)}, ${exact(value)} IST`;

export function age(value) {
  const hours = Math.floor((Date.now() - new Date(value)) / 3600000);
  if (hours < 48) return { hours, text: `${hours} hours` };
  return { hours, text: `${Math.floor(hours / 24)} days` };
}
