"""An anime head as one smooth surface that is also a drawing: every feature is a curve in the front view.

Units: head heights. x to her left, y up from the chin (0) to the crown (1), z forward from the head's middle.
The front of the head is a height field z(x, y), so an eye, a mouth or an expression drawn from the front lands on the
surface by lookup, and an expression is a 2D warp of the drawing, lifted back onto the head.
"""
from __future__ import annotations

import numpy as np
from scipy.interpolate import PchipInterpolator, CubicSpline
from scipy.spatial import Delaunay

T1 = 0.5


def curve(points):
    p = np.array(points, float)
    f = PchipInterpolator(p[:, 0], p[:, 1])
    lo, hi = p[0, 0], p[-1, 0]
    return lambda t: f(np.clip(t, lo, hi))


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Head:
    def __init__(self, spec: dict):
        self.spec = spec
        h = spec["head"]
        self.w, self.f, self.b = curve(h["width"]), curve(h["front"]), curve(h["back"])
        self.jaw = curve(h["jaw"])
        self.nf = curve(h["squareness"])
        self.cz = h["middle"]
        self.nose = h["nose"]

    # --- the surface -------------------------------------------------------------------------------------------
    def bump(self, x, y, features=True):
        """Forward relief: nose, lips, the eyes' shallow sockets."""
        if not features:
            return 0 * x
        n = self.nose
        up = np.where(y > n["y"], n["bridge"], n["under"])
        r = np.sqrt((x / n["wide"]) ** 2 + 1e-9)
        z = n["out"] * np.exp(-((y - n["y"]) / up) ** 2) * np.exp(-r ** 1.7)
        my = self.spec["mouth"]["y"]
        z = z + 0.010 * np.exp(-((y - my - 0.016) / 0.016) ** 2 - (x / 0.055) ** 2)
        z = z + 0.011 * np.exp(-((y - my + 0.02) / 0.018) ** 2 - (x / 0.045) ** 2)
        z = z - 0.005 * np.exp(-((y - my + 0.058) / 0.02) ** 2 - (x / 0.07) ** 2)
        e = self.spec["eye"]
        z = z - e["socket"] * np.exp(-((np.abs(x) - e["x"]) / 0.12) ** 2 - ((y - e["y"]) / 0.09) ** 2)
        return z

    def front(self, x, y, features=True):
        """(x, y) in the front view to a point on the face."""
        x, y = np.asarray(x, float), np.asarray(y, float)
        j = self.jaw(np.abs(x))
        t = np.where(y < T1, (y - j) / (T1 - j) * T1, y)
        t = np.clip(t, 0, 0.9999)
        n = self.nf(t)
        a = np.clip(np.abs(x) / self.w(t), 0, 0.99999)
        z = self.cz + (self.f(t) - self.cz) * (1 - a ** n) ** (1 / n)
        return np.stack([x, y, z + self.bump(x, y, features)], -1)

    def around(self, th, t, features=True, grow=0.0):
        """Angle round the head (0 front, pi back) and height parameter to a point."""
        th, t = np.broadcast_arrays(np.asarray(th, float), np.asarray(t, float))
        s, c = np.sin(th), np.cos(th)
        n = np.where(c > 0, self.nf(t), 2.0)
        r = (np.abs(s) ** n + np.abs(c) ** n) ** (-1 / n)
        w = self.w(t) + grow
        x = w * s * r
        z = self.cz + np.where(c > 0, self.f(t) + grow - self.cz, self.cz - self.b(t) + grow) * c * r
        jx = np.where(c > 0, np.abs(x), w)
        j = self.jaw(jx)
        y = np.where(t < T1, j + (T1 - j) * t / T1, t)
        z = z + np.where(c > 0, self.bump(x, y, features), 0)
        return np.stack([x, y, z], -1)

    def params(self, x, y):
        """The (angle, t) of a front view point."""
        j = self.jaw(np.abs(x))
        t = np.where(y < T1, (y - j) / (T1 - j) * T1, y)
        n = self.nf(t)
        a = np.clip(np.abs(x) / self.w(t), 0, 0.99999)
        return np.arctan2(a, (1 - a ** n) ** (1 / n)) * np.sign(np.where(x == 0, 1, x)), t

    def normal(self, p, soft=0.55):
        """Clean anime shading: the smooth head's own normal, blended with a sphere's, features left out."""
        p = np.asarray(p, float)
        c = np.array([0, 0.48, self.cz - 0.02])
        ball = (p - c) * [1.0, 0.55, 1.0]
        ball /= np.linalg.norm(ball, axis=-1, keepdims=True)
        h = 0.01
        x, y = p[..., 0], np.clip(p[..., 1], 0.02, 0.97)
        dx = self.front(x + h, y, False) - self.front(x - h, y, False)
        dy = self.front(x, y + h, False) - self.front(x, y - h, False)
        n = np.cross(dx, dy)
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
        front = smooth(-0.02, 0.2, p[..., 2])[..., None]
        n = ball * (1 - (1 - soft) * front) + n * (1 - soft) * front
        return n / np.linalg.norm(n, axis=-1, keepdims=True)

    # --- the drawing's curves ----------------------------------------------------------------------------------
    def eye_curves(self):
        e = self.spec["eye"]
        k = e["scale"]
        up, lo = np.array(e["upper"]) * k, np.array(e["lower"]) * k
        return (up + [e["x"], e["y"]]), (lo + [e["x"], e["y"]])

    def eye_lines(self, n=17):
        """Upper and lower lid as n points from the inner to the outer corner (her left eye)."""
        def sample(p):
            d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
            f = CubicSpline(d / d[-1], p)
            s = np.linspace(0, 1, n)
            return f(s)
        u, l = self.eye_curves()
        return sample(u), sample(l)

    def mouth_lines(self, n=13):
        m = self.spec["mouth"]
        x = np.linspace(-1, 1, n)
        y = m["y"] + m["curve"] * x ** 2 * m["half"] - 0.004 * np.exp(-(x / 0.22) ** 2)
        gap = 0.0012 * (1 - x ** 2)
        return np.stack([x * m["half"], y + gap], -1), np.stack([x * m["half"], y - gap], -1)

    # --- expressions: warps of the front view -----------------------------------------------------------------
    def lid_warp(self, p, close, shape, raise_=0.0, lower=0.0):
        """Moves the lids. close 0..1 toward the closed line; shape -1 (lashes hang down) .. +1 (a smiling arch)."""
        p = np.array(p, float)
        side = np.where(p[:, 0] >= 0, 1.0, -1.0)
        x, y = np.abs(p[:, 0]), p[:, 1]
        u, l = self.eye_lines(41)
        lo, hi = u[0, 0], u[-1, 0]
        q = np.clip(x, lo, hi)
        uy = np.interp(q, u[:, 0], u[:, 1])
        ly = np.interp(q, l[:, 0], l[:, 1])
        s = (q - lo) / (hi - lo)
        corner = u[0, 1] * (1 - s) + u[-1, 1] * s
        arch = 4 * s * (1 - s)
        depth = (corner - ly).max()
        line = corner - depth * 0.72 * arch if shape < 0 else corner + (shape * 0.050 - 0.028) * arch - 0.016
        dy_up = close * (line - uy) + raise_ * arch
        dy_lo = close * (line - ly) - lower * arch
        near = np.exp(-((x - q) / 0.03) ** 2) * (1 - smooth(0.045, 0.095, y - uy))
        above = y >= (uy + ly) / 2
        d = np.where(above, dy_up * np.exp(-(np.maximum(y - uy, 0) / 0.075) ** 2),
                     dy_lo * np.exp(-(np.maximum(ly - y, 0) / 0.05) ** 2))
        out = p.copy()
        out[:, 1] += d * near
        return out

    def mouth_warp(self, p, open_=0.0, wide=0.0, up=0.0, corners=0.0, round_=0.0):
        """open_: how far the lower lip drops. wide: corners outward. corners: corners up. round_: pucker."""
        p = np.array(p, float)
        m = self.spec["mouth"]
        x, y = p[:, 0], p[:, 1]
        hw = m["half"]
        up_, lo_ = self.mouth_lines(41)
        line = np.interp(x, up_[:, 0], (up_[:, 1] + lo_[:, 1]) / 2)  # between the lips: each lip knows its side
        s = np.clip(np.abs(x) / hw, 0, 1)
        lens = np.sqrt(np.maximum(1 - s ** 2, 0)) if round_ > 0.3 else (1 - s ** 2) ** 0.62
        low = y < line
        fall = np.where(low, np.exp(-(np.maximum(line - y, 0) / 0.13) ** 2), np.exp(-(np.maximum(y - line, 0) / 0.045) ** 2))
        out = p.copy()
        out[:, 1] += np.where(low, -open_ * lens, up * lens) * fall
        ring = np.exp(-((y - line) / 0.05) ** 2 - (np.maximum(np.abs(x) - hw, 0) / 0.05) ** 2)
        out[:, 0] += x * (wide - 0.55 * round_) * ring
        out[:, 1] += corners * s ** 2 * ring
        return out

    def brow_warp(self, p, up=0.0, inner=0.0, outer=0.0):
        p = np.array(p, float)
        b = self.spec["brow"]
        x = np.abs(p[:, 0])
        near = np.exp(-((p[:, 1] - b["y"]) / 0.07) ** 2)
        s = np.clip((x - b["inner"]) / (b["outer"] - b["inner"]), 0, 1)
        p[:, 1] += (up + inner * (1 - s) ** 1.5 + outer * s ** 1.5) * near * smooth(0, b["inner"], x + 0.02)
        return p


# The expressions. Each entry: lid close/shape/raise/lower, mouth settings, brows. ARKit's 52 are added in arkit().
def expressions() -> dict[str, dict]:
    return {
        "blink": {"lid": (1, -1)}, "blinkLeft": {"lid": (1, -1), "side": 1}, "blinkRight": {"lid": (1, -1), "side": -1},
        "aa": {"mouth": dict(open_=0.078, up=0.010, wide=0.10)},
        "ih": {"mouth": dict(open_=0.034, up=0.008, wide=0.24)},
        "ou": {"mouth": dict(open_=0.034, up=0.014, round_=0.85)},
        "ee": {"mouth": dict(open_=0.048, up=0.010, wide=0.12)},
        "oh": {"mouth": dict(open_=0.062, up=0.018, round_=0.55)},
        "happy": {"lid": (1, 1), "mouth": dict(open_=0.058, up=0.0, wide=0.28, corners=0.022), "brow": dict(up=0.014)},
        "sad": {"lid": (0.24, -1), "mouth": dict(corners=-0.018, wide=-0.12), "brow": dict(inner=0.034, outer=-0.018)},
        "angry": {"lid": (0.16, -1), "mouth": dict(corners=-0.014, wide=-0.05), "brow": dict(inner=-0.030, outer=0.012, up=-0.008)},
        "surprised": {"lid": (0, -1, 0.009, 0.004), "mouth": dict(open_=0.045, up=0.012, round_=0.42), "brow": dict(up=0.038)},
        "relaxed": {"lid": (0.34, -1), "mouth": dict(corners=0.016, wide=0.12), "brow": dict(up=0.006, outer=-0.008)},
    }


def warp(head: Head, e: dict, p: np.ndarray) -> np.ndarray:
    out = np.array(p, float)
    if "lid" in e:
        out = head.lid_warp(out, *e["lid"])
    if "brow" in e:
        out = head.brow_warp(out, **e["brow"])
    if "mouth" in e:
        out = head.mouth_warp(out, **e["mouth"])
    if e.get("side"):
        keep = np.sign(p[:, 0]) != e["side"]
        out[keep] = p[keep]
    return out


def offset_loop(loop, k, centre):
    return centre + (loop - centre) * k


def skin_mesh(head: Head):
    """The head's skin: verts, tris, front-view coordinates (nan where not on the front), loops round eye and mouth."""
    u, l = head.eye_lines(17)
    eye = np.r_[u, l[-2:0:-1]]
    ec = np.array([head.spec["eye"]["x"], head.spec["eye"]["y"]])
    mu, ml = head.mouth_lines(13)
    right = mu[:, 0] >= -1e-9
    mhu, mhl = mu[right], ml[right]
    mloop = np.r_[mhu, mhl[-2::-1]]  # half: centre top, corner, centre bottom
    mc = np.array([0, head.spec["mouth"]["y"]])
    pts = [eye] + [offset_loop(eye, k, ec) for k in (1.13, 1.32, 1.6)]
    pts += [mloop]
    for d in (0.010, 0.024, 0.044):
        r = mloop.copy()
        half = head.spec["mouth"]["half"]
        a = np.linspace(np.pi / 2, -np.pi / 2, len(r))
        r = mc + np.stack([np.cos(a) * (half + d), np.sin(a) * d * 1.25], -1)
        r[0, 0] = r[-1, 0] = 0
        pts.append(r)
    feature = np.concatenate(pts)
    fth, ft = head.params(feature[:, 0], feature[:, 1])
    feat = np.stack([fth, ft], -1)
    # A grid everywhere else.
    ths = np.r_[np.linspace(0, 1.35, 17), np.linspace(1.35, np.pi, 13)[1:]]
    ts = np.r_[np.linspace(0, 0.62, 23), np.linspace(0.62, 0.97, 10)[1:]]
    g = np.stack(np.meshgrid(ths, ts, indexing="ij"), -1).reshape(-1, 2)
    m = np.array([0.40, 1.0])
    from scipy.spatial import cKDTree
    d, _ = cKDTree(feat * m).query(g * m)
    xy = head.around(g[:, 0], g[:, 1])[:, :2]
    onfront = g[:, 0] < np.pi / 2
    in_eye = onfront & inside(xy, offset_loop(eye, 1.6, ec))
    in_mouth = onfront & (np.abs(xy[:, 0]) < head.spec["mouth"]["half"] + 0.044) & (np.abs(xy[:, 1] - mc[1]) < 0.05)
    g = g[(d > 0.013) & ~in_eye & ~in_mouth]
    all_ = np.r_[feat, g]
    # The closed lips are a slit: held open while triangulating, so no triangle bridges them.
    first = sum(len(p) for p in pts[:4])
    apart = all_.copy()
    lens = 0.005 * (1 - (mloop[:, 0] / head.spec["mouth"]["half"]) ** 2)
    apart[first:first + len(mloop), 1] += np.where(np.arange(len(mloop)) < len(mhu), lens, -lens)
    tri = Delaunay(apart * m).simplices
    c = all_[tri].mean(axis=1)
    cxy = head.around(c[:, 0], c[:, 1])[:, :2]
    ctest = np.r_[feature, head.around(g[:, 0], g[:, 1])[:, :2]][tri].mean(axis=1)
    front = c[:, 0] < np.pi / 2
    drop = front & (inside(ctest, eye) | inside(ctest, mloop))
    on_eye, on_mouth = tri < len(eye), (tri >= first) & (tri < first + len(mloop))
    tri = tri[~(drop | on_eye.all(axis=1) | on_mouth.all(axis=1))]
    front2d = np.r_[feature, np.where((g[:, 0] < np.pi / 2 - 1e-6)[:, None], head.around(g[:, 0], g[:, 1])[:, :2], np.nan)]
    v = np.r_[head.front(feature[:, 0], feature[:, 1]), head.around(g[:, 0], g[:, 1])]
    params = all_
    # Crown fan and the underside of the jaw, down into the neck.
    ring_top = np.flatnonzero(np.isclose(params[:, 1], 0.97))
    ring_low = np.flatnonzero(np.isclose(params[:, 1], 0.0, atol=1e-9))
    extra_v, extra_t = [], []
    base = len(v)
    top = ring_top[np.argsort(params[ring_top, 0])]
    extra_v.append(np.array([[0, 1.0, head.cz]]))
    extra_t += [[base, a, b] for a, b in zip(top[:-1], top[1:])]
    low = ring_low[np.argsort(params[ring_low, 0])]
    prev, at = low, base + 1
    th = params[low, 0]
    neck = np.stack([0.17 * np.sin(th), np.full(len(th), 0.09), -0.10 + 0.17 * np.cos(th)], -1)
    for s in (0.12, 0.35, 0.65, 1.0):
        q = v[low] * (1 - s) + neck * s
        q[:, 1] -= 0.018 * np.sin(np.pi * s) * (th < 1.6) - 0
        extra_v.append(q)
        now = np.arange(at, at + len(low))
        for i in range(len(low) - 1):
            extra_t += [[prev[i], now[i], now[i + 1]], [prev[i], now[i + 1], prev[i + 1]]]
        prev, at = now, at + len(low)
    v = np.concatenate([v] + extra_v)
    front2d = np.r_[front2d, np.full((len(v) - len(front2d), 2), np.nan)]
    # The jaw's edge follows an open mouth too.
    tri = np.r_[tri, np.array(extra_t)]
    # Outward winding for the right half, then mirror.
    a, b, c3 = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    out = np.einsum("ij,ij->i", np.cross(b - a, c3 - a), (a + b + c3) / 3 - [0, 0.45, head.cz])
    tri[out < 0] = tri[out < 0][:, ::-1]
    mid = np.abs(v[:, 0]) < 1e-6
    v[mid, 0] = 0
    mirror = np.where(mid, np.arange(len(v)), 0)
    mirror[~mid] = len(v) + np.arange((~mid).sum())
    v2 = np.r_[v, v[~mid] * [-1, 1, 1]]
    f2 = np.r_[front2d, front2d[~mid] * [-1, 1]]
    tri = np.r_[tri, mirror[tri][:, ::-1]]
    return v2, tri, f2


def inside(p, poly):
    x, y = p[:, 0], p[:, 1]
    a, b = poly, np.roll(poly, -1, axis=0)
    hit = np.zeros(len(p), bool)
    for (x1, y1), (x2, y2) in zip(a, b):
        if y1 == y2:
            continue
        hit ^= ((y1 > y) != (y2 > y)) & (x < (x2 - x1) * (y - y1) / (y2 - y1) + x1)
    return hit


def ribbon(line, thick_out, thick_in):
    """A 2D line with a thickness on each side: 2n points and their triangles."""
    d = np.gradient(line, axis=0)
    n = np.stack([-d[:, 1], d[:, 0]], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    a, b = line + n * np.asarray(thick_out)[:, None], line - n * np.asarray(thick_in)[:, None]
    k = len(line)
    t = [[i, k + i, i + 1] for i in range(k - 1)] + [[i + 1, k + i, k + i + 1] for i in range(k - 1)]
    return np.r_[a, b], np.array(t)
