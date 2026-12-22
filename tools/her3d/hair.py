"""Anime hair as tapered clumps laid along curves round the head, with bones for the parts that swing."""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageFilter
from scipy.interpolate import PchipInterpolator, CubicSpline

from face import Head, smooth
from head_parts import rgb

TOP, BOTTOM = 1.12, -3.4  # the heights the hair texture spans
TONES = 8  # the texture's columns: each lock takes one, so neighbours differ


def at(head: Head, az, t, off):
    """Azimuth round the head (0 front, + her left), height, distance off the skull: a smooth egg, not the face."""
    az, t, off = (np.asarray(a, float) for a in (az, t, off))
    s, c = np.sin(az), np.cos(az)
    k = np.clip((t - 0.5) / 0.5, 0, 1)
    k = np.sin(np.pi / 2 * k ** 0.92)  # even steps in height near the brow, tighter ones over the crown
    ring = (1 - np.minimum(k, 0.9999) ** 2.02) ** (1 / 2.02)
    wide = float(head.w(0.55))
    deep = np.where(c > 0, float(head.f(0.55)) - head.cz, head.cz - float(head.b(0.55)))
    r = (np.abs(s) ** 2.1 + np.abs(c) ** 2.1) ** (-1 / 2.1)
    grow = off * np.sqrt(np.maximum(1 - k ** 2, 0))
    x = s * r * (wide * ring + grow)
    z = head.cz + c * r * (deep * ring + grow)
    y = np.where(t > 0.5, 0.5 + 0.5 * k + off * k, t)
    return np.stack([x, y, z], -1)


SECTION = np.array([[-1, 0], [-0.62, 0.7], [0, 1], [0.62, 0.7], [1, 0], [0, -0.35]])


def clump(head: Head, control, width, thick, segments, tone, taper=(0.5, 0.35, 1.7), roll=0.0):
    """One lock. control: rows of (azimuth, height, offset), root to tip. tone: which column of the hair texture.
    taper: width at the root, where it is widest, and how late it narrows to its point."""
    c = np.array(control, float)
    pts = at(head, c[:, 0], c[:, 1], c[:, 2])
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    s = d / d[-1]
    f = PchipInterpolator(s, c)
    k = np.linspace(0, 1, segments + 1) ** 1.35  # closer together over the crown's curve
    q = f(k)
    p = at(head, q[:, 0], q[:, 1], q[:, 2])
    tan = np.gradient(p, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    mid = np.array([0, 0.55, head.cz])
    out = p - mid
    out[:, 1] *= np.clip((q[:, 1] - 0.5) / 0.3, 0, 1)
    out -= tan * np.einsum("ij,ij->i", out, tan)[:, None]
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    side = np.cross(out, tan)
    if roll:
        out, side = out * np.cos(roll) + side * np.sin(roll), side * np.cos(roll) - out * np.sin(roll)
    root, peak, tip = taper
    shape = np.where(k < peak, root + (1 - root) * np.sin(np.pi / 2 * np.clip(k / peak, 0, 1)),
                     1 - np.clip((k - peak) / (1 - peak), 0, 1) ** tip)
    n = len(SECTION)
    v, nr, uv = [], [], []
    for i in range(len(k)):
        w = shape[i]
        v.append(p[i] + side[i] * SECTION[:, :1] * width * w + out[i] * SECTION[:, 1:] * thick * (0.25 + 0.75 * w) * (w > 1e-3))
        lens = side[i] * SECTION[:, :1] * 0.75 + out[i] * np.maximum(SECTION[:, 1:], -0.3)
        nr.append(lens * 1.25 + out[i] * 0.7)
        uv.append(np.stack([(tone % TONES + 0.5 + SECTION[:, 0] * 0.47) / TONES, np.full(n, (TOP - q[i, 1]) / (TOP - BOTTOM))], -1))
    v, nr, uv = np.concatenate(v), np.concatenate(nr), np.concatenate(uv)
    tri = []
    for i in range(len(k) - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            tri += [[a, a + n, b + n], [a, b + n, b]]
    tri = np.array(tri)
    x = v[tri]
    nn = np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0])
    axis = np.repeat(p[:-1], n * 2, axis=0) / 2 + np.repeat(p[1:], n * 2, axis=0) / 2
    if np.sum(np.einsum("ij,ij->i", nn, x.mean(axis=1) - axis) < 0) > len(tri) / 2:
        tri = tri[:, ::-1]
    height = np.repeat(q[:, 1], n)
    azim = np.repeat(q[:, 0], n)
    return dict(verts=v, normals=nr, uv=uv, tris=tri, t=height, az=azim)


def join(parts):
    out, base = {k: [] for k in ("verts", "normals", "uv", "t", "az")}, 0
    tris = []
    for p in parts:
        for k in out:
            out[k].append(p[k])
        tris.append(p["tris"] + base)
        base += len(p["verts"])
    return {k: np.concatenate(v) for k, v in out.items()} | {"tris": np.concatenate(tris)}


def cap(head: Head, spec):
    line = PchipInterpolator(*np.array(spec["hairline"]).T)
    az = np.linspace(-np.pi, np.pi, 49)
    k = np.linspace(0, 1, 10)
    A, K = np.meshgrid(az, k)
    base = line(np.abs(A))
    t = base + (0.995 - base) * K
    v = at(head, A, t, 0.012 + 0.018 * np.minimum(K * 5, 1)).reshape(-1, 3)
    n = head.normal(v, 0.9)
    uv = np.stack([((np.abs(A * 7) % 1 * 0.8 + 0.1) / TONES).ravel(), ((TOP - t) / (TOP - BOTTOM)).ravel()], -1)
    tri = []
    for j in range(9):
        for i in range(48):
            a = j * 49 + i
            tri += [[a, a + 1, a + 50], [a, a + 50, a + 49]]
    return dict(verts=v, normals=n, uv=uv, tris=np.array(tri), t=t.ravel(), az=A.ravel())


def build(head: Head, seed=7):
    """(cap, back hair, front hair, side locks)."""
    s = head.spec["hair"]
    rng = np.random.default_rng(seed)
    front, sides, back = [], [], []
    part, lift = s["parting"], s["bang_lift"]
    for i, b in enumerate(s["bangs"]):
        az, t, w = b[:3]
        lean = b[3] if len(b) > 3 else 0.0
        root = part + (az - part) * 0.42

        def bang(d, t, w, off, tone):
            """Falls from the parting, swells over the brow and hooks in at the tip."""
            sweep = lean * 0.9
            return clump(head, [(root + d * 0.3, 0.970, 0.034), (part + (az + d - part) * 0.76, 0.875, lift + off), (az + d - sweep * 0.55, 0.76, lift + 0.016 + off),
                                (az + d - sweep * 0.15, t + (0.76 - t) * 0.45, lift + 0.008 + off), (az + d + sweep, t, lift - 0.030 + off * 0.5)], w, 0.034, 12, tone, (0.55, 0.40, 1.55))
        front.append(bang(0.0, t, w * 1.12, 0.0, i * 3 + 1))
        front.append(bang(rng.choice([-1, 1]) * w * 0.75, t + rng.uniform(0.02, 0.07), w * 0.42, 0.018, i * 3 + 3))
    for side in (1, -1):
        for i, (az, t, w, off) in enumerate(s["locks"]):
            j, ph = rng.uniform(-0.02, 0.02), rng.uniform(0, 6)
            for d, k, drop, up in ((0.0, 1.05, 0.0, 0.0), (0.10, 0.45, rng.uniform(0.10, 0.25), 0.016)):
                rows = [(side * 0.40 + part * 0.3, 0.93, 0.030), (side * (az + d) * 0.86, 0.80, off + 0.018 + up), (side * (az + d + 0.06), 0.55, off + 0.022 + up)]
                tip = t + drop
                for q in (0.33, 0.66, 1.0):
                    y = 0.40 + (tip - 0.40) * q
                    rows.append((side * (az + d + 0.05 - 0.20 * q + j + 0.05 * np.sin(ph + q * 4)), y, off + 0.014 - 0.016 * q + up * (1 + q)))
                sides.append(clump(head, rows, w * k, 0.034, 15, i * 2 + (d > 0) + 2, (0.5, 0.35, 1.9)))
    b = s["back"]
    volume = PchipInterpolator(*np.array(sorted(b["volume"])).T)
    out = lambda t: float(volume(np.clip(t, *np.sort(np.array(b["volume"])[:, 0])[[0, -1]])))
    for layer in b["layers"]:
        n = layer["count"]
        for i in range(n):
            k = (i + rng.uniform(-0.25, 0.25) * (0 < i < n - 1)) / (n - 1) * 2 - 1
            az = np.pi + k * layer["spread"]
            low = np.pi + k * b["gather"]
            tip = layer["length"] + layer["round"] * abs(k) ** 2 + rng.uniform(-0.5, 0.5) * layer["ragged"]
            ph, o = rng.uniform(0, 6.3), layer["offset"] + rng.uniform(-0.010, 0.014)
            # The parting runs over the crown: the locks fall to either side of it.
            root = np.pi + (np.sign(k) or 1) * (0.10 + abs(k) * layer["spread"] * 0.78)
            rows = [(root, rng.uniform(0.965, 0.988), 0.022 + o * 0.35), (az, 0.84, o + 0.016), (az, 0.60, o + 0.030 + out(0.6)), (az, 0.36, o + 0.022 + out(0.36))]
            for t in np.linspace(0.08, tip, 7):
                g = smooth(0.30, -0.45, t)
                sway = b["wave"] * smooth(0.25, -1.0, t) * np.sin(ph - t * b["waves"])
                rows.append((az + (low - az) * g + sway, t, max(o + out(t) + 0.024 * np.sin(ph * 1.7 - t * 3) * g, 0.015)))
            back.append(clump(head, rows, layer["width"] * rng.uniform(0.72, 1.22), layer["thick"], layer.get("segments", 22), int(rng.integers(TONES)),
                              (0.45, 0.45, 2.2), rng.uniform(-0.38, 0.38)))
    # A few strands lift off the rest.
    for i in range(b["strays"]):
        k = (i + 0.5) / b["strays"] * 2 - 1
        az, tip, ph = np.pi + k * 1.7, b["layers"][-1]["length"] * rng.uniform(0.45, 1.02), rng.uniform(0, 6.3)
        rows = [(np.pi + k * 1.2, 0.93, 0.05), (az, 0.72, 0.095), (az, 0.40, 0.10 + out(0.4))]
        for q in (0.35, 0.6, 0.8, 1.0):
            t = 0.4 + (tip - 0.4) * q
            rows.append((np.pi + k * (1.7 + (b["gather"] * 1.12 - 1.7) * q) + 0.10 * np.sin(ph + q * 5), t, 0.085 + out(t) + 0.045 * q * q))
        back.append(clump(head, rows, 0.026, 0.016, 16, int(rng.integers(TONES)), (0.4, 0.3, 1.5)))
    return cap(head, s), join(back), join(front), join(sides)


def clip(head: Head, spec):
    """A small leaf clip: two flat folded leaves lying on the hair."""
    out = []
    for turn, size in ((0.5, 1.0), (-0.45, 0.8)):
        k = np.linspace(-1, 1, 7)
        w = 0.030 * size * (1 - k ** 2) ** 1.3
        along, L = (k + 1) * 0.062 * size, []
        for e, up in ((-1, 0.0), (0, 0.010), (1, 0.0)):
            y, x = along * np.sin(turn) + e * w * np.cos(turn), along * np.cos(turn) - e * w * np.sin(turn)
            L.append(at(head, spec["az"] + x / 0.42, spec["t"] + y, np.full(7, spec["off"] + up)))
        v = np.concatenate(L)
        tri = [[r * 7 + i, r * 7 + i + 1, r * 7 + 8 + i] for r in (0, 1) for i in range(6)] + [[r * 7 + i, r * 7 + 8 + i, r * 7 + 7 + i] for r in (0, 1) for i in range(6)]
        n = np.stack([v[:, 0], 0 * v[:, 0], v[:, 2] - head.cz], -1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        n[:7, 1], n[14:, 1] = -0.5, 0.5
        out.append(dict(verts=v, normals=n, uv=np.zeros((21, 2)), tris=np.array(tri), t=v[:, 1], az=v[:, 0]))
    return join(out)


def chains(head: Head):
    """Spring bones: name -> [(point, height)], in head units."""
    b = head.spec["hair"]["back"]
    longest = min(l["length"] for l in b["layers"])
    out = {}
    hs = np.linspace(0.12, longest * 0.97, b["joints"] + 1)
    for i, k in enumerate(np.linspace(-1, 1, b["chains"])):
        az = np.pi + k * b["gather"]
        out[f"HairBack{i + 1}"] = dict(az=az, t=hs, points=at(head, np.full(len(hs), az), hs, np.full(len(hs), 0.10)))
    locks = head.spec["hair"]["locks"]
    low = min(l[1] for l in locks)
    az = np.mean([l[0] for l in locks])
    for side, name in ((1, "Left"), (-1, "Right")):
        hs2 = np.linspace(0.45, low, 5)
        out[f"HairSide{name}"] = dict(az=side * az, t=hs2, points=at(head, np.full(5, side * az), hs2, np.full(5, 0.05)))
    hs3 = np.array([0.82, 0.66, 0.50])
    for i, a in enumerate((-0.5, 0.0, 0.5)):
        out[f"HairBang{i + 1}"] = dict(az=a, t=hs3, points=at(head, np.full(3, a), hs3, np.full(3, 0.06)))
    return out


def texture(pal, w=1024, h=1024, seed=3) -> Image.Image:
    """One lock a column: dark edges, fine strands, and highlights that bend round the lock's own curve."""
    rng = np.random.default_rng(seed)
    t = TOP - (np.arange(h) + 0.5) / h * (TOP - BOTTOM)
    c = lambda n: np.array(rgb(pal[n]), float)
    cw = w // TONES
    x = (np.arange(cw) + 0.5) / cw * 2 - 1
    T, X = np.meshgrid(t, x, indexing="ij")
    columns = []
    for tone in np.resize([0.0, 0.26, 0.08, 0.42, 0.03, 0.18, 0.50, 0.12], TONES):
        noise = lambda freqs: sum(np.sin(np.pi * (f * x + 2 * rng.random())) * rng.uniform(0.5, 1) for f in freqs) / len(freqs)
        strand, fine = noise([2, 3, 5]), noise([7, 11, 16])
        img = np.zeros((h, cw, 3)) + c("hair")
        dark = tone + smooth(0.70, 1.05, T) * 0.45 + smooth(0.45, 0.0, T) * smooth(-0.9, 0.0, T) * 0.18
        dark = dark + smooth(0.72, 1.0, np.abs(X)) * 0.55 + np.clip(strand * 1.5 - 0.5, 0, 1) * 0.35 + np.clip(fine * 1.6 - 0.6, 0, 1) * 0.30
        img += (c("hair_dark") - img) * np.clip(dark, 0, 1)[..., None]
        img += (c("hair_light") - img) * (smooth(-1.0, -3.0, T) * 0.40 * (1 - np.abs(X)))[..., None]
        # The halo follows each lock: high in its middle, falling to its edges, its lower edge broken by strands.
        bend = T + 0.075 * X ** 2
        edge = 0.030 * noise([3, 5, 9]) + 0.02 * noise([13, 17])
        band = smooth(0.60, 0.635, bend - edge) * (1 - smooth(0.70, 0.74, bend - edge * 1.6)) * smooth(0.95, 0.70, np.abs(X))
        glint = smooth(-0.62, -0.50, bend - edge * 3) * (1 - smooth(-0.40, -0.22, bend - edge * 5)) * smooth(0.60, 0.25, np.abs(X - rng.uniform(-0.2, 0.2))) * rng.uniform(0.2, 0.5)
        img += (c("hair_light") - img) * (np.maximum(band * (0.55 + 0.45 * (fine > -0.2)) * 0.9, glint))[..., None]
        columns.append(img)
    return Image.fromarray(np.concatenate(columns, axis=1).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))
