#!/usr/bin/env python3
"""Judges a motion clip against the formula it would replace (docs/briefs/motion-clips.md step 3): the numbers, side by
side strips and short videos, on the CPU, on the script-made test humanoid only (D-009).

    springcheck --dump-motion formulas.json           (tools/live3d/springcheck: today's motion from the real code)
    motion_judge.py CLIPS_FOLDER formulas.json OUT    (the clips: OpenSakura's web/assets/clips at c6fdb0e)
    motion_judge.py --run DUMP.json standin.vrm       (every run in a dump, on the stand-in's body and fingers)

Every threshold here is a design value (MOTION_SPEC's [D]), not a published one. "Skate" is an ankle or a toe moving
over the floor; "seam" is the jump from a loop's last frame to its first against the clip's own usual step; "through" is
how deep a forearm or hand goes into the torso, head, legs or resting skirt.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_test_humanoid as rig  # noqa: E402
from motion_import import (B, BONES, FPS, REST, Clip, close_loop, from_angles, joints_at, plant,  # noqa: E402
                           posture, q_act, q_inv, q_mul, q_slerp, retarget, stand, stretch, tame, to_angles, touch)

ARM = {"left": 1.0, "right": -1.0}


def formula(track, name):
    """A dumped track (MotionDump.swift) as a Clip."""
    rows = np.array(track["frames"], float)
    a = rows[:, :66].reshape(len(rows), len(BONES), 3)
    return Clip(name, from_angles(a[..., 0], a[..., 1], a[..., 2]), rows[:, 66:69], loops=False)


def angles_of(track):
    rows = np.array(track["frames"], float)
    return rows[:, :66].reshape(len(rows), len(BONES), 3), rows[:, 66:69]


def mirrored(a):
    out = a.copy()
    for b in BONES:
        twin = b.replace("left", "right") if b.startswith("left") else b.replace("right", "left")
        out[B[b]] = a[B[twin]] * [1, -1, -1]
    return out


def layers_of(track, stills):
    """What MotionDirector's live layers (breath, sway, weight, fidgets, gaze, beats) added each frame: its output less
    the base idle under it, crossfades included (IdleSchedule: 1.4 s, motionEase2). The base idles are still poses, so
    this is exact; it checks itself by what is left on her upper arms, which no layer turns far."""
    a, hips = angles_of(track)
    arms = [B["leftUpperArm"], B["rightUpperArm"], B["leftLowerArm"], B["rightLowerArm"]]
    names, last = track["playing"], len(a) - 1
    options = {n: [still, mirrored(still)] for n, still in stills.items()}

    def off(i, pose):
        return np.abs(a[i] - pose)[arms].max()

    now = min(options[names[0]], key=lambda o: off(0, o))
    base = np.repeat(now[None], len(a), 0)
    i = 0
    while i < last:
        i += 1
        if names[i] == names[i - 1] and off(i, now) < 24:  # a beat moves the right forearm 18 degrees
            base[i] = now
            continue
        # A new idle, or the same one on the other foot (which the trace does not name): when it began is where the
        # crossfade fits best.
        end = min(i + 45, last)
        new = min(options[names[end]], key=lambda o: off(end, o))
        best = None
        far = np.abs(new - now)[arms] > 20  # judged on the bones the crossfade turns most, where the layers are small
        back = 1 if names[i] != names[i - 1] else 40
        first = max(0, i - back)
        for since in np.arange(first, i + 0.05, 0.1):  # it begins between two frames
            u = np.clip((np.arange(first, end + 1) - since) / FPS / 1.4, 0, 1)
            w = (u ** 3 * (u * (u * 6 - 15) + 10))[:, None, None]
            fade = now + (new - now) * w
            miss = np.sum((np.diff(a[first:end + 1] - fade, axis=0)[:, arms][:, far]) ** 2)
            if best is None or miss < best[0]:
                best = (miss, first, fade)
        base[best[1]:end + 1] = best[2]
        now, i = new, end
    return a - base, hips


def layered(clip, delta, hips, name):
    """The clip playing as the base idle, looped, under those same layers (MotionPose.add: angles added)."""
    n = len(clip.rot) - 1 if clip.loops else len(clip.rot)
    k = np.arange(len(delta)) % n
    a = to_angles(clip.rot)[k] + delta
    return Clip(name, *stand(from_angles(a[..., 0], a[..., 1], a[..., 2]), clip.hips[k] + hips, clip), loops=False)


def breathing(clip, delta, hips, name, breaths=2):
    """The idle clip played by her own breath: each breath of BreathLayer (13-18.5 a minute, every one its own length)
    plays one of the clip's `breaths` once, and takes the place of the layer's chest and shoulders, so she never breathes
    twice and never loops on a fixed period."""
    b = np.clip((delta[:, B["leftShoulder"], 2] - delta[:, B["rightShoulder"], 2]) / 4.8, 0, 1)
    pose = np.zeros_like(delta[0])  # BreathLayer.pose(1)
    for bone, axis, v in (("spine", 0, -0.5), ("chest", 0, -2.0), ("upperChest", 0, -1.4), ("neck", 0, 2.3), ("head", 0, 1.6),
                          ("leftShoulder", 2, 2.4), ("rightShoulder", 2, -2.4), ("leftUpperArm", 2, -2.4), ("rightUpperArm", 2, 2.4)):
        pose[B[bone], axis] = v
    lows = [i for i in range(1, len(b) - 1) if b[i] < 0.08 and b[i] == b[max(0, i - 45):i + 46].min()]
    tops = [i for i in range(1, len(b) - 1) if b[i] > 0.9 and b[i] == b[max(0, i - 45):i + 46].max()]
    n = len(clip.rot) - 1
    chest = to_angles(clip.rot[:n])[:, B["chest"], 0]  # leaning back is breathing in
    one = n / breaths
    out_at = int(np.argmax(chest[:int(one)]))
    in_at = out_at + int(np.argmin(np.take(chest, np.arange(out_at, out_at + int(one)), mode="wrap")))
    marks = sorted([(i, 0) for i in lows] + [(i, 1) for i in tops])
    marks = [m for k, m in enumerate(marks) if k == 0 or m[1] != marks[k - 1][1]]
    frames, phase, cycle = [], [], 0
    for i, top in marks:
        if not top and frames:
            cycle += 1
        frames.append(i)
        phase.append((in_at if top else out_at) + cycle * one)
    x = np.interp(np.arange(len(b)), frames, phase)
    x[:frames[0]] = phase[0] - (frames[0] - np.arange(frames[0]))
    x %= n
    k = x.astype(int)
    rot = np.stack([q_slerp(clip.rot[k, j], clip.rot[k + 1, j], x - k) for j in range(len(BONES))], 1)
    a = to_angles(rot) + delta - pose * b[:, None, None]
    hips = clip.hips[k] + (clip.hips[k + 1] - clip.hips[k]) * (x - k)[:, None] + hips
    return Clip(name, *stand(from_angles(*np.moveaxis(a, -1, 0)), hips, clip), loops=False)


def ease(u):
    u = np.clip(u, 0, 1)
    return u * u * (3 - 2 * u)


def gesture(clip, delta, hips, still, seconds, attack, release, start=0.5, added=()):
    """The clip as a gesture over the still idle and its layers, as motionOverlay lays one: her arms cross over to it,
    her spine's turns are added; its legs are left to the idle."""
    n = int((start + seconds + 0.7) * FPS)
    t = np.arange(n) / FPS - start
    w = np.where((t > 0) & (t < seconds), np.minimum(ease(t / attack), ease((seconds - t) / release)), 0)
    k = np.clip(np.round(t * FPS).astype(int), 0, None)
    k = k % (len(clip.rot) - 1) if clip.loops else np.minimum(k, len(clip.rot) - 1)
    base = from_angles(*np.moveaxis(still + delta[:n], -1, 0))
    rot = base.copy()
    for b in BONES[8:16]:
        rot[:, B[b]] = q_slerp(base[:, B[b]], clip.rot[k, B[b]], w)
    for b in added:
        rot[:, B[b]] = q_mul(base[:, B[b]], q_slerp(np.array([0, 0, 0, 1.0]), clip.rot[k, B[b]], w))
    return Clip(clip.name, rot, hips[:n], loops=False)


# MARK: numbers

def _inside(p, a, b, ra, rb, flat, turn, limb):
    """How deep (m) points p, thick `limb`, sit in a tapered, squashed part from a to b whose turn is `turn`."""
    axis = b - a
    u = np.clip(np.sum((p - a) * axis, -1) / np.sum(axis * axis, -1), 0, 1)
    off = q_act(q_inv(turn), p - (a + axis * u[..., None]))
    along = np.sum((p - a) * axis, -1) / np.sum(axis * axis, -1)
    r = ra + (rb - ra) * u
    dist = np.sqrt(off[..., 0] ** 2 + off[..., 1] ** 2 + (off[..., 2] / flat) ** 2)
    depth = r - dist + limb
    return np.where((along < -0.02) | (along > 1.02), 0, np.maximum(depth, 0))


def through(pos, turn):
    """The deepest a hand or a forearm goes into her, each frame, and into what: {part: metres per frame}."""
    out = {}
    torso = [("hips", "spine", 0.13, 0.12, 0.7), ("spine", "chest", 0.12, 0.13, 0.7),
             ("chest", "upperChest", 0.13, 0.135, 0.72), ("upperChest", "neck", 0.135, 0.07, 0.72)]
    head = pos["head"] + q_act(turn["head"], np.array([0, 0.1, 0]))
    for side, sign in ARM.items():
        wrist, elbow = pos[side + "Hand"], pos[side + "LowerArm"]
        tip = wrist + q_act(turn[side + "Hand"], np.array([sign * 0.1, 0, 0]))
        points = [(elbow + (wrist - elbow) * u, 0.028) for u in (0.4, 0.7, 1.0)] + [
            (wrist + (tip - wrist) * u, 0.011) for u in (0.33, 0.66, 1.0)]
        for p, limb in points:
            for a, b, ra, rb, flat in torso:
                out.setdefault("torso", []).append(_inside(p, pos[a], pos[b], ra, rb, flat, turn[a], limb))
            local = q_act(q_inv(turn["head"]), p - head) / np.array([0.095, 0.115, 0.1])
            out.setdefault("head", []).append(np.maximum(0, (1 - np.linalg.norm(local, axis=-1)) * 0.1 + limb))
            # The resting skirt: a flared cone from the hips to 0.5 m, wider at her sides than in front.
            q = q_act(q_inv(turn["hips"]), p - pos["hips"]) + REST["hips"]
            y = np.clip((0.9 - q[..., 1]) / 0.4, 0, 1)
            rho = np.hypot(q[..., 0] / (0.13 + 0.11 * y), q[..., 2] / (0.09 + 0.11 * y))
            d = (1 - rho) * (0.11 + 0.11 * y) + limb
            out.setdefault("skirt", []).append(np.where((q[..., 1] > 0.9) | (q[..., 1] < 0.5), 0, np.maximum(d, 0)))
    # Her thighs against the same skirt, from inside it: how far one comes out through the resting cloth.
    round_ = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    for side in ARM:
        a, b = pos[side + "UpperLeg"], pos[side + "LowerLeg"]
        for u in np.linspace(0, 1, 12):
            q = q_act(q_inv(turn["hips"]), a + (b - a) * u - pos["hips"]) + REST["hips"]
            r = 0.065 - 0.02 * u
            y = np.clip((0.9 - q[:, 1]) / 0.4, 0, 1)[:, None]
            rho = np.hypot((q[:, :1] + r * np.cos(round_)) / (0.13 + 0.11 * y),
                           (q[:, 2:] + r * np.sin(round_)) / (0.09 + 0.11 * y))
            d = np.max((rho - 1) * (0.09 + 0.11 * y), -1)
            out.setdefault("leg_out", []).append(np.where((q[:, 1] > 0.9) | (q[:, 1] < 0.5), 0, np.maximum(d, 0)))
    return {k: np.max(v, 0) for k, v in out.items()}


def measure(clip, figure=None):
    """The numbers. `figure`: the body whose fingers say how deep one hand goes into the other (figure.py); without one
    that is left out."""
    pos, turn = joints_at(clip.rot, clip.hips)
    m = {"seconds": clip.length}
    step = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(clip.rot[1:] * clip.rot[:-1], -1)), 0, 1)))  # per bone
    # Feet: anything within 2 cm of its resting height is on the floor.
    slide = []
    for joint in ("leftFoot", "rightFoot", "leftToes", "rightToes"):
        v = np.linalg.norm(np.diff(pos[joint][:, [0, 2]], axis=0), axis=-1) * FPS * 100
        down = pos[joint][1:, 1] < REST[joint][1] + 0.02
        slide.append(np.where(down, v, 0))
    slide = np.max(slide, 0)
    m["skate_p95"], m["skate_max"] = np.percentile(slide, 95), slide.max()
    m["foot_height"] = 100 * max(np.abs(pos[j][:, 1] - REST[j][1]).max() for j in ("leftFoot", "rightFoot"))
    if clip.loops:
        ends = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(clip.rot[-1] * clip.rot[0], -1)), 0, 1)))
        # The speed's own change across the seam, against the biggest it makes inside the clip.
        hands = np.stack([pos["leftHand"], pos["rightHand"], pos["head"]], 1)
        v = np.diff(hands, axis=0) * FPS
        inside = np.linalg.norm(np.diff(v, axis=0), axis=-1).max()
        across = np.linalg.norm(v[0] - v[-1], axis=-1).max()
        m["seam_deg"], m["seam_kick"] = ends.max(), across / max(inside, 1e-4)
    hands = np.stack([pos["leftHand"], pos["rightHand"], pos["head"]], 1)
    jerk = np.linalg.norm(np.diff(hands, n=3, axis=0), axis=-1) * FPS ** 3
    m["jerk_rms"], m["jerk_max"] = np.sqrt(np.mean(jerk ** 2)), jerk.max()
    # How much of her is moving: bones turning faster than 0.5 degrees a second, and how far the hands travel.
    m["alive"] = np.mean(step * FPS > 0.5)
    m["hands_cm_s"] = np.mean(np.linalg.norm(np.diff(hands[:, :2], axis=0), axis=-1)) * FPS * 100
    bends = {}
    for side, sign in ARM.items():
        upper = pos[side + "LowerArm"] - pos[side + "UpperArm"]
        fore = pos[side + "Hand"] - pos[side + "LowerArm"]
        bends[side + " elbow"] = np.degrees(np.arccos(np.clip(np.sum(upper * fore, -1) / (
            np.linalg.norm(upper, axis=-1) * np.linalg.norm(fore, axis=-1)), -1, 1)))
        # The elbow is a hinge: in the upper arm's own frame the forearm bends forward, never back or sideways.
        local = q_act(q_inv(turn[side + "UpperArm"]), fore) / 0.22
        bends[side + " off-hinge"] = np.degrees(np.arcsin(np.clip(np.hypot(local[:, 1], np.minimum(local[:, 2], 0)), 0, 1)))
        hand = np.array([sign, 0, 0])
        w = q_act(clip.rot[:, B[side + "Hand"]], hand)
        bends[side + " wrist"] = np.degrees(np.arccos(np.clip(w[:, 0] * sign, -1, 1)))
    m["elbow_max"] = max(bends[s + " elbow"].max() for s in ARM)
    m["off_hinge"] = max(bends[s + " off-hinge"].max() for s in ARM)
    m["wrist_max"] = max(bends[s + " wrist"].max() for s in ARM)
    knees = [180 - _bend(pos, s) for s in ARM]
    m["knee_min"], m["knee_max"] = min(k.min() for k in knees), max(k.max() for k in knees)
    deep = through(pos, turn)
    for part, d in deep.items():
        m["in_" + part] = 100 * d.max()
        m["in_" + part + "_share"] = np.mean(d > 0.01)
    if figure is not None:
        from beats import deepest
        from pose_sheet import turns_at
        held = clip if "fingers" in clip.source else Clip(clip.name, clip.rot, clip.hips, clip.loops, source=dict(fingers={}))
        m["hand_in_hand"] = 1000 * deepest(figure, clip, lambda k: turns_at(held, k)).max()
    # Repetition: the most any 2 s or longer lag looks like itself over a minute of it playing (MOTION_SPEC: 0.95).
    m["repeat"], m["repeat_hands"] = repeat(clip), repeat(clip, hands=True)
    return m


def _bend(pos, side):
    a, b, c = pos[side + "UpperLeg"], pos[side + "LowerLeg"], pos[side + "Foot"]
    u, v = a - b, c - b
    return np.degrees(np.arccos(np.clip(np.sum(u * v, -1) / np.linalg.norm(u, axis=-1) / np.linalg.norm(v, axis=-1), -1, 1)))


def repeat(clip, hands=False):
    """The highest self-correlation of the head's and hips' motion (or the hands', in her chest's frame) at any lag of
    2-60 s, over 2 minutes of a loop or all there is of a run."""
    pos, turn = joints_at(clip.rot, clip.hips)
    forward = q_act(turn["head"], np.array([0, 0, 1.0]))
    x = np.concatenate([pos["head"] * 100, forward * 57.3, clip.hips * 100], -1)
    if hands:
        x = np.concatenate([q_act(q_inv(turn["upperChest"]), pos[s + "Hand"] - pos["upperChest"]) for s in ARM], -1) * 100
    if clip.loops:
        n = len(x) - 1
        x = np.tile(x[:n], (int(np.ceil(3600 / n)) + 1, 1))[:3600]
    if np.ptp(x, 0).max() < 1e-3:
        return 1.0
    best = 0.0
    for lag in range(2 * FPS, min(60 * FPS, len(x) - 10 * FPS), 3):
        a, b = x[:-lag] - x[:-lag].mean(0), x[lag:] - x[lag:].mean(0)
        d = np.sqrt(np.sum(a * a) * np.sum(b * b))
        best = max(best, float(np.sum(a * b) / d) if d > 0 else 0)
    return best


# MARK: pictures

class Mannequin:
    """The test humanoid's mesh, posed and drawn flat-shaded, with a depth for every pixel."""

    def __init__(self):
        g, binary = rig.build()
        names = [n["name"] for n in g["nodes"]]
        self.joints = [names[i] for i in g["skins"][0]["joints"]]
        parent = {c: i for i, n in enumerate(g["nodes"]) for c in n.get("children", [])}
        place = {}

        def at(i):
            t = np.array(g["nodes"][i].get("translation", [0, 0, 0]))
            return t + (at(parent[i]) if i in parent else 0)

        for i, n in enumerate(names):
            place[n] = at(i)
        self.rest = place
        # A chain bone hangs from the human bone above it (no springs here).
        self.owner = {}
        for j in self.joints:
            i = names.index(j)
            while names[i] not in REST:
                i = parent[i]
            self.owner[j] = names[i]
        pos, tri, col, who = [], [], [], []
        base = 0
        size = {5126: "<f4", 5123: "<u2", 5125: "<u4"}
        wide = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}

        def read(i):
            a = g["accessors"][i]
            v = g["bufferViews"][a["bufferView"]]
            return np.frombuffer(binary, size[a["componentType"]], a["count"] * wide[a["type"]],
                                 v["byteOffset"]).reshape(a["count"], -1)

        for mesh in g["meshes"]:
            for p in mesh["primitives"]:
                at_ = p["attributes"]
                v = read(at_["POSITION"]).astype(float)
                pos.append(v)
                who.append(read(at_["JOINTS_0"])[:, 0])  # the skirt's blend matters only with springs
                t = read(p["indices"]).reshape(-1, 3).astype(int) + base
                tri.append(t)
                c = np.array(g["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorFactor"][:3]) ** (1 / 2.2)
                col.append(np.repeat(c[None], len(t), 0))
                base += len(v)
        self.v, self.t, self.c, self.j = map(np.concatenate, (pos, tri, col, who))

    def draw(self, rot, hips, view, size=(200, 340)):
        """One frame seen from `view` degrees round her (0: in front of her, + towards her left)."""
        pos, turn = joints_at(rot[None], hips[None])
        out = np.empty_like(self.v)
        for k, name in enumerate(self.joints):
            m = self.j == k
            o = self.owner[name]
            out[m] = q_act(np.repeat(turn[o], m.sum(), 0), self.v[m] - REST[o]) + pos[o][0]
        a = np.radians(view)
        right, toward = np.array([np.cos(a), 0, -np.sin(a)]), np.array([np.sin(a), 0, np.cos(a)])
        w, h = size
        scale = h / 1.85
        x, y, z = w / 2 + out @ right * scale, h - 0.06 * h - out[:, 1] * scale, out @ toward
        tri = self.t
        n = np.cross(out[tri[:, 1]] - out[tri[:, 0]], out[tri[:, 2]] - out[tri[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        light = right * 0.35 + toward * 0.8 + np.array([0, 0.5, 0])
        shade = 0.62 + 0.38 * np.abs(n @ (light / np.linalg.norm(light)))
        colour = np.clip(self.c * shade[:, None], 0, 1) * 255
        # Whole faces sorted far to near let a long thigh face win over the skirt panel in front of it.
        W, H = w * 2, h * 2
        img = np.full((H, W, 3), (244.0, 243.0, 240.0))
        img[int(2 * (h - 0.06 * h))] = (205, 203, 198)
        depth = np.full((H, W), -np.inf)
        X, Y = 2 * x[tri], 2 * y[tri]
        Z = z[tri]
        area = (X[:, 1] - X[:, 0]) * (Y[:, 2] - Y[:, 0]) - (X[:, 2] - X[:, 0]) * (Y[:, 1] - Y[:, 0])
        x0, x1 = np.clip(np.floor(X.min(1)), 0, W).astype(int), np.clip(np.ceil(X.max(1)) + 1, 0, W).astype(int)
        y0, y1 = np.clip(np.floor(Y.min(1)), 0, H).astype(int), np.clip(np.ceil(Y.max(1)) + 1, 0, H).astype(int)
        for i in np.nonzero((np.abs(area) > 1e-6) & (x1 > x0) & (y1 > y0))[0]:
            px, py = np.arange(x0[i], x1[i]) + 0.5, np.arange(y0[i], y1[i])[:, None] + 0.5
            (ax, bx, cx), (ay, by, cy) = X[i], Y[i]
            v = ((px - ax) * (cy - ay) - (cx - ax) * (py - ay)) / area[i]
            u = ((bx - ax) * (py - ay) - (px - ax) * (by - ay)) / area[i]
            near = Z[i, 0] + v * (Z[i, 1] - Z[i, 0]) + u * (Z[i, 2] - Z[i, 0])
            there = (slice(y0[i], y1[i]), slice(x0[i], x1[i]))
            hit = (v >= 0) & (u >= 0) & (u + v <= 1) & (near > depth[there])
            depth[there][hit] = near[hit]
            img[there][hit] = colour[i]
        return Image.fromarray(img.astype(np.uint8)).resize((w, h), Image.LANCZOS)


def at_time(clip, t):
    i = t * FPS
    n = len(clip.rot) - 1
    i = i % n if clip.loops else min(i, n)
    return clip.rot[int(i)], clip.hips[int(i)]


def strip(body, pairs, times, path, size=(170, 290)):
    """Rows of the same moments: each pair's (label, clip) from the front and from her left side."""
    w, h = size
    rows = [(f"{label}, {where}", clip, view) for label, clip in pairs for where, view in (("front", 0), ("side", 75))]
    top = 32  # the row's label, and under it each picture's time
    sheet = Image.new("RGB", (w * len(times), (h + top) * len(rows)), "white")
    d = ImageDraw.Draw(sheet)
    for r, (label, clip, view) in enumerate(rows):
        d.text((4, r * (h + top) + 3), label, fill="black")
        for c, t in enumerate(times):
            sheet.paste(body.draw(*at_time(clip, t), view, size), (c * w, r * (h + top) + top))
            d.text((c * w + w // 2 - 14, r * (h + top) + 18), f"{t:.2f} s", fill=(110, 110, 110))
    sheet.save(path, optimize=True)


def video(body, pairs, seconds, path, size=(240, 400), fps=15):
    w, h = size
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s",
           f"{w * len(pairs)}x{h + 20}", "-r", str(fps), "-i", "-", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "26",
           str(path)]
    out = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for i in range(int(seconds * fps)):
        frame = Image.new("RGB", (w * len(pairs), h + 20), "white")
        d = ImageDraw.Draw(frame)
        for k, (label, clip) in enumerate(pairs):
            d.text((k * w + 6, 4), label, fill="black")
            frame.paste(body.draw(*at_time(clip, i / fps), 20, size), (k * w, 20))
        out.stdin.write(frame.tobytes())
    out.stdin.close()
    if out.wait():
        raise RuntimeError("ffmpeg failed")


# MARK: the five judged first (the lead's order, 2026-12-22)

STILLS = ("rest", "handsFront", "handOnHip")
SEEDS = (1, 7, 42)
SPINE_ADDED = ("spine", "chest", "upperChest", "neck", "head")
RIGHT_ARM = ("rightUpperArm", "rightLowerArm", "rightHand")


def fitted(folder):
    """Each clip as fitted to her. The seconds are ours: the source breathes 48 times a minute (its plain idle holds two
    breaths in 2.5 s), and MOTION_SPEC allows 12-20."""
    slouch = retarget(Path(folder) / "Idle.glb", "Idle")

    def fit(name, seconds=None):
        clip = retarget(Path(folder) / f"{name}.glb", name)
        clip = close_loop(posture(clip, slouch) if clip.source["kind"] == "ual" else clip)
        return plant(stretch(clip, seconds) if seconds else clip)

    clips = {"Idle": fit("Idle", 8.0), "Talk": fit("Talk", 3.6),
             "Think": touch(fit("Think", 16.0), "right", (-0.012, -0.118, 0.098)),        # fingertips at her chin
             "Laugh": touch(fit("Laugh"), "right", (0.0, -0.065, 0.125), along=0.07),     # the palm before her mouth
             "Wave": fit("Wave"), "WaveSmall": fit("WaveSmall")}
    soft = tame(clips["Wave"], ("leftUpperArm", "leftLowerArm", "leftHand"), 0.35)
    soft = tame(tame(soft, ("spine", "chest", "upperChest"), 0.35), RIGHT_ARM, 0.45)
    for bone in ("spine", "chest"):  # and most of the lean off
        soft.rot[:, B[bone]] = q_slerp(np.array([0, 0, 0, 1.0]), soft.rot[:, B[bone]], 0.4)
    soft.name = "Wave toned down"
    clips["Wave toned down"] = soft
    return clips


def pairs(folder, dump):
    """{clip: (seconds shown, [(label, one Clip per seed), ...])}: today's motion first, under the same live layers."""
    tracks = {t["name"]: t for t in json.loads(Path(dump).read_text())}
    stills = {n: angles_of(tracks["clip/" + n])[0][0] for n in STILLS}
    clips = fitted(folder)
    live = {k: layers_of(t, stills) for k, t in tracks.items() if k.split("/")[0] in ("idle", "thinking", "talking")}

    def today(kind):
        return [formula(tracks[f"{kind}/{s}"], kind) for s in SEEDS]

    def over(clip, seconds):
        return [gesture(clip, *live[f"idle/{s}"], stills["rest"], seconds, 0.6, 0.55, added=SPINE_ADDED) for s in SEEDS]

    waves = [("today wave", over(formula(tracks["clip/wave"], "wave"), 2.6))] + [
        ("clip " + n, over(clips[n], 2.6)) for n in ("Wave", "Wave toned down", "WaveSmall")]
    return {
        "idle": (16, [("today idle", today("idle")),
                      ("clip Idle", [breathing(clips["Idle"], *live[f"idle/{s}"], "Idle") for s in SEEDS])]),
        "talk": (7.2, [("today talking", today("talking")),
                       ("clip Talk", [layered(clips["Talk"], *live[f"talking/{s}"], "Talk") for s in SEEDS])]),
        "wave": (3.6, waves),
        "laugh": (4.0, [("today laughing (idle: no body motion exists)", [
            Clip("idle", c.rot[:120], c.hips[:120], loops=False) for c in today("idle")]),
                        ("clip Laugh", over(clips["Laugh"], 3.0))]),
        "think": (8, [("today thinking", today("thinking")),
                      ("clip Think", [layered(clips["Think"], *live[f"thinking/{s}"], "Think") for s in SEEDS])]),
    }


COLUMNS = [("skate_p95", "skate p95 cm/s"), ("skate_max", "skate max cm/s"), ("jerk_rms", "jerk rms m/s3"),
           ("jerk_max", "jerk max m/s3"), ("alive", "bones moving"), ("hands_cm_s", "hands cm/s"),
           ("off_hinge", "elbow off hinge deg"), ("wrist_max", "wrist bend deg"), ("in_torso", "in torso cm"),
           ("in_head", "in head cm"), ("in_skirt", "hand in skirt cm"), ("in_leg_out", "leg out of skirt cm"), ("hand_in_hand", "hand in hand mm (bar 3)"),
           ("repeat", "repeat body"),
           ("repeat_hands", "repeat hands")]


def table(judged, figure=None):
    lines = ["| motion | " + " | ".join(t for _, t in COLUMNS) + " |", "|---" * (len(COLUMNS) + 1) + "|"]
    for _, rows in judged.values():
        for label, runs in rows:
            m = [measure(c, figure) for c in runs]
            cells = []
            for key, _ in COLUMNS:
                if key not in m[0]:
                    cells.append("-")
                    continue
                worst = max(x[key] for x in m)
                mean = float(np.mean([x[key] for x in m]))
                short = key.startswith("repeat") and len(runs[0].rot) < 20 * FPS  # too short to repeat
                value = worst if key.endswith("max") or key.startswith(("in_", "repeat", "off_", "hand_in")) else mean
                cells.append("-" if short else f"{value:.2f}" if key in ("alive", "repeat", "repeat_hands") else f"{value:.1f}")
            lines.append(f"| {label} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


def ran(dump, model):
    """The table for each kind of run in a dump (idle, thinking, talking), with her fingers as they were."""
    import motion_import as mi
    from beats import fingers
    from figure import Figure
    figure = Figure(model)
    mi.use_body(figure.joints)
    judged = {}
    for t in json.loads(Path(dump).read_text()):
        kind = t["name"].split("/")[0]
        if kind == "clip":
            continue
        clip = formula(t, kind)
        if t.get("fingers"):
            rows = [fingers(figure, {"left": f[:3], "right": f[3:]}) for f in t["fingers"]]
            clip.source["fingers"] = {b: np.stack([r[b] for r in rows]) for b in rows[0]}
        judged.setdefault(kind, []).append(clip)
    return table({k: (0, [(k, runs)]) for k, runs in judged.items()}, figure)


def main(argv):
    if len(argv) == 4 and argv[1] == "--run":
        print(ran(argv[2], argv[3]))
        return 0
    if len(argv) != 4:
        print(__doc__)
        return 2
    judged = pairs(argv[1], argv[2])
    out = Path(argv[3])
    out.mkdir(parents=True, exist_ok=True)
    print(table(judged))
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        for done in [pool.submit(picture, kind, [(label, runs[0]) for label, runs in rows], seconds, out / name)
                     for kind in ("video", "strip") for name, (seconds, rows) in judged.items()]:
            done.result()
    return 0


def picture(kind, first, seconds, path):
    if kind == "strip":
        strip(Mannequin(), first, [seconds * (k + 0.5) / 10 for k in range(10)], path.with_suffix(".png"), (136, 232))
    else:
        video(Mannequin(), first, seconds, path.with_suffix(".mp4"))


if __name__ == "__main__":
    sys.exit(main(sys.argv))
