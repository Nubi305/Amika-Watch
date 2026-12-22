#!/usr/bin/env python3
"""Motion clips from skeleton-only GLB files, fitted to her: the retarget, on the CPU (docs/briefs/motion-clips.md).

Reads a clip (glTF binary, one animation, any of the two CC0 skeletons in SKELETONS), and gives each frame as rotations
of MotionBone in MotionDirector's space: about the model's own axes, the T-pose the identity (MotionTypes.swift). It is
the inverse of MotionRetarget.local: turn = (the bone's model-space rotation now) x (its rest, inverted), then made
local by taking the parent's turn off.

A standing clip is then fitted to an adult woman's proportions (make_test_humanoid.JOINTS): the hips' travel is scaled
to her leg length, each foot is planted where the clip keeps it on average, turned out a little, and the legs are
solved from the hips to it, so the feet cannot slide in the clip itself.

Only numbers are read from the file: no mesh, texture or other file it names.
"""
from __future__ import annotations

import json
import struct
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_test_humanoid import JOINTS  # noqa: E402

FPS = 30
BONES = ["hips", "spine", "chest", "upperChest", "neck", "head", "leftEye", "rightEye",
         "leftShoulder", "leftUpperArm", "leftLowerArm", "leftHand",
         "rightShoulder", "rightUpperArm", "rightLowerArm", "rightHand",
         "leftUpperLeg", "leftLowerLeg", "leftFoot", "rightUpperLeg", "rightLowerLeg", "rightFoot"]
B = {n: i for i, n in enumerate(BONES)}
PARENT = {n: p for n, p, _ in JOINTS}
REST = {n: np.array(p) for n, _, p in JOINTS}

# Fingers are not MotionBones: a clip's are kept beside it, for the pictures (pose_sheet.py). UAL's joint -> VRM's name.
FINGERS = {f"{f}_0{i + 1}_{s[0]}": s + name + part for s in ("left", "right") for f, name, parts in (
    ("thumb", "Thumb", ("Metacarpal", "Proximal", "Distal")), ("index", "Index", ("Proximal", "Intermediate", "Distal")),
    ("middle", "Middle", ("Proximal", "Intermediate", "Distal")), ("ring", "Ring", ("Proximal", "Intermediate", "Distal")),
    ("pinky", "Little", ("Proximal", "Intermediate", "Distal"))) for i, part in enumerate(parts)}


def use_body(joints):
    """Fit clips to another body from here on: {bone: its joint at rest, metres}. Call it before retarget."""
    REST.update({n: np.asarray(p, float) for n, p in joints.items() if n in REST})


# Her bones -> the clip's joint, or (joint, joint, share): the turn that share of the way from the first to the second.
SKELETONS = {
    "ual": {  # Quaternius Universal Animation Library, as OpenSakura names its joints
        "hips": "pelvis", "spine": "spine_01", "chest": "spine_02", "upperChest": "spine_03", "neck": "neck_01",
        "head": "Head", "leftShoulder": "clavicle_l", "leftUpperArm": "upperarm_l", "leftLowerArm": "lowerarm_l",
        "leftHand": "hand_l", "rightShoulder": "clavicle_r", "rightUpperArm": "upperarm_r",
        "rightLowerArm": "lowerarm_r", "rightHand": "hand_r", "leftUpperLeg": "thigh_l", "leftLowerLeg": "calf_l",
        "leftFoot": "foot_l", "rightUpperLeg": "thigh_r", "rightLowerLeg": "calf_r", "rightFoot": "foot_r"},
    "kaykit": {  # KayKit Character Animations: one chest, no neck, no collar bones
        "hips": "hips", "spine": "spine", "chest": ("spine", "chest", 0.5), "upperChest": "chest",
        "neck": ("chest", "head", 0.4), "head": "head", "leftShoulder": "chest", "leftUpperArm": "upperarm.l",
        "leftLowerArm": "lowerarm.l", "leftHand": "hand.l", "rightShoulder": "chest", "rightUpperArm": "upperarm.r",
        "rightLowerArm": "lowerarm.r", "rightHand": "hand.r", "leftUpperLeg": "upperleg.l",
        "leftLowerLeg": "lowerleg.l", "leftFoot": "foot.l", "rightUpperLeg": "upperleg.r",
        "rightLowerLeg": "lowerleg.r", "rightFoot": "foot.r"},
}


# MARK: quaternions, (..., 4) arrays as x y z w

def q_mul(a, b):
    ax, ay, az, aw = np.moveaxis(np.asarray(a, float), -1, 0)
    bx, by, bz, bw = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def q_inv(q):
    return np.asarray(q, float) * np.array([-1, -1, -1, 1.0])


def q_act(q, v):
    q, v = np.asarray(q, float), np.asarray(v, float)
    t = 2 * np.cross(q[..., :3], np.broadcast_to(v, q.shape[:-1] + (3,)))
    return v + q[..., 3:] * t + np.cross(q[..., :3], t)


def q_unit(q):
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def q_slerp(a, b, u):
    a, b = np.broadcast_arrays(np.asarray(a, float), np.asarray(b, float))
    d = np.sum(a * b, -1, keepdims=True)
    b = np.where(d < 0, -b, b)
    d = np.clip(np.abs(d), 0, 1)
    th = np.arccos(d)
    s = np.sin(th)
    u = np.asarray(u, float)
    u = u[..., None] if u.ndim else u
    near = s < 1e-6
    s = np.where(near, 1, s)
    return q_unit(np.where(near, a + (b - a) * u, (np.sin((1 - u) * th) * a + np.sin(u * th) * b) / s))


def q_axis(axis, degrees):
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    h = np.radians(np.asarray(degrees, float)) / 2
    return np.concatenate([a * np.sin(h)[..., None], np.cos(h)[..., None]], -1)


def q_between(a, b):
    """The shortest turn that takes direction a to direction b."""
    a = a / np.linalg.norm(a, axis=-1, keepdims=True)
    b = b / np.linalg.norm(b, axis=-1, keepdims=True)
    a, b = np.broadcast_arrays(a, b)
    return q_unit(np.concatenate([np.cross(a, b), 1 + np.sum(a * b, -1, keepdims=True)], -1))


def angle(a, b):
    """Degrees between two rotations."""
    return np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(a * b, -1)), 0, 1)))


def from_angles(pitch, yaw, roll):
    """BoneAngles.quaternion: yaw, then pitch, then roll."""
    return q_mul(q_mul(q_axis([0, 1, 0], yaw), q_axis([1, 0, 0], pitch)), q_axis([0, 0, 1], roll))


def to_angles(q):
    """The same rotation as pitch, yaw, roll in degrees."""
    x, y, z, w = np.moveaxis(q, -1, 0)
    pitch = np.arcsin(np.clip(2 * (w * x - y * z), -1, 1))
    yaw = np.arctan2(2 * (x * z + w * y), 1 - 2 * (x * x + y * y))
    roll = np.arctan2(2 * (x * y + w * z), 1 - 2 * (x * x + z * z))
    return np.degrees(np.stack([pitch, yaw, roll], -1))


# MARK: a clip, in her space

@dataclass
class Clip:
    name: str
    rot: np.ndarray            # (frames, bones, 4): each bone's local turn
    hips: np.ndarray           # (frames, 3): the hips' offset from rest, metres
    loops: bool = True
    stroke: float = 0.0
    source: dict = field(default_factory=dict)

    @property
    def length(self):
        """Seconds. A loop's last frame is its first again, so it is not counted twice."""
        return (len(self.rot) - 1) / FPS


def joints_at(rot, hips):
    """Model-space positions (frames, joint name -> (frames, 3)) and turns of her bones."""
    pos, turn = {}, {}
    for name, parent, _ in JOINTS:
        local = rot[:, B[name]] if name in B else np.array([0, 0, 0, 1.0])
        if parent is None:
            pos[name] = REST[name] + hips
            turn[name] = rot[:, B[name]]
        else:
            pos[name] = pos[parent] + q_act(turn[parent], REST[name] - REST[parent])
            turn[name] = q_mul(turn[parent], local)
    return pos, turn


def read_glb(path):
    data = Path(path).read_bytes()
    magic, _, _ = struct.unpack("<III", data[:12])
    if magic != 0x46546C67:
        raise ValueError(f"{path}: not a GLB file")
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + n]), data[20 + n + 8:]


def _accessor(g, binary, i):
    a = g["accessors"][i]
    v = g["bufferViews"][a["bufferView"]]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    if a["componentType"] != 5126 or v.get("byteStride", width * 4) != width * 4:
        raise ValueError("only tightly packed floats are read")
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(binary, "<f4", a["count"] * width, start).reshape(a["count"], width).astype(float)


def world_of(g, binary, animation, times):
    """Every node's model-space rotation and place at `times` (None: at rest)."""
    nodes = g["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    tracks = {}
    if times is not None:
        for ch in animation["channels"]:
            s = animation["samplers"][ch["sampler"]]
            if s.get("interpolation", "LINEAR") != "LINEAR":
                raise ValueError("only linear tracks are read")
            tracks[ch["target"]["node"], ch["target"]["path"]] = (
                _accessor(g, binary, s["input"])[:, 0], _accessor(g, binary, s["output"]))
    count = 1 if times is None else len(times)

    def track(i, path, default):
        if (i, path) not in tracks:
            return np.repeat(np.array(nodes[i].get(path, default), float)[None], count, 0)
        keys, values = tracks[i, path]
        k = np.clip(np.searchsorted(keys, times, "right") - 1, 0, max(0, len(keys) - 2))
        k1 = np.minimum(k + 1, len(keys) - 1)
        u = np.clip((times - keys[k]) / np.maximum(keys[k1] - keys[k], 1e-9), 0, 1)
        if path == "rotation":
            return q_slerp(q_unit(values[k]), q_unit(values[k1]), u)
        return values[k] + (values[k1] - values[k]) * u[:, None]

    done = {}

    def world(i):
        if i not in done:
            r, t = q_unit(track(i, "rotation", [0, 0, 0, 1])), track(i, "translation", [0, 0, 0])
            if i in parent:
                pr, pt = world(parent[i])
                r, t = q_mul(pr, r), pt + q_act(pr, t)
            done[i] = (r, t)
        return done[i]

    return {n["name"]: world(i) for i, n in enumerate(nodes)}


def retarget(path, name, loops=True, stroke=0.0):
    """The clip on her bones, legs still as the source has them."""
    g, binary = read_glb(path)
    kind = "ual" if any(n["name"] == "pelvis" for n in g["nodes"]) else "kaykit"
    names = SKELETONS[kind]
    animation = g["animations"][0]
    length = max(g["accessors"][s["input"]]["max"][0] for s in animation["samplers"])
    times = np.arange(int(round(length * FPS)) + 1) / FPS
    rest, now = world_of(g, binary, None, None), world_of(g, binary, animation, times)

    def joint_turn(joint):
        if isinstance(joint, tuple):
            return q_slerp(joint_turn(joint[0]), joint_turn(joint[1]), joint[2])
        return q_unit(q_mul(now[joint][0], q_inv(rest[joint][0])))

    turns = {b: joint_turn(j) for b, j in names.items()}
    rot = np.zeros((len(times), len(BONES), 4))
    rot[..., 3] = 1
    for b in BONES:
        if b in turns:
            above = turns[PARENT[b]] if PARENT[b] else np.array([0, 0, 0, 1.0])
            rot[:, B[b]] = q_unit(q_mul(q_inv(above), turns[b]))
    hip, ankle = names["leftUpperLeg"], names["leftFoot"]
    leg = rest[hip][1][0, 1] - rest[ankle][1][0, 1]
    size = (REST["leftUpperLeg"][1] - REST["leftFoot"][1]) / leg
    hips = (now[names["hips"]][1] - rest[names["hips"]][1]) * size
    feet = {s: (now[names[s + "Foot"]][1] - np.array([0, rest[ankle][1][0, 1], 0])) * size for s in ("left", "right")}
    fingers = {}
    for joint, bone in FINGERS.items():
        if joint in now:
            n = int(joint[-3])
            side = "left" if joint.endswith("l") else "right"
            above = names[side + "Hand"] if n == 1 else f"{joint[:-3]}{n - 1}{joint[-2:]}"
            fingers[bone] = q_unit(q_mul(q_inv(joint_turn(above)), joint_turn(joint)))
    return Clip(name, continuous(rot), hips, loops, stroke, dict(kind=kind, feet=feet, fingers=fingers, foot_turn={
        s: turns[s + "Foot"] for s in ("left", "right")}))


def continuous(rot):
    """The same rotations with the signs chosen so neighbouring frames are near."""
    rot = rot.copy()
    for i in range(1, len(rot)):
        flip = np.sum(rot[i] * rot[i - 1], -1) < 0
        rot[i][flip] *= -1
    return rot


SPINE = ["hips", "spine", "chest", "upperChest", "neck", "head"]


def posture(clip, slouch):
    """The clip without the source character's standing slouch: `slouch` is that library's plain idle, whose average
    turn of each spine bone is taken off, so she stands upright and what the clip itself does with her back and head
    (a laugh's lean, a thinking tilt) stays. Her arms keep the directions the clip gives them."""
    rot = clip.rot.copy()
    _, was = joints_at(rot, clip.hips)
    for bone in SPINE:
        q = slouch.rot[:, B[bone]]
        mean = q_unit(np.sum(q * np.sign(np.sum(q * q[0], -1, keepdims=True)), 0))
        rot[:, B[bone]] = q_mul(rot[:, B[bone]], q_inv(mean))
    _, now = joints_at(rot, clip.hips)
    for side in ("left", "right"):
        rot[:, B[side + "UpperArm"]] = q_mul(q_inv(now[side + "Shoulder"]), was[side + "UpperArm"])
    return Clip(clip.name, continuous(q_unit(rot)), clip.hips, clip.loops, clip.stroke, clip.source)


def tame(clip, bones, k):
    """`bones` swing `k` times as far about their own average: a hail across a field becomes a wave across a room."""
    rot = clip.rot.copy()
    for bone in bones:
        q = rot[:, B[bone]]
        mean = q_unit(np.sum(q * np.sign(np.sum(q * q[0], -1, keepdims=True)), 0))
        rot[:, B[bone]] = q_slerp(np.broadcast_to(mean, q.shape), q, k)
    return Clip(clip.name, continuous(rot), clip.hips, clip.loops, clip.stroke, clip.source)


def close_loop(clip):
    """A loop whose last frame is its first: what is left over at the end is taken off evenly along the clip."""
    n = len(clip.rot) - 1
    u = np.arange(n + 1) / n
    left = q_mul(q_inv(clip.rot[-1]), clip.rot[0])
    rot = np.stack([q_mul(clip.rot[:, b], q_slerp(np.array([0, 0, 0, 1.0]), left[b], u)) for b in range(len(BONES))], 1)
    hips = clip.hips + (clip.hips[0] - clip.hips[-1]) * u[:, None]
    return Clip(clip.name, continuous(q_unit(rot)), hips, True, clip.stroke, clip.source)


def stretch(clip, seconds):
    """The same clip played in `seconds`."""
    n = int(round(seconds * FPS))
    x = np.arange(n + 1) / n * (len(clip.rot) - 1)
    i = np.minimum(x.astype(int), len(clip.rot) - 2)
    u = x - i
    rot = np.stack([q_slerp(clip.rot[i, b], clip.rot[i + 1, b], u) for b in range(len(BONES))], 1)
    hips = clip.hips[i] + (clip.hips[i + 1] - clip.hips[i]) * u[:, None]
    source = dict(clip.source, feet={k: v[i] + (v[i + 1] - v[i]) * u[:, None] for k, v in clip.source["feet"].items()},
                  fingers={k: q_slerp(v[i], v[i + 1], u) for k, v in clip.source.get("fingers", {}).items()})
    return Clip(clip.name, continuous(rot), hips, clip.loops, clip.stroke * seconds / clip.length, source)


def plant(clip, half_stance=0.078, toe_out=9.0, drop=0.002):
    """Both feet flat on the floor and still, the knees soft: the hips keep the clip's travel, the legs are solved."""
    hips = clip.hips.copy()
    # The hips ride over the middle of her stance, and low enough that the knees never lock.
    hips -= [np.mean(hips[:, 0]), np.max(hips[:, 1]) + drop, np.mean(hips[:, 2])]
    feet = clip.source["feet"]
    lead = float(np.mean(feet["left"][:, 2] - feet["right"][:, 2]))  # one foot a little ahead, as the clip stands
    lead = float(np.clip(lead, -0.06, 0.06))
    count = len(clip.rot)
    ankles = {s: np.broadcast_to([x * half_stance, REST[s + "Foot"][1], x * lead / 2], (count, 3))
              for s, x in (("left", 1), ("right", -1))}
    toes = {s: np.full(count, x * toe_out) for s, x in (("left", 1), ("right", -1))}
    return Clip(clip.name, legs(clip.rot, hips, ankles, toes), hips, clip.loops, clip.stroke, clip.source)


def legs(rot, hips, ankles, toes):
    """`rot` with both legs solved from the hips to `ankles` ({side: (frames, 3)}), each foot flat and turned `toes`
    ({side: degrees, + towards her left})."""
    rot = rot.copy()
    pos, turn = joints_at(rot, hips)
    for side in ("left", "right"):
        up, low, foot = side + "UpperLeg", side + "LowerLeg", side + "Foot"
        a = np.linalg.norm(REST[low] - REST[up])
        b = np.linalg.norm(REST[foot] - REST[low])
        line = ankles[side] - pos[up]
        d = np.linalg.norm(line, axis=-1)
        d = np.minimum(d, (a + b) * 0.9995)
        aim = line / np.linalg.norm(line, axis=-1, keepdims=True)
        # The knee bends forward, a little outward, in the plane of the leg and the toes.
        out = np.radians(toes[side])
        ahead = np.stack([np.sin(out), np.zeros_like(out), np.cos(out)], -1)
        front = ahead - aim * np.sum(aim * ahead, -1, keepdims=True)
        front /= np.linalg.norm(front, axis=-1, keepdims=True)
        cos_up = np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1)
        knee = pos[up] + aim * (a * cos_up)[:, None] + front * (a * np.sqrt(1 - cos_up ** 2))[:, None]

        def frame(direction, forward):
            """The turn that takes straight down to `direction` and keeps the front facing `forward`."""
            y = -direction / np.linalg.norm(direction, axis=-1, keepdims=True)
            x = np.cross(y, forward)
            x /= np.linalg.norm(x, axis=-1, keepdims=True)
            return from_matrix(np.stack([x, y, np.cross(x, y)], -1))

        ankle = pos[up] + aim * d[:, None]
        thigh, shin = frame(knee - pos[up], front), frame(ankle - knee, front)
        rot[:, B[up]] = q_mul(q_inv(turn["hips"]), thigh)
        rot[:, B[low]] = q_mul(q_inv(thigh), shin)
        rot[:, B[foot]] = q_mul(q_inv(shin), q_axis([0, 1, 0], toes[side]))
    return continuous(q_unit(rot))


def seated(rot, hips, ankles):
    """Her hips, let down as far as it takes for both feet to reach the floor with the knees still soft."""
    pos, _ = joints_at(rot, hips)
    need = np.full(len(rot), -1.0)
    for side in ("left", "right"):
        line = ankles[side] - pos[side + "UpperLeg"]
        leg = 0.9992 * (np.linalg.norm(REST[side + "LowerLeg"] - REST[side + "UpperLeg"])
                       + np.linalg.norm(REST[side + "Foot"] - REST[side + "LowerLeg"]))
        across = line[:, 0] ** 2 + line[:, 2] ** 2
        need = np.maximum(need, -line[:, 1] - np.sqrt(leg ** 2 - across))
    # Rounded off over 1 mm, so she sinks into it.
    return hips - np.stack([np.zeros(len(rot)), 0.001 * np.logaddexp(0, need / 0.001), np.zeros(len(rot))], -1)


def stand(rot, hips, feet):
    """`rot` and the hips, both feet where the first frame of the planted clip `feet` has them (MotionLegs in Swift: the
    live layers move her hips, and her legs follow from there)."""
    pos, turn = joints_at(feet.rot[:1], feet.hips[:1])
    n, ankles, toes = len(rot), {}, {}
    for side in ("left", "right"):
        ankles[side] = np.repeat(pos[side + "Foot"], n, 0)
        ahead = q_act(turn[side + "Foot"], np.array([0, 0, 1.0]))[0]
        toes[side] = np.full(n, np.degrees(np.arctan2(ahead[0], ahead[2])))
    hips = seated(rot, hips, ankles)
    return legs(rot, hips, ankles, toes), hips


def from_matrix(m):
    from_diag = np.stack([1 + m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2], 1 - m[..., 0, 0] + m[..., 1, 1] - m[..., 2, 2],
                          1 - m[..., 0, 0] - m[..., 1, 1] + m[..., 2, 2], 1 + m[..., 0, 0] + m[..., 1, 1] + m[..., 2, 2]], -1)
    x, y, z, w = np.moveaxis(np.sqrt(np.maximum(from_diag, 0)) / 2, -1, 0)
    q = np.stack([np.copysign(x, m[..., 2, 1] - m[..., 1, 2]), np.copysign(y, m[..., 0, 2] - m[..., 2, 0]),
                  np.copysign(z, m[..., 1, 0] - m[..., 0, 1]), w], -1)
    return q_unit(q)


HEAD_CENTRE = np.array([0, 0.1, 0])  # from the head joint, as make_test_humanoid draws her head


def touch(clip, side, at, along=0.1, point=None):
    """The hand rests where it means to: the arm is solved so that a point `along` metres from the wrist (or `point`, in
    the hand's own axes) lies, on average, at `at` (from the middle of her head, in the head's own axes, metres). The
    clip's movement about that average stays, and so does the hand's own direction. The source's head and arms are not
    her size, so without this a hand that covered the mouth stops 10 cm in front of it."""
    pos, turn = joints_at(clip.rot, clip.hips)
    sign = 1.0 if side == "left" else -1.0
    tip = pos[side + "Hand"] + q_act(turn[side + "Hand"], np.array([sign * along, 0, 0]) if point is None else point)
    middle = pos["head"] + q_act(turn["head"], HEAD_CENTRE)
    now = q_act(q_inv(turn["head"]), tip - middle).mean(0)
    return reach(clip, side, pos[side + "Hand"] + q_act(turn["head"], np.asarray(at) - now))


def reach(clip, side, wrist):
    """The arm solved so that the wrist is at `wrist` (frames, 3), the hand keeping its direction."""
    rot = clip.rot.copy()
    pos, turn = joints_at(rot, clip.hips)
    up, low, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
    a, b = np.linalg.norm(REST[low] - REST[up]), np.linalg.norm(REST[hand] - REST[low])
    line = wrist - pos[up]
    far = np.linalg.norm(line, axis=-1, keepdims=True)
    aim = line / far
    d = np.clip(far[:, 0], 0.09, (a + b) * 0.998)
    out = pos[low] - pos[up]
    out = out - aim * np.sum(out * aim, -1, keepdims=True)  # the elbow keeps to the side it was on
    out /= np.linalg.norm(out, axis=-1, keepdims=True)
    c = np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1)
    elbow = pos[up] + aim * (a * c)[:, None] + out * (a * np.sqrt(1 - c ** 2))[:, None]
    end = pos[up] + aim * d[:, None]
    upper = q_mul(q_between(pos[low] - pos[up], elbow - pos[up]), turn[up])
    fore = q_mul(q_between(pos[hand] - pos[low], end - elbow), turn[low])
    rot[:, B[up]] = q_mul(q_inv(turn[side + "Shoulder"]), upper)
    rot[:, B[low]] = q_mul(q_inv(upper), fore)
    rot[:, B[hand]] = q_mul(q_inv(fore), turn[hand])
    return Clip(clip.name, continuous(q_unit(rot)), clip.hips, clip.loops, clip.stroke, clip.source)
