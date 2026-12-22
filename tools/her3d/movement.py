"""How her hair behaves while she moves, in numbers: does it hang straight when she holds a pose, does the fringe stay on
the forehead, does the long hair stay off her arms. Read from the finished file, through the same movements preview.py draws.
"""
from __future__ import annotations

import numpy as np
from scipy.spatial import cKDTree

import preview
from render import ARMS_DOWN, Model, euler

FPS = 12


def lean(model: Model, degrees=15.0, way="x", seconds=2.0, free=False) -> dict[str, float]:
    """She leans from the waist in a quarter of a second and holds it: how many degrees each back lock's lower half is
    from hanging straight down. free=True takes the colliders away, so nothing holds a lock up but its own springs."""
    kept = [s["near"] for s in model.springs]
    if free:
        for s in model.springs:
            s["near"] = []
    model.weights = {}
    model.pose(ARMS_DOWN)
    model.settle(1.5)
    for k in range(int(seconds * 60) + 15):
        a = np.radians(degrees) * min(k / 15, 1)
        model.pose(ARMS_DOWN | {"spine": euler(**{way: a})}, keep=True)
        model.step()
    out = {}
    for name in dict.fromkeys(s["name"] for s in model.springs if s["name"].startswith("HairBack")):
        chain = [s for s in model.springs if s["name"] == name]
        d = model.P[chain[-1]["tail"]] - model.P[chain[0 if free else len(chain) // 2]["node"]]
        out[name] = float(np.degrees(np.arccos(np.clip(-d[1] / np.linalg.norm(d), -1, 1))))
    for s, near in zip(model.springs, kept):
        s["near"] = near
    return out


def watch(model: Model, moves: dict) -> dict[str, dict]:
    """moves: name -> (kind for preview.play, seconds). For each: the fringe's largest gap from the forehead over the gap
    she is drawn with (mm), its largest turn (degrees), the sharpest bend in a side lock (degrees), and how much of the back hair is inside an arm or hand (vertices)."""
    preview.MODEL[:] = [model, 1.66]
    head = model.bones["head"]
    by = {}
    for p in model.parts:
        by.setdefault(p["name"], p)
    model.weights = {}
    model.pose({})
    model.reset()
    inside = lambda v: (v - model.P[head]) @ model.R[head]
    skin = cKDTree(np.r_[inside(model.mesh(by["Skin"])[0]), inside(model.mesh(by["HairCap"])[0])])
    gap = lambda: skin.query(inside(model.mesh(by["HairFront"])[0]))[0]
    drawn = gap()
    bangs = [s for s in model.springs if s["name"].startswith("HairBang")]
    locks = [[s for s in model.springs if s["name"] == n] for n in dict.fromkeys(s["name"] for s in model.springs if "Side" in s["name"])]
    out = {}
    for name, (kind, seconds) in moves.items():
        far, turned, bend, caught = 0.0, 0.0, 0.0, 0
        for model.R, model.P in preview.play((kind, [i / FPS for i in range(int(seconds * FPS))])):
            far = max(far, float((gap() - drawn).max()))
            for s in bangs:
                rest = model.R[head] @ s["axis"]
                now = model.R[s["node"]] @ s["axis"]
                turned = max(turned, float(np.degrees(np.arccos(np.clip(rest @ now, -1, 1)))))
            for chain in locks:
                d = np.array([model.P[s["tail"]] - model.P[s["node"]] for s in chain])
                d /= np.linalg.norm(d, axis=1, keepdims=True)
                bend = max(bend, float(np.degrees(np.arccos(np.clip((d[1:] * d[:-1]).sum(axis=1), -1, 1))).max(initial=0)))
            caught = max(caught, int(in_arms(model, model.mesh(by["HairBack"])[0]).sum()))
        out[name] = {"fringe_gap_mm": round(far * 1000, 1), "fringe_turn": round(turned, 1), "lock_bend": round(bend, 1), "hair_in_arms": caught}
    return out


def in_arms(model: Model, v):
    hit = np.zeros(len(v), bool)
    for side in ("left", "right"):
        up, low, hand = (model.P[model.bones[side + b]] for b in ("UpperArm", "LowerArm", "Hand"))
        for a, b, r in ((up + (low - up) * 0.4, low, 0.035), (low, hand, 0.030), (hand, hand + (hand - low) / np.linalg.norm(hand - low) * 0.12, 0.022)):
            k = np.clip((v - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)[:, None]
            hit |= np.linalg.norm(v - a - k * (b - a), axis=1) < r
    return hit
