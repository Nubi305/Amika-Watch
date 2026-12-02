// The hourly line and when she may speak it: a port of the parts of AmikaCore's TimeText, QuietHours and HourlyPolicy
// that a page on the PC needs. Checked against AmikaCore's own answers (generated/core-cases.json, written by
// CompanionWebExportTests.swift) in tests/unit/hourly.test.ts.

export type HourClock = "twelve" | "twentyFour";

const two = (n: number): string => (n < 10 ? `0${n}` : `${n}`);

/** "3pm", "3:15pm", "12am" in 12h; "15:00" in 24h (spec 16.7). */
export function spokenTime(hour: number, minute: number, clock: HourClock): string {
  if (clock === "twentyFour") return `${two(hour)}:${two(minute)}`;
  const h12 = hour % 12 === 0 ? 12 : hour % 12;
  const suffix = hour < 12 ? "am" : "pm";
  return minute === 0 ? `${h12}${suffix}` : `${h12}:${two(minute)}${suffix}`;
}

/** The browser's 12h/24h preference. */
export function preferredClock(locale?: string): HourClock {
  try {
    const cycle = new Intl.DateTimeFormat(locale, { hour: "numeric" }).resolvedOptions().hourCycle;
    return cycle === "h23" || cycle === "h24" ? "twentyFour" : "twelve";
  } catch {
    return "twelve";
  }
}

/** The Bridge's GET /settings, the keys this page reads. */
export interface BridgeSettings {
  quiet_hours_enabled?: boolean;
  quiet_start?: string;
  quiet_end?: string;
  hourly_enabled?: boolean;
  hourly_digest_enabled?: boolean;
  voice_enabled?: boolean;
  haptics_only?: boolean;
  [key: string]: unknown;
}

/** "23:00" -> minutes since midnight; null for anything else (as ClockTime.init?). */
export function clockMinutes(text: unknown): number | null {
  if (typeof text !== "string") return null;
  const parts = text.split(":").filter((p) => p.length > 0);
  if (parts.length !== 2 || !parts.every((p) => /^[+-]?[0-9]+$/.test(p))) return null;
  const h = Number(parts[0]), m = Number(parts[1]);
  if (!(h >= 0 && h <= 23 && m >= 0 && m <= 59)) return null;
  return h * 60 + m;
}

const flag = (value: unknown, fallback: boolean): boolean => (typeof value === "boolean" ? value : fallback);

/** True inside [start, end); wraps past midnight; start == end means none. Defaults 23:00-07:00, on. */
export function inQuietHours(settings: BridgeSettings, hour: number, minute: number): boolean {
  if (!flag(settings.quiet_hours_enabled, true)) return false;
  const start = clockMinutes(settings.quiet_start) ?? 23 * 60;
  const end = clockMinutes(settings.quiet_end) ?? 7 * 60;
  if (start === end) return false;
  const now = hour * 60 + minute;
  return start < end ? start <= now && now < end : now >= start || now < end;
}

export interface HourlyDecision { speak: boolean; reason: string; line: string }

/** HourlyPolicy.decide for a PC: no Focus, theater mode, water lock, workout or VoiceOver signals exist here. The line
 * is always shown; `speak` says whether her voice may play. */
export function hourlyDecision(settings: BridgeSettings, hour: number, minute: number, digestSummary: string,
  clock: HourClock): HourlyDecision {
  const time = flag(settings.hourly_enabled, true), digest = flag(settings.hourly_digest_enabled, true);
  const parts: string[] = [];
  if (time) parts.push(`It's ${spokenTime(hour, minute, clock)}.`);
  if (digest && digestSummary) parts.push(digestSummary);
  const line = parts.join(" ");
  const silent = (reason: string): HourlyDecision => ({ speak: false, reason, line });
  if (!time && !digest) return silent("hourly off");
  if (inQuietHours(settings, hour, minute)) return silent("quiet hours");
  if (flag(settings.haptics_only, false)) return silent("haptics only");
  if (!flag(settings.voice_enabled, true)) return silent("voice off");
  return { speak: true, reason: "", line };
}

/** Milliseconds from `now` to the next top of the hour. */
export function msToNextHour(now: Date): number {
  const next = new Date(now.getTime());
  next.setMinutes(0, 0, 0);
  next.setHours(next.getHours() + 1);
  return next.getTime() - now.getTime();
}

/** The hour a moment belongs to, as local ISO with offset ("2026-12-01T15:00:00-05:00"), for POST /hourly/clip. */
export function hourStamp(now: Date): string {
  const offset = -now.getTimezoneOffset();
  const sign = offset >= 0 ? "+" : "-";
  const abs = Math.abs(offset);
  return `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}T${two(now.getHours())}:00:00${sign}${two(Math.trunc(abs / 60))}:${two(abs % 60)}`;
}
