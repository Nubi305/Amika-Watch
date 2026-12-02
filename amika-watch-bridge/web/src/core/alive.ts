// A TypeScript port of AmikaCore's AliveDirector (AmikaCore/Sources/AmikaCore/AliveDirector.swift, D-27): she blinks at
// natural intervals, breathes, sways, looks up while thinking and at you while listening, changes emotion smoothly.
// Line for line the same arithmetic as the Swift, so the same seed and clock give the same frames: tests/unit/
// parity.test.ts replays the Swift goldens (web/parity/golden/alive.json) through this file.
import { type PetState, petLook } from "./pet.ts";

export type AliveEyes = "open" | "half" | "closed" | "happyClosed" | "surprised" | "lookUp";
export type AliveMouth = "closed" | "a" | "i" | "u" | "e" | "o" | "smile" | "frown";
export type AliveBrows = "none" | "worried" | "focused";

export interface MouthShape { mouth: AliveMouth; open: number }

export interface AliveConditions { reduceMotion: boolean; luminanceReduced: boolean; lowPower: boolean }
export const NO_CONDITIONS: AliveConditions = { reduceMotion: false, luminanceReduced: false, lowPower: false };

export interface AliveFrame {
  state: PetState;
  /** The state being left while `transition` < 1; null once settled. */
  fromState: PetState | null;
  transition: number;
  eyes: AliveEyes;
  /** 0 = closed, 1 = fully open. */
  eyeOpenness: number;
  /** -1...1 each way (x right, y down); (0, 0) = at you. */
  gazeX: number;
  gazeY: number;
  mouth: AliveMouth;
  mouthOpen: number;
  brows: AliveBrows;
  blush: boolean;
  /** Breathing scale, 1.0 ... 1.03. */
  scale: number;
  swayDegrees: number;
  /** Vertical offset per 100 units of face. */
  bobY: number;
  /** True when nothing moves: the player can stop its timeline. */
  still: boolean;
}

const MASK = (1n << 64n) - 1n;

/** SplitMix64, as AliveRandom. 64-bit integer arithmetic needs BigInt here. */
export class AliveRandom {
  private state: bigint;

  constructor(seed: bigint) {
    this.state = seed & MASK;
  }

  next(): bigint {
    this.state = (this.state + 0x9e3779b97f4a7c15n) & MASK;
    let z = this.state;
    z = ((z ^ (z >> 30n)) * 0xbf58476d1ce4e5b9n) & MASK;
    z = ((z ^ (z >> 27n)) * 0x94d049bb133111ebn) & MASK;
    return z ^ (z >> 31n);
  }

  /** Uniform in [0, 1). */
  unit(): number {
    return Number(this.next() >> 11n) / 9007199254740992;
  }

  uniform(low: number, high: number): number {
    return low + this.unit() * (high - low);
  }
}

const INTERVAL_LOW = 2, INTERVAL_HIGH = 6;
const DOUBLE_CHANCE = 1.0 / 6;
const DOUBLE_GAP = 0.12;
const CLOSING = 0.06, CLOSED = 0.05, OPENING = 0.09;
export const BLINK_DURATION = CLOSING + CLOSED + OPENING;
/** Beyond this many seconds past the plan, the schedule jumps forward instead of planning every missed blink. */
const CATCH_UP = 30;

export class BlinkSchedule {
  private random: AliveRandom;
  starts: number[] = [];
  private horizon: number;

  constructor(seed: bigint, start: number) {
    this.random = new AliveRandom(seed);
    this.horizon = start;
    this.plan(start + 1);
  }

  private plan(t: number): void {
    while (this.horizon <= t + INTERVAL_HIGH) {
      const u = this.random.unit();
      const gap = INTERVAL_LOW + (u * u * 0.6 + u * 0.4) * (INTERVAL_HIGH - INTERVAL_LOW);
      this.horizon += gap;
      this.starts.push(this.horizon);
      if (this.random.unit() < DOUBLE_CHANCE) {
        const second = this.horizon + BLINK_DURATION + DOUBLE_GAP;
        this.starts.push(second);
        this.horizon = second;
      }
    }
  }

  /** Eye openness 0...1 from blinking alone at time `t` (1 = not blinking). Time only moves forward. */
  openness(t: number): number {
    if (t - this.horizon > CATCH_UP) {
      this.starts = [];
      this.horizon = t;
    }
    this.plan(t);
    const keep = this.starts.findIndex((s) => s + BLINK_DURATION >= t - 10);
    if (keep > 0) this.starts.splice(0, keep);
    for (const start of this.starts) {
      if (t >= start && t < start + BLINK_DURATION) {
        const d = t - start;
        if (d < CLOSING) return 1 - d / CLOSING;
        if (d < CLOSING + CLOSED) return 0;
        return (d - CLOSING - CLOSED) / OPENING;
      }
    }
    return 1;
  }

  blinks(from: number, to: number): number[] {
    this.plan(to);
    return this.starts.filter((s) => s >= from && s < to);
  }
}

export class GazeSchedule {
  private random: AliveRandom;
  private nextAt: number;
  private target = { x: 0, y: 0 };
  private previous = { x: 0, y: 0 };
  private movedAt: number;

  constructor(seed: bigint, start: number) {
    this.random = new AliveRandom(seed ^ 0xa11cen);
    this.nextAt = start + 1.5;
    this.movedAt = start - 1;
  }

  /** Idle gaze at `t`. A saccade takes 80 ms; between them the eyes hold still. */
  idle(t: number): { x: number; y: number } {
    if (t - this.nextAt > CATCH_UP) this.nextAt = t;
    while (t >= this.nextAt) {
      this.previous = this.target;
      if (this.random.unit() < 0.5) {
        this.target = { x: 0, y: 0 };
      } else {
        const x = this.random.uniform(-0.45, 0.45);
        const y = this.random.uniform(-0.2, 0.25);
        this.target = { x, y };
      }
      this.movedAt = this.nextAt;
      this.nextAt += this.random.uniform(1.5, 4);
    }
    const k = Math.min(1, Math.max(0, (t - this.movedAt) / 0.08));
    return { x: this.previous.x + (this.target.x - this.previous.x) * k, y: this.previous.y + (this.target.y - this.previous.y) * k };
  }
}

export const TRANSITION_TIME = 0.25;
export const BREATH_PERIOD = 4;
export const BREATH_AMPLITUDE = 0.03;
export const SWAY_AMPLITUDE = 1.2;

export function eyesClosedFor(state: PetState): boolean {
  const eyes = petLook(state).eyes;
  return eyes === "closed" || eyes === "happyArcs";
}

export function baseEyes(state: PetState): AliveEyes {
  switch (petLook(state).eyes) {
    case "closed": return "closed";
    case "happyArcs": return "happyClosed";
    case "lookUp": return "lookUp";
    case "wide": return "surprised";
    default: return "open";
  }
}

export function baseMouth(state: PetState): AliveMouth {
  switch (petLook(state).mouth) {
    case "smile": case "bigSmile": return "smile";
    case "frown": return "frown";
    case "flat": return "closed";
    case "small": return "o";
    case "open": return "a";
  }
}

export function browsFor(state: PetState): AliveBrows {
  switch (petLook(state).eyes) {
    case "focused": return "focused";
    case "droopy": return "worried";
    default: return "none";
  }
}

/** The calm still of a state: no blink, no sway, no breath. Talking shows a half-open "a". */
export function stillFrame(state: PetState): AliveFrame {
  const talking = state === "talking";
  const mouth = baseMouth(state);
  return {
    state, fromState: null, transition: 1, eyes: baseEyes(state), eyeOpenness: eyesClosedFor(state) ? 0 : 1, gazeX: 0,
    gazeY: state === "thinking" ? -0.6 : 0, mouth: talking ? "a" : mouth, mouthOpen: talking ? 0.4 : mouth === "o" ? 0.25 : 0,
    brows: browsFor(state), blush: petLook(state).blush, scale: 1, swayDegrees: 0, bobY: 0, still: true,
  };
}

/** The look being left during an emotion change, with this frame's motion, for the cross-fade; null once settled. */
export function outgoingFrame(frame: AliveFrame): AliveFrame | null {
  if (frame.fromState === null || !(frame.transition < 1)) return null;
  const old = stillFrame(frame.fromState);
  old.transition = frame.transition;
  old.still = frame.still;
  old.scale = frame.scale;
  old.swayDegrees = frame.swayDegrees;
  old.bobY = frame.bobY;
  old.gazeX = frame.gazeX;
  old.gazeY = frame.gazeY;
  if (!eyesClosedFor(frame.fromState)) {
    old.eyes = frame.eyes;
    old.eyeOpenness = frame.eyeOpenness;
  }
  return old;
}

export function incomingOpacity(frame: AliveFrame): number {
  return outgoingFrame(frame) === null ? 1 : frame.transition;
}

export function randomSeed(): bigint {
  const words = new Uint32Array(2);
  globalThis.crypto.getRandomValues(words);
  return (BigInt(words[0]!) << 32n) | BigInt(words[1]!);
}

/** Drives one Amika on one screen. */
export class AliveDirector {
  private blinks: BlinkSchedule;
  private gaze: GazeSchedule;
  private current: PetState | null = null;
  private previous: PetState | null = null;
  private changedAt = -Infinity;
  private swayPhase: number;

  constructor(seed: bigint, start: number) {
    this.blinks = new BlinkSchedule(seed, start);
    this.gaze = new GazeSchedule(seed, start);
    const r = new AliveRandom(seed ^ 0x5a5an);
    this.swayPhase = r.uniform(0, 2 * Math.PI);
  }

  /** The frame at time `t` (seconds, any monotonic clock). `speech` is the lip-sync mouth for her voice right now,
   * null when no audio is playing (talking without audio gets a gentle generated flap). */
  frame(t: number, state: PetState, speech: MouthShape | null = null, conditions: AliveConditions = NO_CONDITIONS): AliveFrame {
    if (state !== this.current) {
      this.previous = this.current;
      this.current = state;
      this.changedAt = t;
    }
    const calm = conditions.reduceMotion || conditions.luminanceReduced || conditions.lowPower;
    if (calm || state === "sleeping") {
      const still = stillFrame(state);
      if (speech !== null && state === "talking" && !conditions.reduceMotion && !conditions.luminanceReduced) {
        still.mouth = speech.mouth;
        still.mouthOpen = speech.open;
        still.still = false;
      }
      return still;
    }

    const progress = Math.min(1, Math.max(0, (t - this.changedAt) / TRANSITION_TIME));
    const frame = stillFrame(state);
    frame.still = false;
    frame.fromState = progress < 1 ? this.previous : null;
    frame.transition = progress;

    const breath = (1 - Math.cos(2 * Math.PI * t / BREATH_PERIOD)) / 2;
    frame.scale = 1 + BREATH_AMPLITUDE * breath;
    frame.bobY = -0.6 * breath;
    if (state === "waitingForYou" || state === "happy") {
      frame.bobY += -Math.abs(Math.sin(t * Math.PI * (state === "happy" ? 2 : 1))) * 4;
    }
    frame.swayDegrees = SWAY_AMPLITUDE * (0.7 * Math.sin(2 * Math.PI * t / 7.3 + this.swayPhase) + 0.3 * Math.sin(2 * Math.PI * t / 3.1));

    switch (state) {
      case "thinking":
        frame.gazeX = 0.35 * Math.sin(2 * Math.PI * t / 5);
        frame.gazeY = -0.7;
        break;
      case "listening": case "listeningForWakeWord": case "talking": case "waitingForYou":
        frame.gazeX = 0;
        frame.gazeY = 0;
        break;
      default: {
        const g = this.gaze.idle(t);
        frame.gazeX = g.x;
        frame.gazeY = g.y;
      }
    }

    const blink = this.blinks.openness(t);
    if (!eyesClosedFor(state) && progress >= 0.5) {
      frame.eyeOpenness = blink;
      if (blink <= 0.05) frame.eyes = "closed";
      else if (blink < 0.7) frame.eyes = "half";
    }

    if (speech !== null) {
      frame.mouth = speech.mouth;
      frame.mouthOpen = speech.open;
    } else if (state === "talking") {
      const flap = (1 - Math.cos(2 * Math.PI * t / 0.3)) / 2;
      frame.mouth = flap > 0.5 ? "a" : "closed";
      frame.mouthOpen = 0.15 + 0.6 * flap;
    }
    return frame;
  }
}

/** Seconds between redraws, or null when the player can pause. */
export function frameInterval(state: PetState, speaking: boolean, conditions: AliveConditions): number | null {
  if (conditions.reduceMotion || conditions.luminanceReduced) return null;
  if (conditions.lowPower) return speaking ? 1.0 / 15 : null;
  if (state === "sleeping") return null;
  return speaking || state === "talking" ? 1.0 / 30 : 1.0 / 20;
}
