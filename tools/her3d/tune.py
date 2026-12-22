"""Finds each long spring's stiffness, drag and gravity, by the bars tools/live3d/springcheck holds them to: turn what
drives it 25 degrees in 0.4 s about each axis; the tip must follow 100 to 250 ms behind, swing past its rest one to three
times, settle within 2 s and never stray more than 45% of its length. One bar springcheck lacks: standing still, the tip
stays within 5% of its length of where it was drawn, or a fringe tuned soft sinks into the forehead and still passes.
Many settings are simulated at once.
"""
from __future__ import annotations

import json
import struct
from concurrent.futures import ProcessPoolExecutor
from multiprocessing import get_context

import numpy as np

from render import Model, turn, unit

DT, TURN, SECONDS, SETTLE, WATCH, NEAR = 1 / 60, 25.0, 0.4, 3.0, 3.0, 0.003
SHORTEST, SAG = 0.12, 0.05
LATEST = 0.25 - 2 * DT  # springcheck, on VRMKit, reads the lag up to two frames longer than check() does: that must pass too
HOLD = 5.0  # degrees from hanging straight when she holds a 15-degree lean
FIRM = {"Bang": 0.03, "Side": 0.12}  # hair round the face stays by it: the most it strays, a share of its length
AXES = {"pitch": (1, 0, 0), "roll": (0, 0, 1), "yaw": (0, 1, 0)}


def chains(model: Model) -> dict[str, list[dict]]:
    out: dict[str, list[dict]] = {}
    for s in model.springs:
        out.setdefault(s["name"], []).append(s)
    return {k: v for k, v in out.items() if sum(s["length"] for s in v) >= SHORTEST}


def tip(model: Model, chain: list[dict]):
    """Where the tip rests when nothing bends the chain but the colliders."""
    one = np.ones(1)
    return simulate(model, chain, AXES["yaw"], np.full((1, len(chain)), 60.0), one * 0.5, one * 0)[0][0, 0]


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
    ends = {j: (np.array([P[model.colliders[c][0]] + model.colliders[c][1] for c in s["near"]]).reshape(-1, 3), np.array([P[model.colliders[c][0]] + model.colliders[c][2] for c in s["near"]]).reshape(-1, 3),
                np.array([model.colliders[c][3] for c in s["near"]]) + s["hit"], np.array([carried[c] for c in s["near"]], bool)[:, None]) for j, s in enumerate(chain)}

    def touches(j, q):
        """Whether any setting's joint is inside any collider: mostly none is, and the slow walk through them is skipped."""
        a, b, r, moves = ends[j]
        if not len(r):
            return False
        a, b = np.where(moves, rest + (a - rest) @ T.T, a), np.where(moves, rest + (b - rest) @ T.T, b)
        ab = b - a
        w = np.clip((q @ ab.T - (a * ab).sum(1)) / np.maximum((ab * ab).sum(1), 1e-12), 0, 1)
        away = q[:, None] - a - ab * w[..., None]
        return bool((np.einsum("ijk,ijk->ij", away, away) < (r + 1e-9) ** 2).any())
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
            for c in s["near"] if touches(j, q) else ():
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
            R = swing(ahead, to) @ R
            head = q
        if k >= int(SETTLE / DT):
            if not track:
                start = head.copy()
            track.append(head)
            rigid.append(rest + (start - rest) @ T.T)
    return np.array(track), np.array(rigid)


def check(track, rigid, length, drawn):
    """(lag seconds or nan, overshoots, settle seconds, peak share) of one path, as springcheck measures them, and the
    share of its length by which the resting tip hangs off the drawn one."""
    swing = track[-1] - track[0]
    size = np.linalg.norm(swing)

    # The rigid tip is halfway exactly on a frame, and springcheck's rounding may see it there or one frame later: later is
    # the shorter lag, so that is the one held to the bar; and six whole frames count as a hair under 0.1 s, as they do there.
    def half(p, tie=0.0):
        d = p[-1] - p[0]
        far = np.linalg.norm(d)
        return np.argmax((p - p[0]) @ (d / far) >= far * (0.5 + tie)) * DT if far > 0.005 else np.nan
    lag, overs = np.nan, 0
    if size > 0.005:
        lag, side = half(track) - half(rigid, 1e-4) - 1e-6, -1
        for e in (track - track[-1]) @ (swing / size):
            if (side < 0 and e > NEAR) or (side > 0 and e < -NEAR):
                side, overs = -side, overs + 1
    off = np.flatnonzero(np.linalg.norm(track - track[-1], axis=1) > NEAR)
    settle = max(0.0, off[-1] * DT - SECONDS) if len(off) else 0.0
    return lag, overs, settle, np.linalg.norm(track - rigid, axis=1).max() / length, np.linalg.norm(track[0] - drawn) / length


def firm(name):
    return next((v for k, v in FIRM.items() if k in name), 0)


def passes(c, name=""):
    """springcheck's bars for the skirt. Hair is judged otherwise, and springcheck fails it: its bars ask a spring to come
    round after its bone, and hair that hangs straight in a held pose stays behind, as a fringe that stays put never lags."""
    if "Back" in name or "Side" in name:
        return c[2] <= 2 and c[3] <= 0.45 and c[4] <= SAG
    if firm(name):  # it moves a few degrees and does not trail behind like long hair
        return c[3] <= firm(name) and c[2] <= 2 and c[4] <= SAG
    return 0.1 <= c[0] <= LATEST and 1 <= c[1] <= 3 and c[2] <= 2 and c[3] <= 0.45 and c[4] <= SAG


def cost(c, name=""):
    """0 inside every bar with room to spare; a missed bar costs 1 and more by how much."""
    lag, overs, settle, peak, sag = c
    if firm(name):  # as loose as its bar lets it be
        most = firm(name) * 0.7
        return (1 + (peak - most) * 10 if peak > most else most - peak) + (1 + settle - 2 if settle > 2 else 0) + (1 + (sag - SAG) * 4 if sag > SAG else 0)
    if np.isnan(lag):
        return 4.0
    out = (1 + max(0.1 - lag, lag - LATEST) / 0.1 if not 0.1 <= lag <= LATEST else 0) + (1 if overs < 1 else 1 + (overs - 3) * 0.2 if overs > 3 else 0)
    out += (1 + settle - 2 if settle > 2 else 0) + (1 + (peak - 0.45) * 4 if peak > 0.45 else 0) + (1 + (sag - SAG) * 4 if sag > SAG else 0)
    return out + 0.1 * abs(lag - 0.16) / 0.1 + 0.05 * settle + 0.2 * max(peak - 0.35, 0) + 0.4 * sag


def measure_one(job) -> list[tuple]:
    model, name, chain = job
    length, drawn, out = sum(s["length"] for s in chain), tip(model, chain), []
    for axis, a in AXES.items():
        t, r = simulate(model, chain, a, np.array([[s["stiff"] for s in chain]]), np.array([chain[0]["drag"]]), np.array([np.linalg.norm(chain[0]["g"])]))
        out.append((name, axis, check(t[:, 0], r[:, 0], length, drawn)))
    return out


def measure(model: Model) -> list[tuple]:
    """(spring, axis, check) for every long spring as the file has it."""
    with ProcessPoolExecutor(mp_context=get_context("fork")) as pool:
        return [x for some in pool.map(measure_one, [(model, n, c) for n, c in chains(model).items()]) for x in some]


def hang(model, chain, stiff, gravity):
    """Degrees between root to tip and straight down in a held 15-degree lean, the worst of four ways, touching nothing."""
    worst = np.zeros(len(stiff))
    for axis, way in ((AXES["pitch"], 1), (AXES["pitch"], -1), (AXES["roll"], 1), (AXES["roll"], -1)):
        T = turn(axis, np.radians(15.0 * way))
        R, tip = np.tile(T, (len(stiff), 1, 1)), np.zeros((len(stiff), 3))
        for j, s in enumerate(chain):
            ahead = R @ s["axis"]
            to = unit(ahead * stiff[:, j:j + 1] + np.array([0, -1.0, 0]) * gravity[:, None])
            R = swing(ahead, to) @ R
            tip += to * s["length"]
        worst = np.maximum(worst, np.degrees(np.arccos(np.clip(-tip[:, 1] / np.linalg.norm(tip, axis=1), -1, 1))))
    return worst


def swing(a, b):
    """For each row, the shortest turn from direction a onto direction b."""
    c, cos = np.cross(a, b), np.einsum("ij,ij->i", a, b)
    K = np.zeros((len(a), 3, 3))
    K[:, 0, 1], K[:, 0, 2], K[:, 1, 0], K[:, 1, 2], K[:, 2, 0], K[:, 2, 1] = -c[:, 2], c[:, 1], c[:, 2], -c[:, 0], -c[:, 1], c[:, 0]
    return np.eye(3) + K + K @ K / (1 + cos)[:, None, None]


def best(model, chain, grid):
    """grid: rows of (pull per metre of chain, the tip's share of it, drag, gravity's pull over the tip's own)."""
    length, name = sum(s["length"] for s in chain), chain[0]["name"]
    k, fall, drag, weight = grid.T
    stiff = k[:, None] / (1 + weight)[:, None] * length * (1 + (fall[:, None] - 1) * np.linspace(0, 1, len(chain)))
    gravity = weight * stiff[:, -1]
    total, drawn = np.zeros(len(grid)), tip(model, chain)
    for a in AXES.values():
        t, r = simulate(model, chain, a, stiff, drag, gravity)
        total += [cost(check(t[:, i], r[:, i], length, drawn), name) for i in range(len(grid))]
    if "Back" in name or "Side" in name:
        over = hang(model, chain, stiff, gravity) - HOLD * 0.6
        total += np.where(over > 0, 5 + over * 3, 0)  # before every other bar
    i = int(np.argmin(total))
    return grid[i], total[i], {"stiffness": [round(float(x), 4) for x in stiff[i]], "drag": round(float(drag[i]), 4), "gravity": round(float(gravity[i]), 4)}


def search_one(job):
    model, name, chain = job
    pulls, drags, weights = (0.4, 0.7, 1.1, 1.6, 2.3, 3.2, 4.5, 6.5), (0.05, 0.10, 0.16, 0.24, 0.34, 0.46), (0.02, 0.10, 0.35)
    if "Bang" in name:
        pulls, drags = (25.0, 40.0, 65.0, 100.0, 160.0), (0.24, 0.4, 0.6)
    elif "Side" in name:
        pulls, drags, weights = (8.0, 14.0, 24.0, 40.0, 65.0), (0.24, 0.4, 0.6), (1.0, 2.0, 4.0)
    elif "Hair" in name:
        weights = (1.0, 2.0, 4.0)
    at, low, found = best(model, chain, np.array([(k, f, d, g) for k in pulls for f in (1.0, 0.5) for d in drags for g in weights]))
    rng = np.random.default_rng(1)
    for wide in (0.22, 0.10):  # then closer round the best
        near = at * np.exp(rng.normal(0, wide, (100, 4)) * [1, 1, 1, 1.5])
        near[0] = at
        near[:, 1:3] = near[:, 1:3].clip(0.05, [1.0, 0.7])
        at2, low2, found2 = best(model, chain, near)
        if low2 < low:
            at, low, found = at2, low2, found2
    return name, found | {"cost": round(float(low), 3)}


def search(model: Model) -> dict[str, dict]:
    """The best setting for each long spring: name -> stiffness per joint, drag, gravity. One process a core."""
    jobs = [(model, name, chain) for name, chain in chains(model).items()]
    with ProcessPoolExecutor(mp_context=get_context("fork")) as pool:
        return dict(pool.map(search_one, jobs))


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
