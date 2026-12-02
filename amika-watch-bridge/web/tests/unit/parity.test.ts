// The TypeScript port against the Swift implementation: every seed, time and audio sample in web/parity/golden/
// (written by AliveGoldenTests.swift from AmikaCore) replayed through src/core. A number may differ only by floating
// point noise (cos, sin, log and exp are not bit-identical between Swift's libm and V8).
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { AliveDirector, type AliveFrame, AliveRandom, BlinkSchedule, frameInterval, incomingOpacity, outgoingFrame, stillFrame,
  BREATH_AMPLITUDE, BREATH_PERIOD, SWAY_AMPLITUDE, TRANSITION_TIME } from "../../src/core/alive.ts";
import { type PetState } from "../../src/core/pet.ts";
import { MouthTrack, maxOpen, trackFor } from "../../src/core/lipsync.ts";
import { DEFAULT_PROFILE, mfcc, phonemeMouth, profileMatch, profileScores } from "../../src/core/ulipsync.ts";
import { base64ToInt16 } from "../../src/audio/pcm.ts";

const TOLERANCE = 1e-9;
const golden = (name: string) => JSON.parse(readFileSync(new URL(`../../parity/golden/${name}`, import.meta.url), "utf8"));
const alive = golden("alive.json");
const lipsync = golden("lipsync.json");

function close(actual: number, expected: number, what: string, tolerance = TOLERANCE): void {
  assert.ok(Math.abs(actual - expected) <= tolerance, `${what}: got ${actual}, Swift says ${expected}`);
}

function row(frame: AliveFrame): unknown[] {
  return [frame.state, frame.fromState, frame.transition, frame.eyes, frame.eyeOpenness, frame.gazeX, frame.gazeY, frame.mouth,
    frame.mouthOpen, frame.brows, frame.blush, frame.scale, frame.swayDegrees, frame.bobY, frame.still, incomingOpacity(frame)];
}

function sameRow(actual: unknown[], expected: unknown[], what: string): void {
  const fields: string[] = alive.frame_fields;
  assert.equal(actual.length, fields.length);
  fields.forEach((field, i) => {
    const a = actual[i], e = expected[i];
    if (typeof e === "number") close(a as number, e, `${what} ${field}`);
    else assert.equal(a, e, `${what} ${field}`);
  });
}

test("the golden files come from a recorded AmikaCore commit", () => {
  const source = readFileSync(new URL("../../parity/golden/SOURCE", import.meta.url), "utf8");
  assert.match(source, /^commit=[0-9a-f]{40}$/m);
});

test("AliveRandom is SplitMix64, bit for bit", () => {
  for (const item of alive.random) {
    const r = new AliveRandom(BigInt(item.seed));
    for (const expected of item.next) assert.equal(r.next().toString(), expected);
    for (const expected of item.unit) assert.equal(r.unit(), expected);
    for (const expected of item.uniform) close(r.uniform(-0.45, 0.45), expected, "uniform", 1e-15);
  }
});

test("blinks are planned at the same times", () => {
  for (const item of alive.blinks) {
    const schedule = new BlinkSchedule(BigInt(item.seed), 0);
    const starts = schedule.blinks(0, 120);
    assert.equal(starts.length, item.starts.length);
    starts.forEach((s, i) => close(s, item.starts[i], `blink ${i} of seed ${item.seed}`));
    assert.ok(starts.length > 20 && starts.length < 70, "2 to 6 s apart");
  }
});

test("the director's constants", () => {
  assert.equal(TRANSITION_TIME, alive.constants.transition_time);
  assert.equal(BREATH_PERIOD, alive.constants.breath_period);
  assert.equal(BREATH_AMPLITUDE, alive.constants.breath_amplitude);
  assert.equal(SWAY_AMPLITUDE, alive.constants.sway_amplitude);
});

for (const scenario of alive.scenarios) {
  test(`AliveDirector frames: ${scenario.name} (${scenario.steps.length} frames)`, () => {
    const director = new AliveDirector(BigInt(scenario.seed), scenario.start);
    for (const [t, state, speech, conditions, expected, expectedOutgoing] of scenario.steps) {
      const frame = director.frame(t, state as PetState, speech ? { mouth: speech[0], open: speech[1] } : null,
        { reduceMotion: conditions[0], luminanceReduced: conditions[1], lowPower: conditions[2] });
      sameRow(row(frame), expected, `${scenario.name} t=${t}`);
      const outgoing = outgoingFrame(frame);
      if (expectedOutgoing === null) assert.equal(outgoing, null, `outgoing at t=${t}`);
      else {
        assert.ok(outgoing, `outgoing at t=${t}`);
        // The outgoing look's own incoming opacity is 1 (it has no fromState).
        sameRow(row(outgoing), expectedOutgoing, `${scenario.name} outgoing t=${t}`);
      }
    }
  });
}

test("the stills of every state", () => {
  for (const expected of alive.stills) sameRow(row(stillFrame(expected[0] as PetState)), expected, `still ${expected[0]}`);
});

test("frame intervals: paused when still, 30 fps while she speaks", () => {
  for (const item of alive.frame_intervals) {
    const actual = frameInterval(item.state, item.speaking, { reduceMotion: item.reduce_motion,
      luminanceReduced: item.luminance_reduced, lowPower: item.low_power });
    if (item.interval === null) assert.equal(actual, null);
    else close(actual as number, item.interval, "interval");
  }
});

test("the default lip-sync profile is AmikaCore's", () => {
  assert.equal(DEFAULT_PROFILE.name, lipsync.profile.name);
  assert.deepEqual(DEFAULT_PROFILE.entries.map((e) => [e.phoneme, phonemeMouth(e.phoneme), e.mfcc]),
    lipsync.profile.entries.map((e: { phoneme: string; mouth: string; mfcc: number[] }) => [e.phoneme, e.mouth, e.mfcc]));
  assert.deepEqual(DEFAULT_PROFILE.means, lipsync.profile.means);
  assert.deepEqual(DEFAULT_PROFILE.standardDeviations, lipsync.profile.standard_deviations);
  for (const [mouth, open] of Object.entries(lipsync.vowel_opening)) assert.equal(maxOpen(mouth as never), open);
});

test("MFCCs and vowel scores match uLipSync's port in Swift", () => {
  const samples = base64ToInt16(lipsync.pcm16_base64);
  const down: number[] = [];
  for (let k = 0; k + 1 < samples.length; k += 2) down.push((samples[k]! / 32768 + samples[k + 1]! / 32768) / 2);
  assert.ok(lipsync.mfcc.length >= 5);
  for (const item of lipsync.mfcc) {
    const coefficients = mfcc(down.slice(item.start, item.start + 512));
    coefficients.forEach((c, i) => close(c, item.mfcc[i], `mfcc ${i} at ${item.start}`, 1e-7));
    profileScores(DEFAULT_PROFILE, coefficients).forEach((s, i) => close(s, item.scores[i], `score ${i}`, 1e-9));
    assert.equal(profileMatch(DEFAULT_PROFILE, coefficients), item.match);
  }
});

function sameTrack(track: MouthTrack): void {
  assert.equal(track.keyframes.length, lipsync.keyframes.length);
  track.keyframes.forEach((k, i) => {
    const e = lipsync.keyframes[i];
    close(k.time, e.time, `keyframe ${i} time`);
    assert.equal(k.shape.mouth, e.mouth, `keyframe ${i} mouth at ${e.time}s`);
    close(k.shape.open, e.open, `keyframe ${i} open`, 1e-8);
    close(k.levelDB, e.level_db, `keyframe ${i} level`, 1e-7);
  });
}

test("the mouth track of a spoken reply matches Swift, keyframe for keyframe", () => {
  const samples = base64ToInt16(lipsync.pcm16_base64);
  assert.equal(lipsync.sample_rate, 24000);
  const whole = trackFor(samples);
  sameTrack(whole);
  close(whole.duration, lipsync.duration, "duration");
  // All five vowels are heard, and the mouth shuts in the gaps.
  const heard = new Set(whole.keyframes.map((k) => k.shape.mouth));
  for (const vowel of ["a", "i", "u", "e", "o", "closed"]) assert.ok(heard.has(vowel as never), `heard ${vowel}`);
  for (const item of lipsync.lookups) {
    const shape = whole.shape(item.t);
    assert.equal(shape.mouth, item.mouth, `lookup at ${item.t}`);
    close(shape.open, item.open, `lookup open at ${item.t}`, 1e-8);
  }
});

test("streaming in odd-sized chunks gives the same track", () => {
  const samples = base64ToInt16(lipsync.pcm16_base64);
  const track = new MouthTrack();
  for (let i = 0; i < samples.length; i += lipsync.chunk_samples) track.append(samples.subarray(i, i + lipsync.chunk_samples));
  track.finish();
  track.finish();
  sameTrack(track);
});
