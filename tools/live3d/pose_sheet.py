#!/usr/bin/env python3
"""Key poses with their timing, as pictures and joints, for drawing her 2D look from real motion
(docs/briefs/motion-clips.md, step 5).

    tools/her3d/make.py --design tools/her3d/standin --out standin.vrm     (the made-up stand-in; never her, D-009)
    pose_sheet.py standin.vrm CLIPS_FOLDER OUT                             (OpenSakura's clips, art/MOTION_SOURCES.md)

For each move OUT gets NAME.png (a column a key pose: whole body, waist up, both from the front) and NAME.json (each
key's time, every joint in metres and in the pictures' pixels, and every bone's local turn, fingers too).

A move starts and ends at rest, arms down. Its attack and release are ours, the middle is the clip's. A one-handed move
is one arm of the clip, the other left at rest.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
from figure import Figure  # noqa: E402
from motion_import import (B, BONES, FPS, REST, Clip, close_loop, from_angles, joints_at, plant, posture, q_act,  # noqa: E402
                           q_slerp, reach, retarget, to_angles, touch)

BODY = dict(size=(420, 800), middle=(0.0, 0.83), tall=1.76)
WAIST = dict(size=(420, 480), middle=(0.0, 1.27), tall=0.86)
ARM = ("Shoulder", "UpperArm", "LowerArm", "Hand")


@dataclass
class Move:
    name: str
    about: str
    clip: Clip                          # already fitted; the frames `first`...`last` are the move's middle
    first: int
    last: int
    arms: tuple = ("left", "right")     # the arms that move; the other stays at rest
    gain: float = 1.0                   # how far those arms swing about where the middle begins, against the clip
    attack: float = 0.5                 # seconds from rest to the middle, and back
    release: float = 0.6


def at_rest(frames=1):
    """Standing, arms down (MotionClip.rest's own angles), the fingers a little curled."""
    a = np.zeros((frames, len(BONES), 3))
    a[:, B["leftUpperArm"]], a[:, B["rightUpperArm"]] = (3, -22, -78), (3, 22, 78)
    a[:, B["leftLowerArm"]], a[:, B["rightLowerArm"]] = (0, -14, 0), (0, 14, 0)
    fingers = {}
    for bone in mi.FINGERS.values():
        sign = 1 if bone.startswith("left") else -1
        curl = 0 if "Thumb" in bone else 14 + 6 * ("Little" in bone) + 3 * ("Ring" in bone)
        fingers[bone] = np.repeat(from_angles(0.0, 0.0, -sign * float(curl))[None], frames, 0)
    return mi.from_angles(*np.moveaxis(a, -1, 0)), fingers


def ease(u):
    u = np.clip(u, 0, 1)
    return u ** 3 * (u * (u * 6 - 15) + 10)


def played(move):
    """The whole move, rest to rest: a Clip with its fingers. The hand's turn follows its arm by 60 ms."""
    c, n = move.clip, move.last - move.first
    head, tail = int(round(move.attack * FPS)), int(round(move.release * FPS))
    count = head + n + tail + 1
    i = np.clip(np.arange(count) - head, 0, n) + move.first
    t = np.arange(count)

    def weight(late=0.0):
        k = late * FPS
        return ease((t - k) / head) * (1 - ease((t - head - n - k * 0.5) / (tail - k * 0.5)))

    rest, soft = at_rest(count)
    rot = rest.copy()
    for bone in BONES:
        side = "left" if bone.startswith("left") else "right" if bone.startswith("right") else None
        part = bone[len(side):] if side else bone
        if side and part in ARM and side not in move.arms:
            continue
        q = c.rot[i, B[bone]]
        if side and part in ARM and move.gain != 1:
            q = q_slerp(np.broadcast_to(c.rot[move.first, B[bone]], q.shape), q, np.full(count, move.gain))
        rot[:, B[bone]] = q_slerp(rest[:, B[bone]], q, weight(0.06 if part == "Hand" else 0.0))
    fingers = {b: q_slerp(soft[b], c.source["fingers"][b][i], weight(0.08))
               if b.startswith(move.arms) and b in c.source["fingers"] else soft[b] for b in soft}
    feet = {s: np.repeat([[x * REST["leftFoot"][0], 0.0, 0.0]], count, 0) for s, x in (("left", 1), ("right", -1))}
    hips = c.hips[i] * weight()[:, None]
    return plant(Clip(move.name, mi.continuous(rot), hips, False, source=dict(feet=feet, fingers=fingers)), REST["leftFoot"][0])


def landmarks(figure):
    """Her chin and mouth, from the middle of her head, off the drawn face itself."""
    middle = REST["head"] + mi.HEAD_CENTRE
    of = lambda name: figure.v[np.isin(np.arange(len(figure.v)), figure.t[figure.p == figure.parts.index(name)])]  # noqa: E731
    mouth, skin = of("MouthLine").mean(0) - middle, of("Skin") - middle
    front = skin[(np.abs(skin[:, 0]) < 0.01) & (skin[:, 2] > mouth[2] - 0.035)]
    return front[np.argmin(front[:, 1])], mouth


def finger_point(clip, bone, joints):
    """Where a finger joint is in the hand's own axes, the clip's fingers bent as they are on average."""
    side = "left" if bone.startswith("left") else "right"
    stem = bone[:-len("Intermediate")] if bone.endswith("Intermediate") else bone[:-len("Distal")]
    chain = [stem + p for p in ("Proximal", "Intermediate", "Distal")]
    place, turn, before = np.zeros(3), np.array([0, 0, 0, 1.0]), joints[side + "Hand"]
    for b in chain[:chain.index(bone) + 1]:
        place = place + q_act(turn, joints[b] - before)
        turn, before = mi.q_mul(turn, clip.source["fingers"][b][0]), joints[b]
    return place


def moves(folder, figure):
    """The first sheets the lead asked for: Talk's separate moves, Think and Laugh."""
    chin, mouth = landmarks(figure)
    slouch = retarget(Path(folder) / "Idle.glb", "Idle")

    def fit(name):
        return close_loop(posture(retarget(Path(folder) / f"{name}.glb", name), slouch))

    talk, think, laugh = fit("Talk"), fit("Think"), fit("Laugh")
    was, _ = joints_at(think.rot, think.hips)
    # The side of the bent forefinger comes to rest just under and before her chin.
    think = touch(think, "right", chin + [-0.004, -0.014, 0.012],
                  point=finger_point(think, "rightIndexIntermediate", figure.joints))
    now, _ = joints_at(think.rot, think.hips)
    think = reach(think, "left", now["leftHand"] + now["rightLowerArm"] - was["rightLowerArm"])  # still under that elbow
    # The forefinger, the hand's upper edge, at her lips: the mouth is hidden, the nose is not.
    laugh = touch(laugh, "right", mouth + [0.0, -0.004, 0.026], point=finger_point(laugh, "rightIndexIntermediate", figure.joints))
    return [
        Move("talk_both_hands", "both hands come up open before her waist, palms in, and lift", talk, 0, 18, gain=1.2),
        Move("talk_left_lifts", "her left hand lifts across her chest", talk, 33, 54, ("left",), 1.9),
        Move("talk_right_presses", "her right hand presses down and comes back", talk, 48, 66, ("right",), 1.9),
        Move("think", "hand to her chin, the other under the elbow, head tilted", think, 0, 72, attack=0.8, release=0.8),
        Move("laugh", "hand up to her mouth, shoulders and head bobbing", laugh, 0, 60, attack=0.55, release=0.7),
    ]


def keyed(move, clip):
    """The key poses: rest, half way up, the middle's start, its turning points, half way down."""
    pos, _ = joints_at(clip.rot, clip.hips)
    a, n = int(round(move.attack * FPS)), move.last - move.first
    end, last = a + n, len(clip.rot) - 1
    keys = [("rest", 0), ("coming up", int(a * 0.55))]
    if move.name == "laugh":
        y = pos["head"][a:end + 1, 1]
        low = int(np.argmin(y[4:n // 2])) + 4
        high = low + int(np.argmax(y[low:low + 12]))  # the top of that same bob
        keys += [("hand arrives", a), ("bob, low", a + low), ("bob, high", a + high)]
        stroke = a
    elif move.name == "think":
        stroke = a
        keys += [("hand arrives", a), ("held", a + n // 2)]
    else:
        hand = sum(np.linalg.norm(pos[s + "Hand"][a:end + 1] - pos[s + "Hand"][a], axis=-1) for s in move.arms)
        stroke = a + max(2, int(np.argmax(hand)))
        keys += [("ready", a), ("stroke", stroke)] + ([("after", end)] if end - stroke >= 3 else [])
    keys.append(("going down", end + int((last - end) * 0.45)))
    return keys, stroke / FPS


def pixel(p, view):
    """Where a point falls in a front picture drawn with BODY or WAIST."""
    (w, h), (mx, my) = view["size"], view["middle"]
    k = h / view["tall"]
    return [round(float(w / 2 + (p[0] - mx) * k), 1), round(float(h / 2 - (p[1] - my) * k), 1)]


def turns_at(clip, k):
    return {b: clip.rot[k, B[b]] for b in BONES} | {b: q[k] for b, q in clip.source["fingers"].items()}


def sheet(model, move, out):
    figure = Figure(model)
    mi.use_body(figure.joints)
    clip = played(move)
    keys, stroke = keyed(move, clip)
    return page(model, figure, clip, keys, stroke, move.name, move.about, out, arms=list(move.arms),
                clip=move.clip.name + ".glb", clip_frames=[move.first, move.last])


def page(model, figure, made, keys, stroke, name, about, out, across=0.0, **more):
    """One sheet: NAME.png and NAME.json, a column for each of `keys` [(label, frame)] of `made`,
    the pictures centred `across` metres towards her left."""
    whole, waist = (dict(v, middle=(across, v["middle"][1])) for v in (BODY, WAIST))
    w, top = whole["size"][0], 58
    img = Image.new("RGB", (w * len(keys), top + whole["size"][1] + waist["size"][1]), "white")
    d = ImageDraw.Draw(img)
    big, small = ImageFont.load_default(20), ImageFont.load_default(16)
    d.text((10, 6), f"{name}: {about}", fill="black", font=big)
    listed = []
    for i, (label, k) in enumerate(keys):
        turns = turns_at(made, k)
        posed = figure.pose(turns, made.hips[k])
        d.text((w * i + 10, 34), f"{i + 1}. {label}, {k / FPS:.2f} s", fill=(60, 60, 60), font=small)
        img.paste(figure.draw(turns, made.hips[k], **whole), (w * i, top))
        img.paste(figure.draw(turns, made.hips[k], **waist), (w * i, top + whole["size"][1]))
        at = {b: posed[n][0] for b, n in figure.bone.items()}
        listed.append({
            "key": i + 1, "label": label, "seconds": round(k / FPS, 3),
            "hips_offset_m": [round(float(x), 4) for x in made.hips[k]],
            "joints": {b: {"m": [round(float(x), 4) for x in p], "whole": pixel(p, whole), "waist": pixel(p, waist),
                           **({"pitch_yaw_roll": [round(float(x), 1) for x in to_angles(np.asarray(turns[b]))]} if b in turns else {})}
                       for b, p in at.items()}})
    img.save(out / f"{name}.png", optimize=True)
    data = {
        "move": name, "about": about, **more,
        "seconds": round(made.length, 3), "stroke_seconds": round(stroke, 3),
        "space": "metres, she faces +z, her left is +x, y up; pixels from the top left of each picture; "
                 "local turns in degrees, applied yaw, pitch, roll, from a T-pose",
        "pictures": {"whole": {**whole, "at": [0, top]}, "waist": {**waist, "at": [0, top + whole["size"][1]]},
                     "column": w},
        "model_sha256": hashlib.sha256(Path(model).read_bytes()).hexdigest(), "keys": listed}
    (out / f"{name}.json").write_text(json.dumps(data, indent=1) + "\n")
    return f"{name}: {made.length:.2f} s, stroke {stroke:.2f} s, keys " + ", ".join(f"{n} {k / FPS:.2f}" for n, k in keys)


def main(argv):
    if len(argv) != 4:
        print(__doc__)
        return 2
    figure = Figure(argv[1])
    mi.use_body(figure.joints)
    out = Path(argv[3])
    out.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        for done in [pool.submit(sheet, argv[1], m, out) for m in moves(argv[2], figure)]:
            print(done.result())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
