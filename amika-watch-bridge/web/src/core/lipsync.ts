// Lip-sync: her mouth follows her voice. A TypeScript port of AmikaCore's LipSync.swift (LipSyncAnalyzer, MouthTrack).
// Her reply is 24 kHz mono PCM16; before it plays, the whole reply is analysed (10 ms hops: loudness gives how open,
// the MFCC match gives which vowel) and the face reads the track at the play position. Checked against the Swift
// goldens (web/parity/golden/lipsync.json) by tests/unit/parity.test.ts.
// Not ported: MouthTrack(timings:) (phoneme timings). No producer sends timings yet (docs/ALIVE.md "Not wired").
import type { AliveMouth, MouthShape } from "./alive.ts";
import { ANALYSIS_RATE, DEFAULT_PROFILE, FRAME_SAMPLES, type LipSyncProfile, mfcc, phonemeMouth, profileMatch } from "./ulipsync.ts";

export const VOICE_SAMPLE_RATE = 24_000;
export const HOP = 0.010;
const WINDOW = 0.030;
const GATE_DB = -45.0;
const FULL_DB = -14.0;
const ATTACK = 0.012;
const RELEASE = 0.050;
const VOWEL_VOTE = 5;

const HOP_SAMPLES = Math.trunc(ANALYSIS_RATE * HOP);
const WINDOW_SAMPLES = Math.trunc(ANALYSIS_RATE * WINDOW);
const HALF_FRAME = FRAME_SAMPLES / 2;
const LOOK_BEHIND = Math.max(0, HALF_FRAME - Math.trunc(WINDOW_SAMPLES / 2));

export const CLOSED_MOUTH: MouthShape = { mouth: "closed", open: 0 };

export function mouthShape(mouth: AliveMouth, open: number): MouthShape {
  return { mouth, open: Math.min(1, Math.max(0, open)) };
}

/** How wide each vowel opens the jaw at full loudness. */
export function maxOpen(mouth: AliveMouth): number {
  switch (mouth) {
    case "a": return 1;
    case "o": return 0.8;
    case "e": return 0.7;
    case "u": return 0.5;
    case "i": return 0.45;
    default: return 0.6;
  }
}

export interface MouthKeyframe { time: number; shape: MouthShape; levelDB: number }

/** Streaming analyser. Feed chunks in play order; it returns keyframes as soon as their window is complete. */
export class LipSyncAnalyzer {
  private buffer: number[] = [];
  private bufferStart = 0;
  private nextHopStart = 0;
  private evenSample: number | null = null;
  private envelope = 0;
  private vowel: AliveMouth = "a";
  private heardRecently: AliveMouth[] = [];
  private profile: LipSyncProfile;

  constructor(profile: LipSyncProfile = DEFAULT_PROFILE) {
    this.profile = profile;
  }

  append(samples: ArrayLike<number>): MouthKeyframe[] {
    // 24 kHz -> 12 kHz: average pairs, carrying an odd sample to the next chunk.
    for (let i = 0; i < samples.length; i++) {
      const v = samples[i]! / 32_768;
      if (this.evenSample !== null) {
        this.buffer.push((this.evenSample + v) / 2);
        this.evenSample = null;
      } else {
        this.evenSample = v;
      }
    }
    const out: MouthKeyframe[] = [];
    const w = WINDOW_SAMPLES;
    const half = HALF_FRAME;
    const halfWindow = Math.trunc(w / 2);
    while (this.nextHopStart + halfWindow + half <= this.bufferStart + this.buffer.length) {
      const from = this.nextHopStart - this.bufferStart;
      const centre = this.nextHopStart + halfWindow;
      const frameStart = centre - half;
      const frame = new Float64Array(2 * half);
      for (let k = Math.max(0, this.bufferStart - frameStart); k < 2 * half; k++) frame[k] = this.buffer[frameStart + k - this.bufferStart]!;
      out.push(this.analyse(from, w, frame, this.nextHopStart));
      this.nextHopStart += HOP_SAMPLES;
    }
    const keepFrom = this.nextHopStart - LOOK_BEHIND - this.bufferStart;
    if (keepFrom > 0) {
      this.buffer.splice(0, Math.min(keepFrom, this.buffer.length));
      this.bufferStart += keepFrom;
    }
    return out;
  }

  /** Ends the stream: the mouth closes after the last sound. */
  finish(): MouthKeyframe[] {
    const pad = Math.trunc(VOICE_SAMPLE_RATE * (WINDOW + RELEASE * 2)) + 2 * HALF_FRAME * 2;
    return this.append(new Int16Array(pad));
  }

  private analyse(from: number, count: number, frame: Float64Array, start: number): MouthKeyframe {
    const time = (start + count / 2) / ANALYSIS_RATE;
    let energy = 0;
    for (let i = from; i < from + count; i++) energy += this.buffer[i]! * this.buffer[i]!;
    const rms = Math.sqrt(energy / count);
    const db = 20 * Math.log10(Math.max(rms, 1e-9));

    const target = Math.min(1, Math.max(0, (db - GATE_DB) / (FULL_DB - GATE_DB)));
    const tau = target > this.envelope ? ATTACK : RELEASE;
    this.envelope += (target - this.envelope) * (1 - Math.exp(-HOP / tau));

    if (db > GATE_DB) {
      const phoneme = profileMatch(this.profile, mfcc(frame));
      if (phoneme !== null) {
        this.heardRecently.push(phonemeMouth(phoneme));
        if (this.heardRecently.length > VOWEL_VOTE) this.heardRecently.shift();
        const counts = new Map<AliveMouth, number>();
        for (const v of this.heardRecently) counts.set(v, (counts.get(v) ?? 0) + 1);
        let top = 0;
        for (const c of counts.values()) top = Math.max(top, c);
        // Keep the current vowel on a tie; else the most heard one (the latest of them).
        if ((counts.get(this.vowel) ?? 0) < top) {
          for (let i = this.heardRecently.length - 1; i >= 0; i--) {
            if (counts.get(this.heardRecently[i]!) === top) {
              this.vowel = this.heardRecently[i]!;
              break;
            }
          }
        }
      }
    }
    const open = this.envelope < 0.06 ? 0 : this.envelope * maxOpen(this.vowel);
    const shape = open === 0 || this.vowel === "closed" ? CLOSED_MOUTH : mouthShape(this.vowel, open);
    return { time, shape, levelDB: db };
  }
}

/** The analysed mouth for a whole reply, looked up by play time. */
export class MouthTrack {
  keyframes: MouthKeyframe[] = [];
  finished = false;
  private analyzer: LipSyncAnalyzer;

  constructor(profile: LipSyncProfile = DEFAULT_PROFILE) {
    this.analyzer = new LipSyncAnalyzer(profile);
  }

  /** Adds her next audio chunk (PCM16 samples at 24 kHz, in play order). */
  append(samples: ArrayLike<number>): void {
    for (const k of this.analyzer.append(samples)) this.keyframes.push(k);
  }

  finish(): void {
    if (this.finished) return;
    for (const k of this.analyzer.finish()) this.keyframes.push(k);
    this.finished = true;
  }

  /** The mouth at play position `t` seconds. Before the first keyframe or past the analysed audio: closed. */
  shape(t: number): MouthShape {
    const frames = this.keyframes;
    if (frames.length === 0) return CLOSED_MOUTH;
    const first = frames[0]!, last = frames[frames.length - 1]!;
    if (!(t >= first.time - HOP)) return CLOSED_MOUTH;
    if (t >= last.time) return t - last.time < HOP ? last.shape : CLOSED_MOUTH;
    let lo = 0, hi = frames.length - 1;
    while (lo < hi) {
      const mid = Math.trunc((lo + hi + 1) / 2);
      if (frames[mid]!.time <= t) lo = mid; else hi = mid - 1;
    }
    const a = frames[lo]!;
    if (!(lo + 1 < frames.length)) return a.shape;
    const b = frames[lo + 1]!;
    if (t < a.time) return a.shape;
    const k = (t - a.time) / (b.time - a.time);
    const open = a.shape.open + (b.shape.open - a.shape.open) * k;
    const mouth = k < 0.5 ? a.shape.mouth : b.shape.mouth;
    if (open <= 0.001) return CLOSED_MOUTH;
    return mouthShape(mouth === "closed" ? (k < 0.5 ? b.shape.mouth : a.shape.mouth) : mouth, open);
  }

  /** Seconds of audio analysed so far. */
  get duration(): number {
    return this.keyframes.length ? this.keyframes[this.keyframes.length - 1]!.time : 0;
  }
}

/** The whole reply at once. */
export function trackFor(samples: Int16Array, profile: LipSyncProfile = DEFAULT_PROFILE): MouthTrack {
  const track = new MouthTrack(profile);
  track.append(samples);
  track.finish();
  return track;
}
