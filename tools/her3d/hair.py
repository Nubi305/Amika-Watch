"""Anime hair as tapered clumps laid along curves round the head, with bones for the parts that swing."""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageFilter
from scipy.interpolate import PchipInterpolator, CubicSpline

from face import Head, smooth
from head_parts import rgb

TOP, BOTTOM = 1.12, -2.4  # the heights the hair texture spans


def at(head: Head, az, t, off):
    """Azimuth round the head (0 front, + her left), height, distance off the skull: a smooth egg, not the face."""
    az, t, off = (np.asarray(a, float) for a in (az, t, off))
    s, c = np.sin(az), np.cos(az)
    k = np.clip((t - 0.5) / 0.5, 0, 1)
    k = np.sin(np.pi / 2 * k ** 0.92)  # even steps in height near the brow, tighter ones over the crown
    ring = (1 - np.minimum(k, 0.9999) ** 2.3) ** (1 / 2.3)
    wide = float(head.w(0.55))
    deep = np.where(c > 0, float(head.f(0.55)) - head.cz, head.cz - float(head.b(0.55)))
    r = (np.abs(s) ** 2.1 + np.abs(c) ** 2.1) ** (-1 / 2.1)
    grow = off * np.sqrt(np.maximum(1 - k ** 2, 0))
    x = s * r * (wide * ring + grow)
    z = head.cz + c * r * (deep * ring + grow)
    y = np.where(t > 0.5, 0.5 + 0.5 * k + off * k, t)
    return np.stack([x, y, z], -1)


SECTION = np.array([[-1, 0], [-0.62, 0.7], [0, 1], [0.62, 0.7], [1, 0], [0, -0.35]])


def clump(head: Head, control, width, thick, segments, u0, taper=(0.5, 0.35, 0.0), roll=0.0):
    """control: rows of (azimuth, height, offset), root to tip."""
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
                     tip + (1 - tip) * np.cos(np.pi / 2 * np.clip((k - peak) / (1 - peak), 0, 1)) ** 0.62)
    n = len(SECTION)
    v, nr, uv = [], [], []
    for i in range(len(k)):
        w = shape[i]
        v.append(p[i] + side[i] * SECTION[:, :1] * width * w + out[i] * SECTION[:, 1:] * thick * (0.25 + 0.75 * w) * (w > 1e-3))
        lens = side[i] * SECTION[:, :1] * 0.75 + out[i] * np.maximum(SECTION[:, 1:], -0.3)
        nr.append(lens * 0.9 + out[i])
        uv.append(np.stack([u0 + SECTION[:, 0] * 0.11, np.full(n, (TOP - q[i, 1]) / (TOP - BOTTOM))], -1))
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
    uv = np.stack([(A * 0.9).ravel(), ((TOP - t) / (TOP - BOTTOM)).ravel()], -1)
    tri = []
    for j in range(9):
        for i in range(48):
            a = j * 49 + i
            tri += [[a, a + 1, a + 50], [a, a + 50, a + 49]]
    return dict(verts=v, normals=n, uv=uv, tris=np.array(tri), t=t.ravel(), az=A.ravel())


def build(head: Head, seed=7):
    """(back hair, front hair, side locks): the front is fixed to the head but for its springs."""
    s = head.spec["hair"]
    rng = np.random.default_rng(seed)
    front, sides, back = [], [], []
    part = s["parting"]
    for b in s["bangs"]:
        az, t, w = b[:3]
        lean = b[3] if len(b) > 3 else 0.0
        root = part + (az - part) * 0.42
        lift = s["bang_lift"]
        front.append(clump(head, [(root, 0.965, 0.030), (part + (az - part) * 0.74, 0.86, lift), (az - lean * 0.4, 0.74, lift + 0.012),
                                  (az, (t + 0.74) / 2, lift), (az + lean, t, lift - 0.022)], w, 0.030, 11, rng.random(), (0.55, 0.45, 0.0)))
    for side in (1, -1):
        for az, t, w, off in s["locks"]:
            j = rng.uniform(-0.02, 0.02)
            sides.append(clump(head, [(side * 0.40 + part * 0.3, 0.93, 0.030), (side * az * 0.86, 0.80, off + 0.018), (side * (az + 0.06), 0.55, off + 0.022),
                                      (side * (az + 0.04 + j), 0.28, off + 0.012), (side * (az - 0.06 + j), (t + 0.2) / 2, off - 0.004), (side * (az - 0.16), t, off + 0.004)],
                                w, 0.032, 15, rng.random(), (0.5, 0.35, 0.0)))
    b = s["back"]
    for layer in b["layers"]:
        n = layer["count"]
        for i in range(n):
            k = i / (n - 1) * 2 - 1
            az = np.pi + k * layer["spread"]
            low = np.pi + k * b["gather"]
            tip = layer["length"] + layer["round"] * abs(k) ** 2 + rng.uniform(-0.10, 0.10)
            ph = rng.uniform(0, 1.2) + i * 0.8
            o = layer["offset"]
            rows = [(np.pi + k * layer["spread"] * 0.8, 0.99, 0.020 + o * 0.35), (az, 0.84, o + 0.016), (az, 0.60, o + 0.034), (az, 0.36, o + 0.022)]
            for t in np.linspace(0.05, tip, 7):
                g = smooth(0.30, -0.45, t)
                sway = b["wave"] * smooth(0.2, -1.2, t) * np.sin(ph - t * b["waves"])
                rows.append((az + (low - az) * g + sway, t, o + 0.004 + b["flare"] * smooth(-0.1, -1.2, t) + 0.02 * np.sin(ph * 1.7 - t * 3)))
            back.append(clump(head, rows, layer["width"] * rng.uniform(0.82, 1.15), layer["thick"], 24, rng.random(), (0.45, 0.42, 0.0), rng.uniform(-0.16, 0.16)))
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


def texture(pal, w=512, h=1024, seed=3) -> Image.Image:
    rng = np.random.default_rng(seed)
    x = np.arange(w) / w
    t = TOP - (np.arange(h) + 0.5) / h * (TOP - BOTTOM)
    c = lambda n: np.array(rgb(pal[n]), float)

    def noise(freqs):
        out = np.zeros(w)
        for f in freqs:
            out += np.sin(2 * np.pi * (f * x + rng.random())) * rng.uniform(0.5, 1)
        return out / len(freqs)
    strand = noise([5, 9, 14, 23, 31])
    fine = noise([37, 53, 71, 90])
    T, X = np.meshgrid(t, x, indexing="ij")
    img = np.zeros((h, w, 3)) + c("hair")
    dark = np.clip(smooth(0.62, 1.05, T) * 0.55 + smooth(0.45, 0.0, T) * smooth(-0.9, 0.0, T) * 0.32, 0, 1)
    img += (c("hair_dark") - img) * dark[..., None]
    img += (c("hair_light") - img) * (smooth(-1.0, -2.2, T) * 0.55)[..., None]
    lines = np.clip(strand[None, :] * 1.6 - 0.45, 0, 1) * 0.75 + np.clip(fine[None, :] * 1.5 - 0.5, 0, 1) * 0.5
    img += (c("hair_dark") - img) * lines[..., None]
    # The halo: one bright band round the crown, broken up by strands.
    edge = 0.045 * noise([7, 13, 19]) + 0.035 * noise([29, 41])
    band = smooth(0.625, 0.645, T - edge) * (1 - smooth(0.715, 0.745, T - edge * 1.7))
    band *= 0.35 + 0.65 * (noise([11, 17, 27]) > -0.15)
    img += (c("hair_light") - img) * (band * 0.85)[..., None]
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8))
    return im.filter(ImageFilter.GaussianBlur(0.7))
