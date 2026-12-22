"""Rests a hand on her chin, whatever her face: the thinking pose.

The model carries two named nodes under its head bone: "contactChin" on the skin at the front of the chin, and
"contactChinFinger" half a finger out from it along the skin's normal. The rule, for any player of a clip:

1. the middle of the index finger's middle bone goes to contactChinFinger;
2. the hand turns so that its thumb side (from the little finger's knuckle to the index finger's) faces the chin: the
   curled fingers touch it and the thumb side lies under the jaw;
3. the arm follows with two-bone IK, its elbow staying in the plane the clip gave it;
4. all of it fades in with nearness (nothing past FAR, everything within NEAR), so the clip's own way up is kept.

A laugh behind her hand works the same way with "contactMouth", on her lips, and "contactMouthFinger", where the middle of the
index finger's first bone goes: in front of the upper lip, so that nothing of the hand is higher than the nose's underside. The
palm faces the mouth, the thumb side is up, and the four fingers lie together, a little bent (cover()).
"""
from __future__ import annotations

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

NEAR, FAR = 0.07, 0.20  # metres from the clip's own hand to the chin
POINT, FINGER = "contactChin", "contactChinFinger"
MOUTH, COVER = "contactMouth", "contactMouthFinger"
TILT, BEND = np.radians(16.0), np.radians((8.0, 14.0, 10.0))  # the covering hand: fingers this much upward, and bent at each joint
FINGERS, BONES = ("Index", "Middle", "Ring", "Little"), ("Proximal", "Intermediate", "Distal")


def unit(v):
    return v / np.linalg.norm(v)


def frame(a, b):
    """Axes from one direction kept exactly (a) and one kept as nearly as can be (b)."""
    a = unit(a)
    b = unit(b - a * (a @ b))
    return np.stack([a, b, np.cross(a, b)], -1)


def between(a, b):
    """The smallest turn that takes direction a to direction b."""
    a, b = unit(a), unit(b)
    axis, c = np.cross(a, b), float(np.clip(a @ b, -1, 1))
    s = np.linalg.norm(axis)
    return np.eye(3) if s < 1e-9 else Rotation.from_rotvec(axis / s * np.arctan2(s, c)).as_matrix()


def finger(joints: dict, hand) -> float:
    """How far the index finger's skin stands out from its bones on the thumb side, in metres."""
    p = lambda b: joints["right" + b]
    far = 0.0
    for a, b in (("IndexProximal", "IndexIntermediate"), ("IndexIntermediate", "IndexDistal")):
        along, side = unit(p(b) - p(a)), p("IndexProximal") - p("LittleProximal")
        side = unit(side - along * (side @ along))
        d = hand - (p(a) + p(b)) / 2
        far = max(far, (d @ side)[(np.abs(d @ along) < 0.006) & (np.linalg.norm(d, axis=1) < 0.02)].max(initial=0))
    return far + 0.001


def before_mouth(head, up=0.030, room=0.066):
    """(the lips' middle, the place for the index finger's first bone), in the head's units: just over the upper lip and
    clear of the lips by the finger's own thickness and a little air."""
    y = head.spec["mouth"]["y"]
    lips = head.front(0.0, y)
    top = head.nose["y"] - 0.030 - 0.034  # the nose's underside, less half a finger
    return lips, np.array([0.0, min(y + up, top), lips[2] + room])


def nearest(m) -> str:
    """The hand that is nearer her chin."""
    return min(("left", "right"), key=lambda s: np.linalg.norm(m.P[m.bones[s + "IndexIntermediate"]] - m.P[m.named[POINT]]))


def touch(m, side: str, node: str = FINGER) -> float:
    """Moves the posed model's arm (render.Model) so that its hand rests on the chin; how much of the rule applied, 0 to 1."""
    b = {k: m.bones[side + k] for k in ("UpperArm", "LowerArm", "Hand", "IndexProximal", "IndexIntermediate", "IndexDistal", "LittleProximal", "MiddleProximal")}
    P, R, at = m.P, m.R, m.named
    goal, skin = P[at[node]].copy(), P[at[POINT]].copy()
    finger = (P[b["IndexIntermediate"]] + P[b["IndexDistal"]]) / 2
    k = float(np.clip((FAR - np.linalg.norm(finger - goal)) / (FAR - NEAR), 0, 1))
    k = k * k * (3 - 2 * k)
    if k == 0:
        return 0.0
    hand = P[b["Hand"]].copy()
    thumb_side, ahead = P[b["IndexProximal"]] - P[b["LittleProximal"]], P[b["MiddleProximal"]] - hand
    turn = frame(skin - goal, ahead) @ frame(thumb_side, ahead).T
    bring(m, side, k, finger, goal, turn)
    return k


def cover(m, side: str) -> float:
    """Holds the hand before the mouth, fingers together, the nose free; how much of the rule applied, 0 to 1."""
    b = lambda n: m.bones[side + n]
    P, at = m.P, m.named
    goal, skin = P[at[COVER]].copy(), P[at[MOUTH]].copy()
    first = (P[b("IndexProximal")] + P[b("IndexIntermediate")]) / 2
    k = float(np.clip((FAR - np.linalg.norm(first - goal)) / (FAR - NEAR), 0, 1))
    k = k * k * (3 - 2 * k)
    if k == 0:
        return 0.0
    R = m.R[m.bones["head"]]
    across = R @ np.array([1.0 if side == "right" else -1.0, 0, 0])  # the fingers point to her other side
    up = R @ np.array([0, 1.0, 0])
    ahead = across * np.cos(TILT) + up * np.sin(TILT)
    was = P[b("MiddleProximal")] - P[b("Hand")], P[b("IndexProximal")] - P[b("LittleProximal")]
    turn = frame(ahead, up) @ frame(*was).T
    bring(m, side, k, first, goal, turn)
    # The four fingers side by side, bent together toward the face.
    P, R = m.P.copy(), m.R.copy()
    along = unit(P[b("MiddleProximal")] - P[b("Hand")])
    knuckles = unit(P[b("IndexProximal")] - P[b("LittleProximal")])
    knuckles = unit(knuckles - along * (knuckles @ along))
    palm = np.cross(knuckles, along) * (1 if side == "right" else -1)
    for f in (*FINGERS, "Thumb"):
        above, bend = R[b("Hand")], 0.0
        names = [f + x for x in (("Metacarpal", "Proximal", "Distal") if f == "Thumb" else BONES)]
        for i, bone in enumerate(names):
            n = b(bone)
            end = P[b(names[i + 1])] - P[n] if i < 2 else P[n] - P[b(names[1])]
            if f == "Thumb":  # flat beside the hand: across the palm it would go into her chin
                to = along * 0.97 + knuckles * 0.18 - palm * (0.12 if i == 0 else 0.0)
            else:
                bend += BEND[i]
                lean = 0.09 * (FINGERS.index(f) - 1.5)  # the tips nearer each other than the knuckles
                to = along * np.cos(bend) + palm * np.sin(bend) + knuckles * lean
            want = between(end, to) @ R[n]
            want = Slerp([0, 1], Rotation.from_matrix([R[n], want]))(k).as_matrix()
            m.rot[n] = above.T @ want
            above = want
    m.world()
    return k


def bring(m, side, k, finger, goal, turn) -> None:
    """The hand turned by a share k of `turn`, its point `finger` a share k of the way to `goal`, the arm following."""
    b = {n: m.bones[side + n] for n in ("UpperArm", "LowerArm", "Hand")}
    P, R = m.P, m.R
    hand = P[b["Hand"]].copy()
    turn = Slerp([0, 1], Rotation.from_matrix([np.eye(3), turn]))(k).as_matrix()
    wrist = hand + k * (goal - turn @ (finger - hand) - hand)
    hand_turn = turn @ R[b["Hand"]]
    # Two bones to the wrist's new place.
    shoulder, elbow = P[b["UpperArm"]].copy(), P[b["LowerArm"]].copy()
    upper, lower = np.linalg.norm(elbow - shoulder), np.linalg.norm(hand - elbow)
    reach = wrist - shoulder
    d = float(np.clip(np.linalg.norm(reach), abs(upper - lower) + 1e-3, upper + lower - 1e-3))
    along = unit(reach)
    out = elbow - shoulder
    out = unit(out - along * (along @ out))
    x = (upper ** 2 - lower ** 2 + d ** 2) / (2 * d)
    new_elbow = shoulder + along * x + out * np.sqrt(max(upper ** 2 - x ** 2, 0))
    new_wrist = shoulder + along * d
    up_turn = between(elbow - shoulder, new_elbow - shoulder) @ R[b["UpperArm"]]
    low_turn = between(hand - elbow, new_wrist - new_elbow) @ R[b["LowerArm"]]
    m.rot[b["UpperArm"]] = R[m.parent[b["UpperArm"]]].T @ up_turn
    m.rot[b["LowerArm"]] = up_turn.T @ low_turn
    m.rot[b["Hand"]] = low_turn.T @ hand_turn
    m.world()


def apart(m, side: str, point: str = POINT) -> float:
    """Metres between the hand and the face's skin: 0 at a touch, below 0 by how deep the hand goes in."""
    parts = {p["name"]: p for p in m.parts}
    face, normals = m.mesh(parts["Skin"])
    v, _ = m.mesh(parts["Hand" + side.capitalize()])
    v = v[np.linalg.norm(v - m.P[m.named[point]], axis=1) < 0.15]
    if not len(v):
        return 0.15
    tris = parts["Skin"]["tris"]
    a, b, c = (face[tris[:, k]] for k in range(3))
    near = np.linalg.norm((a + b + c) / 3 - m.P[m.named[point]], axis=1) < 0.12
    a, b, c = a[near], b[near], c[near]
    n = np.cross(b - a, c - a)
    keep = np.linalg.norm(n, axis=1) > 1e-10
    a, b, c, n = a[keep], b[keep], c[keep], n[keep]
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    d = np.linalg.norm(v[:, None] - on_triangles(v, a, b, c), axis=-1)
    i = d.argmin(axis=1)
    depth = np.einsum("nj,nj->n", v - a[i], n[i])
    return float(np.where(depth < 0, -d.min(axis=1), d.min(axis=1)).min())


def on_triangles(p, a, b, c):
    """The nearest place on each triangle to each point: (points, triangles, 3)."""
    p = p[:, None]
    n = np.cross(b - a, c - a)
    n = n / np.linalg.norm(n, axis=1, keepdims=True)
    flat = p - np.einsum("ptj,tj->pt", p - a, n)[..., None] * n
    inside = np.ones(flat.shape[:2], bool)
    best, far = flat.copy(), np.full(flat.shape[:2], np.inf)
    for u, v in ((a, b), (b, c), (c, a)):
        e = v - u
        inside &= np.einsum("ptj,tj->pt", flat - u, np.cross(n, e)) >= 0
        k = np.clip(np.einsum("ptj,tj->pt", p - u, e) / np.einsum("tj,tj->t", e, e), 0, 1)
        q = u + k[..., None] * e
        d = np.linalg.norm(p - q, axis=-1)
        best, far = np.where((d < far)[..., None], q, best), np.minimum(d, far)
    return np.where(inside[..., None], flat, best)
