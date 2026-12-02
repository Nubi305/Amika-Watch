// The hourly rules against AmikaCore's own answers (generated/core-cases.json, from CompanionWebExportTests.swift).
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { clockMinutes, hourStamp, hourlyDecision, inQuietHours, msToNextHour, spokenTime } from "../../src/core/hourly.ts";
import { PET_STATES, derivePetState, petLook } from "../../src/core/pet.ts";

const cases = JSON.parse(readFileSync(new URL("../../src/generated/core-cases.json", import.meta.url), "utf8")).cases;

test("spoken time, 12h and 24h, as TimeText.spoken", () => {
  assert.ok(cases.spoken_time.length >= 10);
  for (const c of cases.spoken_time) {
    assert.equal(spokenTime(c.hour, c.minute, "twelve"), c.twelve);
    assert.equal(spokenTime(c.hour, c.minute, "twentyFour"), c.twenty_four);
  }
});

test("quiet hours, the hourly line and whether she speaks, as QuietHours and HourlyPolicy", () => {
  assert.ok(cases.hourly.length > 200);
  let spoke = 0;
  for (const c of cases.hourly) {
    const what = `${JSON.stringify(c.settings)} at ${c.hour}:${c.minute}`;
    assert.equal(inQuietHours(c.settings, c.hour, c.minute), c.quiet, `quiet ${what}`);
    const decision = hourlyDecision(c.settings, c.hour, c.minute, c.summary, "twelve");
    assert.equal(decision.speak, c.speak, `speak ${what}`);
    assert.equal(decision.reason, c.reason, `reason ${what}`);
    assert.equal(decision.line, c.line, `line ${what}`);
    if (decision.speak) spoke += 1;
  }
  assert.ok(spoke > 50 && spoke < cases.hourly.length);
});

test("clock times parse as ClockTime", () => {
  assert.equal(clockMinutes("23:00"), 1380);
  assert.equal(clockMinutes("07:05"), 425);
  for (const bad of ["24:00", "7", "a:b", "07:60", "", null, 7, "1:2:3"]) assert.equal(clockMinutes(bad), null);
});

test("the next top of the hour and its stamp", () => {
  const now = new Date(2026, 11, 1, 14, 59, 30, 0);
  assert.equal(msToNextHour(now), 30_000);
  assert.equal(msToNextHour(new Date(2026, 11, 1, 15, 0, 0, 0)), 3_600_000);
  assert.match(hourStamp(new Date(2026, 11, 1, 15, 0, 2)), /^2026-12-01T15:00:00[+-]\d\d:\d\d$/);
});

test("every state has a look and a spoken label from AmikaCore", () => {
  for (const state of PET_STATES) {
    const look = petLook(state);
    assert.ok(look.label.startsWith("Amika"));
    assert.ok(look.eyes && look.mouth);
  }
  assert.equal(petLook("sleeping").eyes, "closed");
});

test("her state follows V15_DESIGN's precedence", () => {
  const base = { talk: "none" as const, approvals: 0, quietHours: false, outcome: null, now: 100_000 };
  assert.equal(derivePetState(base), "idle");
  assert.equal(derivePetState({ ...base, quietHours: true }), "sleeping");
  assert.equal(derivePetState({ ...base, approvals: 1, quietHours: true }), "waitingForYou");
  assert.equal(derivePetState({ ...base, talk: "talking", approvals: 1 }), "talking");
  assert.equal(derivePetState({ ...base, talk: "thinking" }), "thinking");
  assert.equal(derivePetState({ ...base, jobsRunning: 1 }), "working");
  assert.equal(derivePetState({ ...base, outcome: { success: true, at: 95_000 } }), "happy");
  assert.equal(derivePetState({ ...base, outcome: { success: false, at: 95_000 } }), "sad");
  assert.equal(derivePetState({ ...base, outcome: { success: true, at: 80_000 } }), "idle");
});
