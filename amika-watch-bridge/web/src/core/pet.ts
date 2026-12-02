// Amika's states and how each looks: read from AmikaCore's export (generated/core.json), never retyped here.
import core from "../generated/core.json" with { type: "json" };

export const PET_STATES = ["idle", "listening", "thinking", "talking", "working", "waitingForYou", "happy", "sad", "sleeping",
  "listeningForWakeWord"] as const;
export type PetState = (typeof PET_STATES)[number];

export type PetEyes = "open" | "closed" | "focused" | "lookUp" | "happyArcs" | "droopy" | "wide";
export type PetMouth = "smile" | "flat" | "open" | "bigSmile" | "frown" | "small";
export type PetExtra = "none" | "zzz" | "gear" | "raisedHand" | "sparkle" | "earGlow" | "dots" | "soundWaves" | "softGlow";

export interface PetLook {
  eyes: PetEyes;
  mouth: PetMouth;
  extra: PetExtra;
  blush: boolean;
  headTilt: number;
  /** What a screen reader says for her ("Amika is listening"). */
  label: string;
}

interface CoreState { eyes: string; mouth: string; extra: string; blush: boolean; head_tilt: number; label: string }

const table = core.pet_states as Record<string, CoreState>;

export function petLook(state: PetState): PetLook {
  const row = table[state];
  if (!row) throw new Error(`unknown pet state ${state}`);
  return { eyes: row.eyes as PetEyes, mouth: row.mouth as PetMouth, extra: row.extra as PetExtra, blush: row.blush,
    headTilt: row.head_tilt, label: row.label };
}

export function isPetState(value: string): value is PetState {
  return (PET_STATES as readonly string[]).includes(value);
}

export const petPalette = core.pet_palette;
export const coreTexts = core;

/** PetState.derive (AmikaCore Pet.swift, V15_DESIGN section 8): waitingForYou > talking > listening > thinking >
 * working > the last outcome (10 s) > sleeping (quiet hours) > idle. */
export function derivePetState(input: { talk: "none" | "listening" | "thinking" | "talking"; approvals: number; jobsRunning?: number;
  jobsNeedYou?: number; quietHours: boolean; outcome?: { success: boolean; at: number } | null; now: number }): PetState {
  if (input.approvals > 0 || (input.jobsNeedYou ?? 0) > 0) {
    // While a turn is under way she is with you: the raised hand comes back when it ends.
    if (input.talk === "none") return "waitingForYou";
  }
  if (input.talk !== "none") return input.talk;
  if ((input.jobsRunning ?? 0) > 0) return "working";
  const o = input.outcome;
  if (o && input.now - o.at >= 0 && input.now - o.at < core.outcome_window_s * 1000) return o.success ? "happy" : "sad";
  if (input.quietHours) return "sleeping";
  return "idle";
}
