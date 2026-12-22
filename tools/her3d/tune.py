"""Finds each long spring's stiffness, drag and gravity, by the bars tools/live3d/springcheck holds them to: turn what
drives it 25 degrees in 0.4 s about each axis; the tip must follow 100 to 250 ms behind, swing past its rest one to three
times, settle within 2 s and never stray more than 45% of its length. Many settings are simulated at once.
"""
from __future__ import annotations

import json
import struct

import numpy as np

from render import Model, turn, unit

DT, TURN, SECONDS, SETTLE, WATCH, NEAR = 1 / 60, 25.0, 0.4, 3.0, 3.0, 0.003
SHORTEST = 0.12
AXES = {"pitch": (1, 0, 0), "roll": (0, 0, 1), "yaw": (0, 1, 0)}


def chains(model: Model) -> dict[str, list[dict]]:
    out: dict[str, list[dict]] = {}
    for s in model.springs:
        out.setdefault(s["name"], []).append(s)
    return {k: v for k, v in out.items() if sum(s["length"] for s in v) >= SHORTEST}


def simulate(model: Model, chain: list[dict], axis, stiff, drag, gravity):
    """The tip's path and the rigid tip's, for every setting: (steps, settings, 3) and (steps, 3), and the driver's name.
    stiff is (settings, joints); drag and gravity are (settings,)."""
    human = {n: b for b, n in model.bones.items()}
    driver = model.parent[chain[0]["node"]]
    while driver not in human:
        driver = model.parent[driver]
    n, m = len(stiff), len(chain)
    model.pose({})
    model.reset()
    P, rest = model.P.copy(), model.P[driver].copy()
    now = [np.tile(P[s["tail"]], (n, 1)) for s in chain]
    before = [q.copy() for q in now]
    down = np.array([0, -1.0, 0]) * (gravity[:, None] * DT)
    above = lambda i: i == driver or (model.parent[i] >= 0 and above(model.parent[i]))
    carried = {c: above(model.colliders[c][0]) for s in chain for c in s["near"]}
    first = P[chain[0]["node"]]
    track, rigid = [], []
    total = int(SETTLE / DT) + int((SECONDS + WATCH) / DT) + 1
    for k in range(total):
        u = np.clip((k - int(SETTLE / DT)) * DT / SECONDS, 0, 1)
        T = turn(axis, np.radians(TURN) * u * u * (3 - 2 * u))
        head = np.tile(rest + T @ (first - rest), (n, 1))
        R = np.tile(T, (n, 1, 1))
        for j, s in enumerate(chain):
            ahead = R @ s["axis"]
            q = now[j] + (now[j] - before[j]) * (1 - drag)[:, None] + ahead * (stiff[:, j:j + 1] * DT) + down
            q = head + unit(q - head) * s["length"]
            for c in s["near"]:
                node, a, b, r = model.colliders[c]
                a, b = P[node] + a, P[node] + b
                if carried[c]:
                    a, b = rest + T @ (a - rest), rest + T @ (b - rest)
                ab = b - a
                w = np.clip((q - a) @ ab / (ab @ ab), 0, 1)[:, None] if ab @ ab > 1e-12 else 0.0
                away = q - (a + ab * w)
                d = np.linalg.norm(away, axis=1)
                hit = d < r + s["hit"]
                if hit.any():
                    q[hit] += (away / (d[:, None] + 1e-9) * (r + s["hit"] - d)[:, None])[hit]
                    q[hit] = head[hit] + unit(q[hit] - head[hit]) * s["length"]
            before[j], now[j] = now[j], q
            # The joint's rotation: its rest direction turned the shortest way onto the new one.
            to = unit(q - head)
            c = np.cross(ahead, to)
            cos = np.einsum("ij,ij->i", ahead, to)
            K = np.zeros((n, 3, 3))
            K[:, 0, 1], K[:, 0, 2], K[:, 1, 0], K[:, 1, 2], K[:, 2, 0], K[:, 2, 1] = -c[:, 2], c[:, 1], c[:, 2], -c[:, 0], -c[:, 1], c[:, 0]
            R = (np.eye(3) + K + K @ K / (1 + cos)[:, None, None]) @ R
            head = q
        if k >= int(SETTLE / DT):
            if not track:
                start = head.copy()
            track.append(head)
            rigid.append(rest + (start - rest) @ T.T)
    return np.array(track), np.array(rigid)


def check(track, rigid, length):
    """(lag seconds or nan, overshoots, settle seconds, peak share) of one path, as springcheck measures them."""
    swing = track[-1] - track[0]
    size = np.linalg.norm(swing)

    def half(p):
        d = p[-1] - p[0]
        far = np.linalg.norm(d)
        return np.argmax((p - p[0]) @ (d / far) >= far / 2) * DT if far > 0.005 else np.nan
    lag, overs = np.nan, 0
    if size > 0.005:
        lag, side = half(track) - half(rigid), -1
        for e in (track - track[-1]) @ (swing / size):
            if (side < 0 and e > NEAR) or (side > 0 and e < -NEAR):
                side, overs = -side, overs + 1
    off = np.flatnonzero(np.linalg.norm(track - track[-1], axis=1) > NEAR)
    settle = max(0.0, off[-1] * DT - SECONDS) if len(off) else 0.0
    return lag, overs, settle, np.linalg.norm(track - rigid, axis=1).max() / length


def passes(c):
    return 0.1 <= c[0] <= 0.25 and 1 <= c[1] <= 3 and c[2] <= 2 and c[3] <= 0.45


def cost(c):
    """0 inside every bar with room to spare; a missed bar costs 1 and more by how much."""
    lag, overs, settle, peak = c
    if np.isnan(lag):
        return 4.0
    out = (1 + max(0.1 - lag, lag - 0.25) / 0.1 if not 0.1 <= lag <= 0.25 else 0) + (1 if overs < 1 else 1 + (overs - 3) * 0.2 if overs > 3 else 0)
    out += (1 + settle - 2 if settle > 2 else 0) + (1 + (peak - 0.45) * 4 if peak > 0.45 else 0)
    return out + 0.1 * abs(lag - 0.16) / 0.1 + 0.05 * settle + 0.05 * peak


def measure(model: Model) -> list[tuple]:
    """(spring, axis, check) for every long spring as the file has it."""
    out = []
    for name, chain in chains(model).items():
        length = sum(s["length"] for s in chain)
        for axis, a in AXES.items():
            t, r = simulate(model, chain, a, np.array([[s["stiff"] for s in chain]]), np.array([chain[0]["drag"]]), np.array([np.linalg.norm(chain[0]["g"])]))
            out.append((name, axis, check(t[:, 0], r[:, 0], length)))
    return out


def search(model: Model) -> dict[str, dict]:
    """The best setting for each long spring: name -> stiffness per joint, drag, gravity. Left and right get the same."""
    def best(name, chain, grid):
        """grid: rows of (pull per metre of chain, the tip's share of it, drag, gravity)."""
        length = sum(s["length"] for s in chain)
        k, fall, drag, gravity = grid.T
        stiff = k[:, None] * length * (1 + (fall[:, None] - 1) * np.linspace(0, 1, len(chain)))
        total = np.zeros(len(grid))
        for a in AXES.values():
            t, r = simulate(model, chain, a, stiff, drag, gravity)
            total += [cost(check(t[:, i], r[:, i], length)) for i in range(len(grid))]
        i = int(np.argmin(total))
        return grid[i], total[i], {"stiffness": [round(float(x), 4) for x in stiff[i]], "drag": round(float(drag[i]), 4), "gravity": round(float(gravity[i]), 4)}
    coarse = np.array([(k, f, d, g) for k in (0.4, 0.7, 1.1, 1.6, 2.3, 3.2, 4.5, 6.5) for f in (1.0, 0.5) for d in (0.05, 0.10, 0.16, 0.24, 0.34, 0.46) for g in (0.0, 0.15, 0.4)])
    rng, out = np.random.default_rng(1), {}
    for name, chain in chains(model).items():
        at, low, found = best(name, chain, coarse)
        for wide in (0.22, 0.10):  # then closer round the best
            near = at * np.exp(rng.normal(0, wide, (100, 4)))
            near[0] = at
            near[:, 1:3] = near[:, 1:3].clip(0.05, [1.0, 0.6])
            at2, low2, found2 = best(name, chain, near)
            if low2 < low:
                at, low, found = at2, low2, found2
        out[name] = found | {"cost": round(float(low), 3)}
    return out


def rewrite(path, found: dict[str, dict]) -> None:
    """Writes the found settings into the file's springs; nothing else in it changes."""
    data = path.read_bytes()
    n = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + n])
    for s in doc["extensions"]["VRMC_springBone"]["springs"]:
        f = found.get(s["name"])
        for j, joint in enumerate(s["joints"]):
            if f:
                joint |= {"stiffness": f["stiffness"][min(j, len(f["stiffness"]) - 1)], "dragForce": f["drag"], "gravityPower": f["gravity"]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    rest = data[20 + n:]
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 20 + len(js) + len(rest)) + struct.pack("<I4s", len(js), b"JSON") + js + rest)
