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
        self.w, self.b = curve(h["width"]), curve(h["back"])
        jaw = curve(h["jaw"])
        self.jaw = lambda x: jaw(np.abs(x) * (1 - np.exp(-np.abs(x) / 0.018)))  # a rounded chin, not a corner on the middle line
        self.nf = curve(h["squareness"])
        self.cz = h["middle"]
        self.nose = n = h["nose"]
        # The profile is the face's own midline, as a side drawing shows it. The broad face passes under the nose and
        # the lips; what the profile adds to it fades out sideways, quickly at the nose and slowly at the chin.
        self.profile = curve(sorted(h["profile"]))
        my = spec["mouth"]["y"]
        ys = np.r_[0.0, 0.03, 0.07, n["y"] - 0.045, n["y"] + 0.20, [y for y in (0.55, 0.62, 0.70, 0.78, 0.86, 0.93, 0.97, 1.0) if y > n["y"] + 0.23]]
        self.f = curve(np.stack([ys, self.profile(ys)], -1))
        self.plate = self.eye_plate()
        self.fade = curve([[0, 0.12], [my - 0.05, 0.075], [my, 0.052], [n["y"] - 0.032, 0.040], [n["y"], n["wide"]], [n["y"] + 0.14, n["wide"] * 1.3], [n["y"] + 0.2, 0.1]])

    def eye_plate(self):
        """How far each eye's outer part stands before the round head, by x. On a round head the far eye of a three-quarter
        view runs over the edge and is cut there; a drawing narrows it whole. So from its inner corner the eye lies on a
        flatter plane. Only z changes: seen from the front nothing moves."""
        e = self.spec["eye"]
        y = e["y"]
        xs = e["x"] + np.array([e["upper"][0][0], e["upper"][-1][0]]) * e["scale"]
        x = np.linspace(0, float(self.w(y)), 200)
        z = self.cz + (self.f(y) - self.cz) * np.maximum(1 - (x / x[-1]) ** self.nf(y), 0) ** (1 / self.nf(y))
        slope = -np.gradient(z, x)
        first = float(np.interp(xs[0], x, slope))
        last = max(np.tan(np.radians(e.get("plane", 24.0))), first)
        s = np.clip((x - xs[0]) / (xs[1] - xs[0]), 0, 1)
        flat = np.interp(xs[0], x, z) - (xs[1] - xs[0]) * (first * s + (last - first) * s ** 2 / 2)
        gain = np.where(x < xs[0], 0, np.maximum(flat - z, 0))
        end = np.interp(xs[1], x, gain)
        out = x > xs[1]
        gain[out] = end * (1 - smooth(0, 1, (x[out] - xs[1]) / (0.4 * (x[-1] - xs[1]))))
        return lambda q: np.interp(np.abs(q), x, gain)

    # --- the surface -------------------------------------------------------------------------------------------
    def bump(self, x, y, features=True):
        """Forward relief: nose, lips, the eyes' shallow sockets."""
        if not features:
            return 0 * x
        e = self.spec["eye"]
        z = (self.profile(y) - self.f(y)) * np.exp(-np.abs(x / self.fade(y)) ** 1.8)
        return z + self.lift(x, y) - e["socket"] * np.exp(-((np.abs(x) - e["x"]) / 0.12) ** 2 - ((y - e["y"]) / 0.09) ** 2)

    def lift(self, x, y):
        """What the eyes' flatter plane adds to the round face; nothing by the time the brows begin, or they would come out through the fringe."""
        y0 = self.spec["eye"]["y"]
        return self.plate(x) * smooth(y0 - 0.27, y0 - 0.05, y) * (1 - smooth(y0 + 0.02, y0 + 0.13, y))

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
        r = r * (1 - 0.30 * smooth(0, 0.9, -c) * (1 - smooth(0, 0.42, t)))  # behind the ears the head runs in to the nape
        x = w * s * r
        z = self.cz + np.where(c > 0, self.f(t) + grow - self.cz, self.cz - self.b(t) + grow) * c * r
        jx = np.where(c > 0, np.abs(x), w)
        j = self.jaw(jx)
        j = j + (0.40 - j) * smooth(-0.3, 0.45, -c)  # past the earlobe the jaw's edge climbs behind the ear
        y = np.where(t < T1, j + (T1 - j) * t / T1, t)
        z = z + np.where(c > 0, self.bump(x, y, features), 0)
        return np.stack([x, y, z], -1)

    def within(self, p, share):
        """Front-view points kept inside the face's outline: no further out than a share of its half width there."""
        side, p = np.where(p[:, 0] < 0, -1.0, 1.0), np.abs(p) * [1, 0] + p * [0, 1]
        x = np.linspace(0, 0.45, 226)
        j = self.jaw(x)
        t = np.where(p[:, 1:] < T1, (p[:, 1:] - j) / (T1 - j) * T1, p[:, 1:])
        out = (t < 0) | (x > self.w(np.maximum(t, 0)))
        edge = np.where(out.any(axis=1), x[np.argmax(out, axis=1)], x[-1])
        return np.stack([np.minimum(p[:, 0], edge * share) * side, p[:, 1]], -1)

    def params(self, x, y):
        """The (angle, t) of a front view point."""
        j = self.jaw(np.abs(x))
        t = np.where(y < T1, (y - j) / (T1 - j) * T1, y)
        n = self.nf(t)
        a = np.clip(np.abs(x) / self.w(t), 0, 0.99999)
        return np.arctan2(a, (1 - a ** n) ** (1 / n)) * np.sign(np.where(x == 0, 1, x)), t

    def normal(self, p, soft=0.55):
        """Clean anime shading: the smooth head's own normal, blended with a sphere's, features left out."""
        p = np.array(p, float)
        p[..., 2] -= np.where(p[..., 2] > self.cz, self.lift(p[..., 0], p[..., 1]), 0)  # the eyes' plane is not shaded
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

    def chin(self):
        """The place on the front of the chin where a hand rests, and the skin's own direction there: forward and down."""
        at = lambda y: self.front(0.0, y + self.jaw(0.0))
        p, slope = at(0.030), at(0.045) - at(0.012)
        n = np.array([0, -slope[2], slope[1]])
        n = n / np.linalg.norm(n) + [0, -0.75, 0]  # between the front of the chin and its underside
        return p, n / np.linalg.norm(n)

    # --- the drawing's curves ----------------------------------------------------------------------------------
    def eye_curves(self):
        e = self.spec["eye"]
        k = e["scale"]
        up, lo = np.array(e["upper"]) * k, np.array(e["lower"]) * k
        # At rest the upper lid hangs a little lower than drawn wide awake: a stare is a lid that never relaxes.
        up[:, 1] -= (1 - e.get("open", 0.9)) * (up[:, 1] - np.interp(up[:, 0], lo[:, 0], lo[:, 1]))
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
        x = -np.cos(np.linspace(0, np.pi, n))  # closer together at the corners, so a round mouth is round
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

    def mouth_warp(self, p, open_=0.0, wide=0.0, up=0.0, corners=0.0, round_=0.0, shift=0.0, jaw=0.0, lift=0.0, roll_up=0.0, roll_low=0.0):
        """open_: how far the lower lip drops. up: how far the upper one rises. wide: corners outward. corners: corners
        up. round_: pucker. shift: the mouth sideways. jaw: everything below it sideways. lift: both lips up.
        roll_up, roll_low: a lip turned in."""
        p = np.array(p, float)
        m = self.spec["mouth"]
        x, y = p[:, 0], p[:, 1]
        hw = m["half"]
        up_, lo_ = self.mouth_lines(41)
        line = np.interp(x, up_[:, 0], (up_[:, 1] + lo_[:, 1]) / 2)  # between the lips: each lip knows its side
        s = np.clip(np.abs(x) / hw, 0, 1)
        k = smooth(0.2, 0.5, round_)
        lens = np.sqrt(np.maximum(1 - s ** 2, 0)) * k + (1 - s ** 2) ** 0.62 * (1 - k)
        low = y < line
        below, over = np.maximum(line - y, 0), np.maximum(y - line, 0)
        fall = np.where(low, np.exp(-(below / 0.13) ** 2), np.exp(-(over / 0.045) ** 2))
        out = p.copy()
        out[:, 1] += np.where(low, -open_ * lens, up * lens) * fall
        ring = np.exp(-((y - line) / 0.05) ** 2 - (np.maximum(np.abs(x) - hw, 0) / 0.05) ** 2)
        # A round mouth is level: its corners give up the resting smile.
        level = m["y"] - np.interp(np.abs(x), up_[20:, 0], (up_[20:, 1] + lo_[20:, 1]) / 2)
        out[:, 0] += x * (wide - 0.55 * round_) * ring + shift * ring + jaw * smooth(m["y"] + 0.03, m["y"] - 0.05, y)
        out[:, 1] += (corners * s ** 2 + lift + level * k) * ring
        out[:, 1] += roll_low * below / 0.02 * np.exp(-(below / 0.02) ** 2) * ring - roll_up * over / 0.015 * np.exp(-(over / 0.015) ** 2) * ring
        return out

    def nose_warp(self, p, up=0.0):
        p = np.array(p, float)
        n = self.nose
        p[:, 1] += up * np.exp(-((np.abs(p[:, 0]) - 0.03) / 0.03) ** 2 - ((p[:, 1] - n["y"]) / 0.04) ** 2)
        return p

    def cheek_warp(self, p, up=0.0):
        p = np.array(p, float)
        e = self.spec["eye"]
        p[:, 1] += up * np.exp(-((np.abs(p[:, 0]) - e["x"]) / 0.09) ** 2 - ((p[:, 1] - e["y"] + 0.13) / 0.05) ** 2)
        return p

    def brow_warp(self, p, up=0.0, inner=0.0, outer=0.0):
        p = np.array(p, float)
        b = self.spec["brow"]
        x = np.abs(p[:, 0])
        near = np.exp(-((p[:, 1] - b["y"]) / 0.07) ** 2)
        s = np.clip((x - b["inner"]) / (b["outer"] - b["inner"]), 0, 1)
        p[:, 1] += (up + inner * (1 - s) ** 1.5 + outer * s ** 1.5) * near * smooth(0, b["inner"], x + 0.02)
        return p


# The expressions. Each entry: lid close/shape/raise/lower, mouth settings, brows; "iris" scales it and moves it;
# "push" is (how far forward, x, y, how wide): cheeks and lips that leave the drawing's plane.
def expressions() -> dict[str, dict]:
    return {
        "blink": {"lid": (1, -1)}, "blinkLeft": {"lid": (1, -1), "side": 1}, "blinkRight": {"lid": (1, -1), "side": -1},
        "aa": {"mouth": dict(open_=0.078, up=0.010, wide=0.10)},
        "ih": {"mouth": dict(open_=0.034, up=0.008, wide=0.24)},
        "ou": {"mouth": dict(open_=0.026, up=0.018, round_=0.95), "push": (0.012, 0, "mouth", 0.05)},
        "ee": {"mouth": dict(open_=0.046, up=0.010, wide=0.14)},
        "oh": {"mouth": dict(open_=0.050, up=0.022, round_=0.62), "push": (0.006, 0, "mouth", 0.05)},
        "happy": {"lid": (1, 1), "cheek": 0.014, "mouth": dict(open_=0.058, up=0.0, wide=0.28, corners=0.020), "brow": dict(up=0.014)},
        "sad": {"lid": (0.24, -1), "mouth": dict(corners=-0.026, wide=-0.12), "brow": dict(inner=0.034, outer=-0.018)},
        "angry": {"lid": (0.16, -1), "mouth": dict(corners=-0.024, wide=-0.08), "brow": dict(inner=-0.046, outer=0.022, up=-0.012)},
        "surprised": {"lid": (0, -1, 0.014, 0.007), "mouth": dict(open_=0.062, up=0.026, round_=0.74), "brow": dict(up=0.052, inner=0.006), "iris": (0.84, 0, 0)},
        "relaxed": {"lid": (0.34, -1), "mouth": dict(corners=0.012, wide=0.14), "brow": dict(up=0.006, outer=-0.008)},
    }


def arkit() -> dict[str, dict]:
    """ARKit's 52 blend shapes, by Apple's names. Left is her left. jawOpen with mouthClose shuts the lips again."""
    out = {
        "jawOpen": {"mouth": dict(open_=0.078)}, "jawForward": {"push": (0.022, 0, 0.05, 0.13)},
        "jawLeft": {"mouth": dict(jaw=0.026, shift=0.010)}, "jawRight": {"mouth": dict(jaw=-0.026, shift=-0.010)},
        "mouthClose": {"mouth": dict(open_=-0.078), "still_jaw": True},
        "mouthFunnel": {"mouth": dict(open_=0.026, up=0.018, round_=0.62), "still_jaw": True, "push": (0.014, 0, "mouth", 0.05)},
        "mouthPucker": {"mouth": dict(open_=0.006, up=0.006, round_=1.0), "still_jaw": True, "push": (0.018, 0, "mouth", 0.045)},
        "mouthLeft": {"mouth": dict(shift=0.022)}, "mouthRight": {"mouth": dict(shift=-0.022)},
        "mouthRollLower": {"mouth": dict(roll_low=0.010)}, "mouthRollUpper": {"mouth": dict(roll_up=0.008)},
        "mouthShrugLower": {"mouth": dict(lift=0.010), "push": (0.004, 0, "mouth", 0.04)}, "mouthShrugUpper": {"mouth": dict(lift=0.007, up=0.002)},
        "browInnerUp": {"brow": dict(inner=0.036, up=0.006)},
        "cheekPuff": {"push": (0.022, 0.17, "mouth", 0.09)}, "tongueOut": {"tongue": True},
    }
    for name, s in (("Left", 1), ("Right", -1)):
        out |= {k + name: e | {"side": s} for k, e in {
            "eyeBlink": {"lid": (1, -1)}, "eyeSquint": {"lid": (0, -1, -0.008, -0.026)}, "eyeWide": {"lid": (0, -1, 0.014, 0.007)},
            "eyeLookUp": {"lid": (0, -1, 0.010, -0.004), "iris": (1, 0, 0.016)}, "eyeLookDown": {"lid": (0, -1, -0.030, 0.004), "iris": (1, 0, -0.020)},
            "eyeLookIn": {"iris": (1, -0.022 * s, 0)}, "eyeLookOut": {"iris": (1, 0.022 * s, 0)},
            "browDown": {"brow": dict(up=-0.014, inner=-0.022)}, "browOuterUp": {"brow": dict(outer=0.034, up=0.004)},
            "cheekSquint": {"lid": (0, -1, 0, -0.018), "cheek": 0.014}, "noseSneer": {"nose": 0.010, "brow": dict(inner=-0.010)},
            "mouthSmile": {"mouth": dict(corners=0.026, wide=0.24)}, "mouthFrown": {"mouth": dict(corners=-0.026)},
            "mouthDimple": {"mouth": dict(corners=0.006, wide=0.16)}, "mouthStretch": {"mouth": dict(corners=-0.008, wide=0.30)},
            "mouthPress": {"mouth": dict(roll_low=0.006, roll_up=0.005, corners=0.003)},
            "mouthLowerDown": {"mouth": dict(open_=0.028), "still_jaw": True}, "mouthUpperUp": {"mouth": dict(up=0.020)}}.items()}
    return out


def warp(head: Head, e: dict, p: np.ndarray) -> np.ndarray:
    p = np.array(p, float)
    out = p.copy()
    if "lid" in e:
        out = head.lid_warp(out, *e["lid"])
    if "brow" in e:
        out = head.brow_warp(out, **e["brow"])
    if "cheek" in e:
        out = head.cheek_warp(out, e["cheek"])
    if "nose" in e:
        out = head.nose_warp(out, e["nose"])
    if "mouth" in e:
        out = head.mouth_warp(out, **e["mouth"])
    if e.get("side"):  # one side only, handed over across the middle
        out = p + (out - p) * smooth(-0.014, 0.014, p[:, 0] * e["side"])[:, None]
    return out


def push(head: Head, e: dict, x, y):
    """How far forward an expression moves a front-view point."""
    if "push" not in e:
        return 0 * x
    far, cx, cy, wide = e["push"]
    cy = head.spec["mouth"]["y"] if cy == "mouth" else cy
    return far * np.exp(-((np.abs(x) - cx) / wide) ** 2 - ((y - cy) / wide) ** 2)


def offset_loop(loop, k, centre):
    return centre + (loop - centre) * k


def skin_mesh(head: Head):
    """The head's skin: verts, tris, front-view coordinates (nan where not on the front), loops round eye and mouth."""
    u, l = head.eye_lines(17)
    eye = np.r_[u, l[-2:0:-1]]
    ec = np.array([head.spec["eye"]["x"], head.spec["eye"]["y"]])
    mu, ml = head.mouth_lines(25)
    right = mu[:, 0] >= -1e-9
    mhu, mhl = mu[right], ml[right]
    mloop = np.r_[mhu, mhl[-2::-1]]  # half: centre top, corner, centre bottom
    mc = np.array([0, head.spec["mouth"]["y"]])
    pts = [eye] + [head.within(offset_loop(eye, k, ec), edge) for k, edge in ((1.13, 0.86), (1.32, 0.90), (1.6, 0.94))]
    pts += [mloop]
    for d in (0.008, 0.016, 0.027, 0.044):
        r = mloop.copy()
        half = head.spec["mouth"]["half"]
        a = np.linspace(np.pi / 2, -np.pi / 2, len(r))
        r = mc + np.stack([np.cos(a) * (half + d), np.sin(a) * d * 1.25], -1)
        r[:, 1] += np.interp(r[:, 0], mhu[:, 0], (mhu[:, 1] + mhl[:, 1]) / 2) - mc[1]  # the rings follow the lips' own curve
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
    in_eye = onfront & inside(xy, pts[3])
    in_mouth = onfront & (np.abs(xy[:, 0]) < head.spec["mouth"]["half"] + 0.044) & (np.abs(xy[:, 1] - mc[1]) < 0.05)
    g = g[(d > 0.013) & ~in_eye & ~in_mouth]
    # The profile lives on the middle line: rows close enough there for a nose, two lips and a round chin.
    my, mid = np.arange(0.012, 0.50, 0.0125), []
    for x in (0.0, 0.013, 0.030):
        q = np.stack([np.full(len(my), x), my + head.jaw(x)], -1)
        mid.append(q[np.abs(q[:, 1] - mc[1]) > 0.063])
    mid = np.stack(head.params(*np.concatenate(mid).T), -1)
    g = np.r_[mid, g[cKDTree(mid * m).query(g * m)[0] > 0.011]]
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
    # It ends inside the neck, and stays above the jaw's edge on the way: that edge alone is the outline, ear to chin.
    nz, r = head.spec["head"].get("neck", [-0.10, 0.10])
    neck = np.stack([0.8 * r * np.sin(th), np.full(len(th), 0.17), nz + 0.8 * r * np.cos(th)], -1)
    for s in (0.12, 0.35, 0.65, 1.0):
        q = v[low] * (1 - s) + neck * s
        k = 1 - smooth(0, 1.4, th)  # under the chin it stays low, as a side drawing has it; further out it lifts away
        up = (1 - (1 - s) ** 1.6) * (1 - k) + s ** 2 * k
        q[:, 1] = v[low, 1] * (1 - up) + neck[:, 1] * up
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
