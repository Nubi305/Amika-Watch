#!/usr/bin/env python3
"""The moves no clip gives us well, made by hand: a wave, and three ways of standing that she drifts between
(docs/briefs/motion-clips.md).

A key pose says where her hips, feet, hands and head go; the arms and legs are solved from that on whatever body is in
use (motion_import.use_body), the elbow as the hinge it is and the feet on the floor. Between key poses every part of
her eases on its own delay: hips, then back, then arms, then hands and head.

    author.py standin.vrm formulas.json OUT
        standin.vrm     tools/her3d's made-up stand-in, never her (D-009)
        formulas.json   today's motion, to compare with: springcheck --dump-motion
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field, replace
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
from figure import Figure  # noqa: E402
from pose_sheet import at_rest, page, turns_at  # noqa: E402
from motion_import import B, BONES, FPS, REST, Clip, from_angles, from_matrix, joints_at, q_act, q_inv, q_mul, q_slerp, seated  # noqa: E402

SIGN = {"left": 1.0, "right": -1.0}
NONE = np.array([0, 0, 0, 1.0])
#: How far her arms drop towards her sides on the way from one stance to the next, 0-1.
LOOSE = 0.3
#: How long one hand waits for the other on the way into and out of her clasped hands, seconds.
PATIENCE = 0.6
#: How long after her hips each part sets off, seconds.
LAG = {"spine": 0.05, "chest": 0.1, "upperChest": 0.12, "neck": 0.2, "head": 0.24, "Shoulder": 0.12, "UpperArm": 0.14,
       "LowerArm": 0.2, "Hand": 0.28}


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def part(bone):
    return bone[4:] if bone.startswith("left") else bone[5:] if bone.startswith("right") else bone


# MARK: solving a pose

def arm(rot, hips, side, wrist, fingers, palm, elbow):
    """`rot` with one arm solved: the wrist at `wrist`, the hand pointing along `fingers` with its palm facing `palm`, the
    elbow out towards `elbow` (all in model space, one row a frame or one for all). The elbow only bends as a hinge, and
    the forearm carries the twist the hand needs."""
    rot = rot.copy()
    pos, turn = joints_at(rot, hips)
    n, sign = len(rot), SIGN[side]
    wrist, fingers, palm, elbow = (np.broadcast_to(np.asarray(v, float), (n, 3)) for v in (wrist, fingers, palm, elbow))
    up, low, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
    a, b = np.linalg.norm(REST[low] - REST[up]), np.linalg.norm(REST[hand] - REST[low])
    line = wrist - pos[up]
    d = np.clip(np.linalg.norm(line, axis=-1), 0.09, (a + b) * 0.998)
    aim = unit(line)
    out = unit(elbow - aim * np.sum(elbow * aim, -1, keepdims=True))
    c = np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1)
    upper = aim * c[:, None] + out * np.sqrt(1 - c ** 2)[:, None]
    fore = unit(pos[up] + aim * d[:, None] - (pos[up] + upper * a))
    bend = np.arccos(np.clip(np.sum(upper * fore, -1), -1, 1))
    z = unit(fore - upper * np.sum(fore * upper, -1, keepdims=True))  # the arm bends towards its own front
    x = sign * upper
    shoulder = from_matrix(np.stack([x, np.cross(z, x), z], -1))
    hinged = q_mul(shoulder, mi.q_axis([0, 1, 0], -sign * np.degrees(bend)))
    f = unit(fingers)
    y = -unit(palm - f * np.sum(palm * f, -1, keepdims=True))
    held = from_matrix(np.stack([sign * f, y, np.cross(sign * f, y)], -1))
    left = mi.continuous(q_mul(q_inv(hinged), held))
    twist = left * np.array([1, 0, 0, 1.0])
    twist = mi.q_unit(twist) * np.sign(np.where(twist[:, 3:] == 0, 1, twist[:, 3:]))
    rot[:, B[up]] = q_mul(q_inv(turn[side + "Shoulder"]), shoulder)
    rot[:, B[low]] = q_mul(mi.q_axis([0, 1, 0], -sign * np.degrees(bend)), twist)
    rot[:, B[hand]] = q_mul(q_inv(twist), left)
    return mi.continuous(mi.q_unit(rot))


@dataclass
class Hand:
    at: tuple        # the wrist, metres, standing straight: x towards her left, y up, z ahead
    fingers: tuple
    palm: tuple
    elbow: tuple
    curl: float = 18.0


@dataclass
class Stance:
    name: str
    hips: tuple                  # her hips' offset, metres
    turns: dict                  # {bone: (pitch, yaw, roll)}
    hands: dict                  # {side: Hand}
    feet: dict                   # {side: (x, z, toes in degrees)}: x and z from under the hip joint, + out and ahead
    fidgets: tuple = ()


def mirrored(rot, hips):
    """The same pose on her other foot."""
    out = np.empty_like(rot)
    for b in BONES:
        other = "right" + b[4:] if b.startswith("left") else "left" + b[5:] if b.startswith("right") else b
        out[:, B[b]] = rot[:, B[other]] * np.array([1, -1, -1, 1.0])
    return out, hips * np.array([-1, 1, 1.0])


def swap(d):
    return {("right" if k == "left" else "left"): v for k, v in d.items()}


def solve(stance):
    """The stance on the body in use: its turns (1, bones, 4) with the arms solved, its hips, each ankle and its toes."""
    angles = np.zeros((1, len(BONES), 3))
    for bone, a in stance.turns.items():
        angles[0, B[bone]] = a
    rot, hips = from_angles(*np.moveaxis(angles, -1, 0)), np.array([stance.hips], float)
    for side, h in stance.hands.items():
        rot = arm(rot, hips, side, h.at, h.fingers, h.palm, h.elbow)
    ankles = {s: np.array([REST[s + "Foot"] + [SIGN[s] * x, 0, z]]) for s, (x, z, _) in stance.feet.items()}
    toes = {s: np.array([SIGN[s] * t]) for s, (_, _, t) in stance.feet.items()}
    return rot, hips, ankles, toes


# MARK: the ways she stands. Written with her weight on her left foot; each is also used the other way round.

STANCES = [
    # All her weight on one leg, that hip out and up, the shoulders tipped the other way, the other foot out and ahead.
    Stance("hip", (0.046, -0.006, 0.0),
           {"hips": (0, -6, 6), "spine": (0, 2, -4.5), "chest": (0, 3, -5), "upperChest": (0, 1, -3), "neck": (0, 1, 3),
            "head": (1, 3, 7), "leftShoulder": (0, 0, -4), "rightShoulder": (0, 0, 1)},
           {"left": Hand((0.268, 0.830, 0.0), (0.12, -1, 0.10), (-1, -0.1, 0.1), (0.5, 0, -1), 20),
            "right": Hand((-0.150, 0.838, 0.150), (0.30, -1, 0.02), (0.35, 0, -1), (-0.9, 0, -0.6), 26)},
           {"left": (-0.02, -0.01, 8), "right": (-0.020, 0.022, 13)}, ("rock", "tilt", "shoulder", "thigh")),
    # Both feet, one hand lying over the back of the other before her (as beats.py's "clasp": nothing crosses).
    Stance("hands", (0.008, -0.004, 0.0),
           {"hips": (0, 2, 0.8), "spine": (1, 0, -0.4), "chest": (0.5, -1, -0.5), "neck": (1, 0, 0), "head": (2, -1, -2),
            "leftShoulder": (0, 0, -2), "rightShoulder": (0, 0, 2)},
           {"left": Hand((0.066, 0.915, 0.158), (-0.93, -0.32, 0.06), (0.02, 0.16, -1), (1, -0.15, -0.5), 14),
            "right": Hand((-0.062, 0.925, 0.211), (0.93, -0.32, 0.02), (0.10, 0.16, -1), (-1, -0.15, -0.5), 11)},
           {"left": (-0.028, 0.0, 10), "right": (-0.028, 0.012, 10)}, ("clasp", "tilt", "down", "sway")),
    # One arm hanging, the other hand across her holding it by the elbow.
    Stance("arm", (-0.026, -0.007, 0.0),
           {"hips": (0, 5, -3.5), "spine": (0, -1, 2), "chest": (0, -2, 2.2), "upperChest": (0, -1, 1), "neck": (0, 0, 1.5),
            "head": (2, -3, 5), "leftShoulder": (0, 0, 2), "rightShoulder": (0, 0, 1)},
           {"left": Hand((0.232, 0.815, 0.075), (-0.10, -1, 0.10), (-1, 0, -0.35), (0.6, 0, -1), 22),
            "right": Hand((0.088, 1.005, 0.165), (1, 0.10, -0.28), (0.25, 0, -1), (-0.75, -1, 0.05), 34)},
           {"left": (0.012, 0.055, 18), "right": (-0.03, -0.01, 8)}, ("slide", "tilt", "straighten", "rock")),
]

#: Small moves inside a stance: {bone: (pitch, yaw, roll)} added at its height, the hips' shift in metres, its length.
FIDGETS = {
    "rock": ({"hips": (0, 1, -2.2), "spine": (0, 0, 1.4), "chest": (0, 0, 1), "head": (0, 0, -1)}, (-0.022, 0.003, 0), 2.6),
    "sway": ({"hips": (0, 2.5, 1.4), "spine": (0, -1, -0.8), "chest": (0, 1, -0.6)}, (0.018, 0, 0.004), 3.0),
    "tilt": ({"neck": (0, 1, -2.5), "head": (-1, 2, -5.5)}, (0, 0, 0), 2.8),
    "down": ({"neck": (3, 0, 0), "head": (6, 3, 1), "upperChest": (1, 0, 0)}, (0, 0, 0), 2.4),
    "shoulder": ({"rightShoulder": (3, 2, -5), "rightUpperArm": (0, 0, 2.5), "chest": (-0.8, -1, 0.6), "neck": (0, 0, -1)}, (0, 0, 0), 1.7),
    "straighten": ({"leftShoulder": (0, 0, 4), "spine": (-1, 0, 0), "chest": (-1.2, 0.8, -0.6), "head": (-1.5, 1, 0)}, (0, 0.002, 0), 2.1),
    "thigh": ({}, (0, 0, 0), 2.0),
    "clasp": ({"head": (2, 0, 0)}, (0, 0, 0), 1.9),
    "slide": ({"leftShoulder": (0, 0, 2.5), "head": (1, 0, 1)}, (0, 0, 0), 2.2),
}
#: The ones where a hand goes somewhere: {side: how far the wrist travels, metres}, solved as the poses are.
REACHES = {"thigh": {"right": (0.020, 0.035, 0.020)}, "clasp": {"left": (0.0, 0.015, 0.006), "right": (0.0, 0.019, 0.013)},
           "slide": {"right": (0.006, 0.042, 0.012)}}


def reached(fidget, stance):
    """What each bone turns, in its own axes, when the fidget's hands are where they go: {bone: quaternion}."""
    if fidget not in REACHES:
        return {}
    moved = {s: replace(h, at=tuple(np.add(h.at, REACHES[fidget].get(s, (0, 0, 0))))) for s, h in stance.hands.items()}
    was, now = solve(stance)[0][0], solve(replace(stance, hands=moved))[0][0]
    return {s + p: q_mul(q_inv(was[B[s + p]]), now[B[s + p]]) for s in REACHES[fidget] for p in ("UpperArm", "LowerArm", "Hand")}


# MARK: time

def ease(u):
    u = np.clip(u, 0, 1)
    return u ** 3 * (u * (u * 6 - 15) + 10)


def settle(t, seconds):
    """0 to 1 over about `seconds`, off gently and home with the last little give of a body (a spring, 2% over)."""
    x = np.clip(t, 0, None) / seconds * 7.5
    z = 0.8
    w = np.sqrt(1 - z * z)
    s = 1 - np.exp(-z * x) * (np.cos(w * x) + z / w * np.sin(w * x))
    return ease(np.clip(t, 0, None) / (0.45 * seconds)) * s


class Wander:
    """Slow, never-repeating movement about 0: three sines whose phases wander by a smooth random walk."""

    def __init__(self, random, hz):
        self.parts = [(hz * random.uniform(0.7, 1.4), random.uniform(0, 6.28), random.uniform(0.011, 0.03),
                       random.uniform(0, 6.28), random.uniform(0.6, 1)) for _ in range(3)]

    def __call__(self, t):
        return sum(a * np.sin(6.283 * f * t + p + 2.2 * np.sin(6.283 * g * t + q)) for f, p, g, q, a in self.parts) / 2.4


@dataclass
class Visit:
    stance: int
    other: bool                  # the other way round
    start: float
    shift: float                 # how long she takes to get into it
    pose: tuple = ()
    curl: dict = field(default_factory=dict)


def visits(seed, seconds):
    """Which way she stands, when: never the same one twice running, never in a fixed order, each a little different every
    time, held 8-20 s."""
    r = np.random.default_rng(seed)
    out, t, now, other = [], 0.0, int(r.integers(3)), bool(r.integers(2))
    while t < seconds + 5:
        s = STANCES[now]
        n = lambda k: r.uniform(-k, k)  # noqa: E731
        turns = {b: tuple(np.array(a) * r.uniform(0.75, 1.2) + (n(0.6), n(1.2), n(0.6))) for b, a in s.turns.items()}
        # Both hands of a pair that touch move together, so they still touch.
        both = np.array([n(0.012), n(0.014), abs(n(0.008))])
        hands = {k: replace(h, at=tuple(np.array(h.at) + both + ((n(0.008), n(0.01), n(0.012)) if s.name == "hip" else 0)))
                 for k, h in s.hands.items()}
        feet = {k: (x + n(0.008), z + n(0.014), toe + n(4)) for k, (x, z, toe) in s.feet.items()}
        rot, hips, ankles, toes = solve(replace(s, turns=turns, hands=hands, feet=feet,
                                                hips=tuple(np.array(s.hips) * r.uniform(0.85, 1.15))))
        curl = {k: h.curl + n(3) for k, h in s.hands.items()}
        if other:
            rot, hips = mirrored(rot, hips)
            ankles, toes, curl = {k: v * [-1, 1, 1] for k, v in swap(ankles).items()}, {k: -v for k, v in swap(toes).items()}, swap(curl)
        out.append(Visit(now, other, t, r.uniform(1.9, 2.8), (rot, hips, ankles, toes), curl))
        t += 8 + 12 * r.beta(2, 3)
        step = int(r.integers(1, 3))
        now = (now + step) % 3
        other = other if r.random() < 0.4 else not other
    return out, r


def waiting(was, now):
    """{side: how long that hand waits} from one visit to the next, so that neither goes through the other. Into her
    clasped hands the upper one is laid on the other last; out of them it is the first to go. Between them and one hand
    holding the other arm both have far to go past each other, and wait longer."""
    names, out = (STANCES[was.stance].name, STANCES[now.stance].name), {"right": 0.0, "left": 0.0}
    if "hands" not in names:
        return out
    clasped, else_ = (now, was) if names[1] == "hands" else (was, now)
    upper, lower = ("left", "right") if clasped.other else ("right", "left")
    holds = STANCES[else_.stance].name == "arm" and else_.other == clasped.other
    out[upper if names[1] == "hands" else lower] = PATIENCE * (2 if holds else 1)
    return out


def blend(a, b, w):
    """Along the arc from a to b, past b where the spring goes past."""
    return q_slerp(np.broadcast_to(a, (len(w), 4)), np.broadcast_to(b, (len(w), 4)), w)


def idle(seed, seconds):
    """`seconds` of her standing: a Clip at 30 frames a second, with its fingers."""
    plan, r = visits(seed, seconds)
    count = int(seconds * FPS) + 1
    t = np.arange(count) / FPS
    rot = np.zeros((count, len(BONES), 4))
    hips, ankles = np.zeros((count, 3)), {s: np.zeros((count, 3)) for s in SIGN}
    toes, curl = {s: np.zeros(count) for s in SIGN}, {s: np.zeros(count) for s in SIGN}
    for k, v in enumerate(plan):
        end = plan[k + 1].start if k + 1 < len(plan) else seconds + 9
        on = np.nonzero((t >= v.start) & (t < end))[0]
        if not len(on):
            continue
        u, was = t[on] - v.start, plan[max(0, k - 1)]
        if k == 0:
            u = u + 60
        waits = waiting(was, v)
        for bone in BONES:
            late = LAG.get(part(bone), 0.0)
            if part(bone) in ("UpperArm", "LowerArm", "Hand"):
                wait = waits["left" if bone.startswith("left") else "right"]
            else:
                wait = 0.0
            q = blend(was.pose[0][0, B[bone]], v.pose[0][0, B[bone]], settle(u - late - wait, v.shift - late))
            if part(bone) in ("UpperArm", "LowerArm", "Hand"):
                # Half way there her arms drop towards her sides, which also takes them round her and not through her.
                down = LOOSE * np.sin(np.pi * np.clip((u - late - wait) / (0.7 * v.shift), 0, 1)) ** 2
                q = q_slerp(q, np.broadcast_to(at_rest()[0][0, B[bone]], q.shape), down)
            rot[on, B[bone]] = q
        w = settle(u, v.shift)[:, None]
        # Before she moves onto a foot she leans a touch the other way.
        off = np.sin(np.pi * np.clip(u / 0.5, 0, 1))[:, None] ** 2 * 0.10
        hips[on] = was.pose[1] + (v.pose[1] - was.pose[1]) * (w - off * (1 - w))
        # Each foot moves in one small step while the weight is off it: first the one she is leaving, then the other.
        toward = v.pose[1][0, 0] - was.pose[1][0, 0]
        for side in SIGN:
            first = SIGN[side] * toward < 0
            begin = v.shift * (0.62 if first else 0.02)
            s = ease((u - begin - 0.1) / 0.3)  # it only travels while it is off the floor
            far = np.linalg.norm(v.pose[2][side] - was.pose[2][side])
            lift = min(0.007, 0.005 + 0.1 * far) * np.sin(np.pi * np.clip((u - begin) / 0.5, 0, 1))
            ankles[side][on] = was.pose[2][side] + (v.pose[2][side] - was.pose[2][side]) * s[:, None] + lift[:, None] * [0, 1, 0]
            toes[side][on] = was.pose[3][side] + (v.pose[3][side] - was.pose[3][side]) * s
            curl[side][on] = was.curl[side] + (v.curl[side] - was.curl[side]) * settle(u - 0.3, v.shift)
    add = np.zeros((count, len(BONES), 3))
    # Fidgets: one or two in a stance, each its own size, never the same one twice running.
    last = None
    for k, v in enumerate(plan):
        end = plan[k + 1].start if k + 1 < len(plan) else seconds
        at = v.start + v.shift + r.uniform(0.6, 2.2)
        while True:
            pool = [f for f in STANCES[v.stance].fidgets if f != last]
            last = pool[int(r.integers(len(pool)))]
            turns, move, length = FIDGETS[last]
            length *= r.uniform(0.85, 1.25)
            if at + length > end + 0.3:
                break
            u = np.clip((t - at) / length, 0, 1)
            # Out faster than back, with a short stay.
            w = np.minimum(ease(u / 0.36), ease((1 - u) / 0.5)) * r.uniform(0.6, 1.1)
            for bone, a in turns.items():
                a = np.array(a, float)
                if v.other:
                    bone = "right" + bone[4:] if bone.startswith("left") else "left" + bone[5:] if bone.startswith("right") else bone
                    a = a * [1, -1, -1]
                add[:, B[bone]] += w[:, None] * a
            for bone, q in reached(last, STANCES[v.stance]).items():
                if v.other:
                    bone, q = "right" + bone[4:] if bone.startswith("left") else "left" + bone[5:], q * [1, -1, -1, 1]
                rot[:, B[bone]] = q_mul(rot[:, B[bone]], blend(NONE, q, w))
            hips += w[:, None] * np.array(move) * [-1 if v.other else 1, 1, 1]
            at += length + r.uniform(1.5, 5)
    # Breath: every one its own length.
    b, at = np.zeros(count), 0.0
    while at < seconds + 1:
        length = 60 / r.uniform(13, 18)
        u = np.clip((t - at) / length, 0, 1)
        b += np.where(u < 0.4, ease(u / 0.4), 1 - ease((u - 0.4) / 0.6)) * ((t >= at) & (t < at + length)) * r.uniform(0.8, 1.1)
        at += length
    for bone, axis, k in (("spine", 0, -0.5), ("chest", 0, -1.8), ("upperChest", 0, -1.2), ("neck", 0, 2.0), ("head", 0, 1.5),
                          ("leftShoulder", 2, 1.8), ("rightShoulder", 2, -1.8), ("leftUpperArm", 2, -1.8), ("rightUpperArm", 2, 1.8)):
        add[:, B[bone], axis] += k * b
    # Sway: she tips about her ankles, so her hips travel and her feet do not; the back takes the tip out again above.
    side, ahead, head = Wander(r, 0.17)(t), Wander(r, 0.24)(t), [Wander(r, f)(t) for f in (0.13, 0.21, 0.16)]
    hips += np.stack([0.007 * side, np.zeros(count), 0.006 * ahead], -1)
    tall = REST["hips"][1]
    add[:, B["hips"], 2] -= np.degrees(0.007 * side / tall)
    add[:, B["hips"], 0] += np.degrees(0.006 * ahead / tall)
    for bone, share in (("spine", 0.5), ("chest", 0.5)):
        add[:, B[bone]] += np.stack([-0.6 * share * ahead, 0.8 * share * head[0], 0.9 * share * side], -1)
    for bone, share in (("neck", 0.4), ("head", 0.6)):
        add[:, B[bone]] += share * np.stack([1.8 * head[1], 3.6 * head[0], 1.9 * head[2]], -1)
    rot = mi.q_unit(q_mul(rot, from_angles(*np.moveaxis(add, -1, 0))))
    hips = seated(rot, hips, ankles)
    rot = mi.legs(rot, hips, ankles, toes)
    clip = Clip(f"idle/{seed}", rot, hips, loops=False, source=dict(fingers=curled(curl)))
    clip.source["visits"] = [(round(v.start, 1), STANCES[v.stance].name + ("'" if v.other else "")) for v in plan if v.start < seconds]
    return clip


def curled(curl):
    """Fingers bent `curl` degrees at each joint ({side: (frames,)}), the little finger a bit more than the first."""
    out = {}
    for bone in mi.FINGERS.values():
        side = "left" if bone.startswith("left") else "right"
        k = {"Thumb": 0.15, "Index": 0.75, "Middle": 0.95, "Ring": 1.1, "Little": 1.25}[next(
            f for f in ("Thumb", "Index", "Middle", "Ring", "Little") if f in bone)]
        out[bone] = mi.q_axis([0, 0, 1], -SIGN[side] * k * np.asarray(curl[side], float))
    return out


def beside(figure, clip, share=0.9):
    """The clip with her fingers beside each other, not a little fanned out as a model's rest."""
    from beats import splay
    for bone, turn in splay(figure).items():
        clip.source["fingers"][bone] = q_mul(mi.q_axis([0, 1, 0], np.array([turn * share])), clip.source["fingers"][bone])
    return clip


# MARK: the wave

WAVE_UP, WAVE_DOWN = 0.42, 0.62      # seconds up to the first swing, and back down after the last
WAVE_SWINGS = 0.80                   # seconds of swinging


def wave(seconds_before=0.0, turn=1.0):
    """Her right forearm comes up beside her head, the elbow low, and the hand swings twice from the elbow, the fingers
    trailing it; she leans a little that way and tips her head. Rest to rest; the first swing meets its word."""
    total = seconds_before + WAVE_UP + WAVE_SWINGS + WAVE_DOWN
    count = int(round(total * FPS)) + 1
    t = np.arange(count) / FPS - seconds_before
    end = WAVE_UP + WAVE_SWINGS

    def up(late=0.0, early=0.0):
        return ease((t - late) / (WAVE_UP - early)) * (1 - ease((t - end - late * 0.6) / (WAVE_DOWN - late * 0.6)))

    body = up()
    add = np.zeros((count, len(BONES), 3))
    for bone, a in (("hips", (0, 1.5, 1.2)), ("spine", (0, 0, 1.4)), ("chest", (-1, -1.5, 1.6)), ("upperChest", (-0.5, -1, 0.8)),
                    ("neck", (0, 0, 2)), ("head", (-1, 0, 5)), ("rightShoulder", (0, 0, -7)), ("leftShoulder", (0, 0, -2))):
        add[:, B[bone]] = np.multiply.outer(up(0.06 if bone in ("neck", "head") else 0.0), a) * turn
    rest, _ = at_rest(count)
    rot = q_mul(rest, from_angles(*np.moveaxis(add, -1, 0)))
    hips = np.multiply.outer(body, [-0.010, -0.002, 0.004]) * turn
    # The swing: out first, then in, dying as she lowers it. The hand follows the forearm by 70 ms.
    grow = ease((t - WAVE_UP + 0.16) / 0.18) * (1 - ease((t - end + 0.05) / 0.3))
    beat = lambda late: np.sin(2 * np.pi * 2.5 * (t - WAVE_UP + 0.1 - late))  # noqa: E731
    pos, turn_ = joints_at(rot, hips)
    lean = np.radians(8 + 17 * grow * beat(0))           # the forearm from upright, out to her right
    trail = np.radians(4 + 15 * grow * beat(0.07))
    elbow = pos["rightUpperArm"] + unit([-0.62, -0.62, 0.34]) * np.linalg.norm(REST["rightLowerArm"] - REST["rightUpperArm"])
    fore = np.stack([-np.sin(lean), np.cos(lean), np.full(count, 0.16)], -1)
    wrist = elbow + unit(fore) * np.linalg.norm(REST["rightHand"] - REST["rightLowerArm"])
    points = np.stack([-np.sin(lean + trail), np.cos(lean + trail), np.full(count, 0.05)], -1)
    raised = arm(rot, hips, "right", wrist, points, (0.12, 0, 1), elbow - pos["rightUpperArm"])
    for bone, late in (("rightUpperArm", 0.0), ("rightLowerArm", 0.03), ("rightHand", 0.07)):
        rot[:, B[bone]] = q_slerp(rot[:, B[bone]], raised[:, B[bone]], up(late))
    ankles = {s: np.repeat(REST[s + "Foot"][None], count, 0) for s in SIGN}
    toes = {s: np.full(count, SIGN[s] * 9) for s in SIGN}
    hips = hips - [0, 0.003, 0]
    hips = seated(rot, hips, ankles)
    rot = mi.legs(mi.continuous(mi.q_unit(rot)), hips, ankles, toes)
    w = up(0.05)
    fingers = curled({"left": np.full(count, 18.0), "right": 18 - 13 * w})
    return Clip("wave", rot, hips, loops=False, stroke=seconds_before + WAVE_UP, source=dict(fingers=fingers))


def standing(stance):
    """One frame of a stance, as written."""
    rot, hips, ankles, toes = solve(stance)
    hips = seated(rot, hips, ankles)
    return Clip(stance.name, mi.legs(rot, hips, ankles, toes), hips,
                source=dict(fingers=curled({k: np.array([h.curl]) for k, h in stance.hands.items()})))


# MARK: pictures

def shot(model, turns, hips, view, box, kept={}):  # noqa: B006 - a worker keeps the figure it has read
    if model not in kept:
        kept[model] = Figure(model)
    return kept[model].draw(turns, hips, view=view, **box)


def film(pool, model, clips, path, fps=15, box=None, view=0):
    """The clips side by side, each [(label, Clip)], as long as the shortest."""
    box = box or dict(size=(360, 640), middle=(0.0, 0.83), tall=1.76, smooth=1)
    w, h = box["size"]
    frames = range(0, min(len(c.rot) for _, c in clips), FPS // fps)
    jobs = [[pool.submit(shot, model, turns_at(c, k), c.hips[k], view, box) for _, c in clips] for k in frames]
    out = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s",
                            f"{w * len(clips)}x{h}", "-r", str(fps), "-i", "-", "-c:v", "libx264", "-pix_fmt", "yuv420p",
                            "-crf", "24", str(path)], stdin=subprocess.PIPE)
    for row in jobs:
        img = Image.new("RGB", (w * len(clips), h))
        d = ImageDraw.Draw(img)
        for i, (job, (label, _)) in enumerate(zip(row, clips)):
            img.paste(job.result(), (w * i, 0))
            d.text((w * i + 8, 6), label, fill="black", font=ImageFont.load_default(16))
        out.stdin.write(img.tobytes())
    out.stdin.close()
    if out.wait():
        raise RuntimeError("ffmpeg failed")


SHOWN = 7  # the seed of the run that is filmed


def main(argv):
    if len(argv) != 4:
        print(__doc__)
        return 2
    model, out = argv[1], Path(argv[3])
    out.mkdir(parents=True, exist_ok=True)
    figure = Figure(model)
    mi.use_body(figure.joints)
    import motion_judge as judge
    today = {t["name"]: t for t in json.loads(Path(argv[2]).read_text())}

    def bent(clip):
        clip.source["fingers"] = curled({s: np.full(len(clip.rot), 18.0) for s in SIGN})
        return clip

    was, ours = judge.formula(today[f"idle/{SHOWN}"], "idle"), wave()
    old = judge.formula(today["clip/wave"], "wave")
    # Today's wave over today's resting pose, eased in and out as the director does it (0.6 s and 0.55 s).
    still, n = at_rest(len(old.rot))[0], len(old.rot)
    t = np.arange(n) / FPS
    w = np.minimum(judge.ease(t / 0.6), judge.ease((old.length - t) / 0.55))
    arm_ = [B["right" + p] for p in ("Shoulder", "UpperArm", "LowerArm", "Hand")]
    still[:, arm_] = q_slerp(still[:, arm_], old.rot[:, arm_], np.repeat(w[:, None], len(arm_), 1))
    old = bent(Clip("wave", still, np.zeros((n, 3)), loops=False))
    runs = [beside(figure, idle(s, 60)) for s in judge.SEEDS]
    print(judge.table({"idle": (60, [("today idle", [judge.formula(today[f"idle/{s}"], "idle") for s in judge.SEEDS]),
                                     ("our idles", runs)]), "wave": (2, [("today wave", [old]), ("our wave", [ours])])}, figure))
    for c in runs:
        print(c.name, " ".join(f"{t:.0f}s {n}" for t, n in c.source["visits"]))
    hold = int(round((WAVE_UP + 0.08) * FPS))
    keys = [("rest", 0), ("coming up", 7), ("hand out", hold - 1), ("hand in", hold + 5), ("hand out", hold + 11),
            ("hand in", hold + 17), ("going down", len(ours.rot) - 9)]
    print(page(model, figure, ours, keys, ours.stroke, "wave", "her right hand beside her head, swinging from the elbow",
               out, across=-0.17))
    for s, about in zip(STANCES, ("her weight on one leg, that hip out", "hands loosely one in the other", "one hand holding the other arm")):
        print(page(model, figure, beside(figure, standing(s)), [("held", 0)], 0.0, "idle_" + s.name, about, out))
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        half = dict(size=(480, 480), middle=(-0.08, 1.26), tall=0.95, smooth=1)
        film(pool, model, [("today", old), ("ours", ours)], out / "wave.mp4", 30, half)
        film(pool, model, [("today", bent(was)), ("ours", runs[judge.SEEDS.index(SHOWN)])], out / "idle.mp4")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
