// MFCC vowel matching: a TypeScript port of AmikaCore's ULipSync.swift, itself a port of uLipSync
// (https://github.com/hecomi/uLipSync, MIT, Copyright (c) 2021 hecomi; the license text is in THIRD_PARTY_NOTICES.md
// and docs/COMPANION_APP.md). Same steps and numbers as the Swift: pre-emphasis 0.97, Hamming window, peak
// normalisation, FFT magnitude, 30 mel channels, 10 log10, DCT-II, coefficients 1...12.
import type { AliveMouth } from "./alive.ts";

export const MFCC_COUNT = 12;
export const MEL_CHANNELS = 30;
export const FRAME_SAMPLES = 512;
export const ANALYSIS_RATE = 12_000;

const toMel = (hz: number): number => 1127 * Math.log(hz / 700 + 1);
const toHz = (mel: number): number => 700 * (Math.exp(mel / 1127) - 1);

class Plan {
  readonly size: number;
  readonly fftSize: number;
  private window: Float64Array;
  private bitReverse: Int32Array;
  private cosTable: Float64Array;
  private sinTable: Float64Array;
  private mel: { first: number; weights: Float64Array }[];
  private dct: Float64Array[];

  constructor(size: number, sampleRate: number) {
    this.size = size;
    let n = 1;
    while (n < size) n <<= 1;
    this.fftSize = n;
    this.window = new Float64Array(size);
    for (let i = 0; i < size; i++) this.window[i] = 0.54 - 0.46 * Math.cos(2 * Math.PI * i / (size - 1));
    let bits = 0;
    while (1 << bits < n) bits += 1;
    this.bitReverse = new Int32Array(n);
    for (let i = 0; i < n; i++) {
      let r = 0;
      for (let b = 0; b < bits; b++) if ((i & (1 << b)) !== 0) r |= 1 << (bits - 1 - b);
      this.bitReverse[i] = r;
    }
    this.cosTable = new Float64Array(n / 2);
    this.sinTable = new Float64Array(n / 2);
    for (let k = 0; k < n / 2; k++) {
      this.cosTable[k] = Math.cos(-2 * Math.PI * k / n);
      this.sinTable[k] = Math.sin(-2 * Math.PI * k / n);
    }
    const fMax = sampleRate / 2;
    const nMax = n / 2;
    const df = fMax / nMax;
    const dMel = toMel(fMax) / (MEL_CHANNELS + 1);
    this.mel = [];
    for (let c = 0; c < MEL_CHANNELS; c++) {
      const fBegin = toHz(dMel * c), fCenter = toHz(dMel * (c + 1)), fEnd = toHz(dMel * (c + 2));
      const iBegin = Math.ceil(fBegin / df);
      const iCenter = Math.round(fCenter / df);
      const iEnd = Math.min(Math.floor(fEnd / df), n - 1);
      if (!(iBegin + 1 <= iEnd)) {
        this.mel.push({ first: 0, weights: new Float64Array(0) });
        continue;
      }
      const weights = new Float64Array(iEnd - iBegin);
      for (let i = iBegin + 1; i <= iEnd; i++) {
        const f = df * i;
        const a = i < iCenter ? (f - fBegin) / (fCenter - fBegin) : (fEnd - f) / (fEnd - fCenter);
        weights[i - iBegin - 1] = a / ((fEnd - fBegin) * 0.5);
      }
      this.mel.push({ first: iBegin + 1, weights });
    }
    const a = Math.PI / MEL_CHANNELS;
    this.dct = [];
    for (let i = 1; i <= MFCC_COUNT; i++) {
      const row = new Float64Array(MEL_CHANNELS);
      for (let j = 0; j < MEL_CHANNELS; j++) row[j] = Math.cos((j + 0.5) * i * a);
      this.dct.push(row);
    }
  }

  mfcc(frame: ArrayLike<number>): number[] {
    const { size, fftSize } = this;
    const data = new Float64Array(size);
    data[0] = frame[0]! * this.window[0]!;
    let peak = Math.abs(data[0]!);
    for (let i = 1; i < size; i++) {
      const v = (frame[i]! - 0.97 * frame[i - 1]!) * this.window[i]!;
      data[i] = v;
      peak = Math.max(peak, Math.abs(v));
    }
    const scale = peak > 1e-9 ? 1 / peak : 1;
    const re = new Float64Array(fftSize), im = new Float64Array(fftSize);
    for (let i = 0; i < size; i++) re[this.bitReverse[i]!] = data[i]! * scale;
    for (let length = 2; length <= fftSize; length <<= 1) {
      const half = length / 2, step = fftSize / length;
      for (let start = 0; start < fftSize; start += length) {
        for (let k = 0; k < half; k++) {
          const wr = this.cosTable[k * step]!, wi = this.sinTable[k * step]!;
          const a = start + k, b = a + half;
          const tr = re[b]! * wr - im[b]! * wi;
          const ti = re[b]! * wi + im[b]! * wr;
          re[b] = re[a]! - tr;
          im[b] = im[a]! - ti;
          re[a] = re[a]! + tr;
          im[a] = im[a]! + ti;
        }
      }
    }
    const logMel = new Float64Array(MEL_CHANNELS);
    for (let c = 0; c < MEL_CHANNELS; c++) {
      const filter = this.mel[c]!;
      let sum = 0;
      for (let k = 0; k < filter.weights.length; k++) {
        const i = filter.first + k;
        sum += filter.weights[k]! * Math.sqrt(re[i]! * re[i]! + im[i]! * im[i]!);
      }
      logMel[c] = 10 * Math.log10(Math.max(sum, 1e-12));
    }
    return this.dct.map((row) => {
      let sum = 0;
      for (let j = 0; j < MEL_CHANNELS; j++) sum += row[j]! * logMel[j]!;
      return sum;
    });
  }
}

let defaultPlan: Plan | null = null;

/** The 12 MFCCs of one 512-sample frame at 12 kHz. */
export function mfcc(frame: ArrayLike<number>): number[] {
  if (frame.length < 2) return new Array<number>(MFCC_COUNT).fill(0);
  if (frame.length === FRAME_SAMPLES) {
    defaultPlan ??= new Plan(FRAME_SAMPLES, ANALYSIS_RATE);
    return defaultPlan.mfcc(frame);
  }
  return new Plan(frame.length, ANALYSIS_RATE).mfcc(frame);
}

export type LipPhoneme = "A" | "I" | "U" | "E" | "O" | "N";

export function phonemeMouth(p: LipPhoneme): AliveMouth {
  switch (p) {
    case "A": return "a";
    case "I": return "i";
    case "U": return "u";
    case "E": return "e";
    case "O": return "o";
    case "N": return "closed";
  }
}

export interface LipSyncProfile {
  name: string;
  entries: { phoneme: LipPhoneme; mfcc: number[] }[];
  means: number[] | null;
  standardDeviations: number[] | null;
}

/** Scores per entry (sum 1), in `entries` order: uLipSync's 10^-distance. */
export function profileScores(profile: LipSyncProfile, coefficients: number[]): number[] {
  const n = coefficients.length;
  const raw = profile.entries.map((entry) => {
    let d = 0;
    for (let k = 0; k < n; k++) {
      const m = profile.means ? profile.means[k]! : 0, s = profile.standardDeviations ? profile.standardDeviations[k]! : 1;
      const x = (coefficients[k]! - m) / s, y = (entry.mfcc[k]! - m) / s;
      d += (x - y) * (x - y);
    }
    return Math.pow(10, -Math.sqrt(d / n));
  });
  let sum = 0;
  for (const r of raw) sum += r;
  return raw.map((r) => (sum > 0 ? r / sum : 0));
}

export function profileMatch(profile: LipSyncProfile, coefficients: number[]): LipPhoneme | null {
  const s = profileScores(profile, coefficients);
  if (s.length === 0) return null;
  let best = 0;
  for (let i = 1; i < s.length; i++) if (s[best]! < s[i]!) best = i;
  return profile.entries[best]!.phoneme;
}

/** AmikaCore's LipSyncProfile.default ("synthetic-vowels-1"): calibrated on synthesised vowels, not her voice. The
 * parity test checks these numbers against the Swift profile in the golden file. */
export const DEFAULT_PROFILE: LipSyncProfile = {
  name: "synthetic-vowels-1",
  entries: [
    { phoneme: "A", mfcc: [117.0813, -63.6581, -57.5599, -23.5850, -12.0100, -17.8346, -17.5842, -8.4944, -16.5380, -20.5734, -8.8370, -9.2541] },
    { phoneme: "I", mfcc: [70.2838, 24.0003, -4.8852, -34.3322, -30.6846, -26.8105, -25.5439, -13.9970, -14.4850, -13.3894, -9.2028, -10.8755] },
    { phoneme: "U", mfcc: [81.2342, 7.7647, -20.1194, -27.9991, -36.5579, -33.9546, -17.4997, -7.9085, -11.2687, -11.9848, -6.8181, -8.3033] },
    { phoneme: "E", mfcc: [96.6611, -14.2679, -17.3059, -57.5437, -44.8208, -7.3502, -11.3965, -3.2155, 0.2364, -14.6327, -17.6447, -15.0870] },
    { phoneme: "O", mfcc: [113.8408, -3.2646, -57.1715, -54.2760, -25.7070, -9.4216, -6.6378, -6.8987, -6.0557, -8.3804, -12.8903, -16.2931] },
  ],
  means: [95.8202, -9.8851, -31.4084, -39.5472, -29.9561, -19.0743, -15.7324, -8.1028, -9.6222, -13.7921, -11.0786, -11.9626],
  standardDeviations: [35.6965, 34.1791, 25.4833, 17.6514, 13.7543, 14.5771, 11.3040, 10.3289, 10.7742, 10.3457, 10.4383, 9.3838],
};
