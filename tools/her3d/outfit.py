"""The body and its clothes: a blouse and vest from the body's own surface, a long pleated skirt, boots, a bow."""
from __future__ import annotations

from pathlib import Path

import numpy as np
import fast_simplification
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree

from face import smooth
from head_parts import rgb, mix


class Body:
    def __init__(self, spec):
        d = np.load(Path(__file__).with_name("base_body.npz"))
        self.bones = [str(b) for b in d["bones"]]
        self.parents = [str(b) for b in d["parents"]]
        self.quads = d["quads"].astype(int)
        s = spec["body"]
        v, j = d["verts"].astype(float), d["joints"].astype(float)
        J = {b: j[i] for i, b in enumerate(self.bones)}
        sh = J["leftUpperArm"]
        # Slimmer limbs and neck, about each bone's axis.
        arm = np.clip((np.abs(v[:, 0]) - 0.13) / 0.08, 0, 1)
        hand = np.clip((np.abs(v[:, 0]) - 0.56) / 0.04, 0, 1)
        k = 1 + (s["arm"] - 1) * arm * (1 - hand) + (s["hand"] - 1) * hand
        for ax in (1, 2):
            v[:, ax] = sh[ax] + (v[:, ax] - sh[ax]) * np.where(arm > 0, k, 1)
        leg = smooth(0.80, 0.70, v[:, 1]) * (np.abs(v[:, 0]) < 0.3)
        c = np.stack([np.sign(v[:, 0]) * J["leftUpperLeg"][0], np.full(len(v), J["leftUpperLeg"][2])], -1)
        foot = smooth(0.12, 0.05, v[:, 1])
        for i, ax in enumerate((0, 2)):
            v[:, ax] = c[:, i] + (v[:, ax] - c[:, i]) * (1 + (s["leg"] - 1) * leg * (1 - foot * (i == 1)))
        neck = smooth(1.30, 1.35, v[:, 1]) * (np.abs(v[:, 0]) < 0.12)
        zc = J["neck"][2] + (J["head"][2] - J["neck"][2]) * np.clip((v[:, 1] - J["neck"][1]) / 0.1, 0, 1) - 0.012
        v[:, 0] *= 1 + (s["neck"] - 1) * neck
        v[:, 2] = zc + (v[:, 2] - zc) * (1 + (s["neck"] - 1) * neck)
        waist = np.exp(-((v[:, 1] - 0.975) / 0.075) ** 2) * (np.abs(v[:, 0]) < 0.2)
        v[:, 0] *= 1 + (s["waist"] - 1) * waist
        # Narrower shoulders pull the arms in.
        cut = s["shoulders"]
        def pull(p):
            x = np.abs(p[:, 0])
            p[:, 0] = np.sign(p[:, 0]) * (x - cut * smooth(0.05, 0.15, x) * smooth(1.0, 1.15, p[:, 1]))
        pull(v), pull(j)
        # Level shoulders: the arms and the slope up to the neck rise together.
        def lift(p):
            p[:, 1] += s["shoulder_lift"] * smooth(0.035, 0.12, np.abs(p[:, 0])) * smooth(1.05, 1.22, p[:, 1])
        lift(v), lift(j)
        self.v, self.j = v, j
        self.skin, self.weights = d["skin"].astype(int), d["weights"].astype(float)
        self.tree = cKDTree(v)
        self.J = {b: j[i] for i, b in enumerate(self.bones)}

    def region(self, keep):
        q = self.quads[keep[self.quads].all(axis=1)]
        used = np.unique(q)
        m = np.full(len(self.v), -1)
        m[used] = np.arange(len(used))
        return self.v[used].copy(), m[q]

    def weigh(self, p, allow=None, k=8):
        """Bone weights for points near the body, averaged from the nearest skin."""
        d, i = self.tree.query(p, k=k)
        g = 1 / (d + 0.004) ** 2
        W = np.zeros((len(p), len(self.bones)))
        for n in range(k):
            for a in range(4):
                np.add.at(W, (np.arange(len(p)), self.skin[i[:, n], a]), g[:, n] * self.weights[i[:, n], a])
        if allow is not None:
            W[:, [b not in allow for b in self.bones]] = 0
        W /= W.sum(axis=1, keepdims=True)
        return W


def fit(spec, J):
    """Moves points of the base figure to a drawing's own heights, widths and arm length. Without one, nothing moves."""
    f = spec.get("fit")
    if not f:
        return lambda p: np.array(p, float)
    knots = np.array(f["y"], float)
    knots = np.r_[knots, [knots[-1] + [0.3, 0.3]]]
    up = PchipInterpolator(knots[:, 0], knots[:, 1])
    sh = J["leftUpperArm"]
    scale = PchipInterpolator([0, 0.80, spec["outfit"]["waist"], sh[1] - 0.10, sh[1] + 0.3], [1, 1, f["waist"], f["shoulder"], f["shoulder"]])

    def move(p):
        p = np.array(p, float)
        x, y = np.abs(p[:, 0]), p[:, 1]
        k = scale(y)
        k = 1 + (k - 1) * np.maximum(smooth(0.05, 0.11, x), smooth(sh[1] + 0.06, sh[1] + 0.02, y))
        a = smooth(sh[0] - 0.03, sh[0] + 0.05, x) * (y > 1.0)
        p[:, 0] = np.sign(p[:, 0]) * np.where((x > sh[0]) & (y > 1.0), sh[0] * f["shoulder"] + (x - sh[0]) * f["arm"], x * k)
        if "hand" in f:  # about the wrist
            w = np.array([J["leftHand"][0], sh[1], J["leftHand"][2]])
            k = 1 + (f["hand"] - 1) * smooth(w[0] - 0.02, w[0] + 0.02, x)[:, None]
            q = np.stack([x, y, p[:, 2]], -1)
            q = w + (q - w) * k
            p[:, 0] += np.sign(p[:, 0]) * (q[:, 0] - x) * f["arm"]
            y, p[:, 2] = q[:, 1], q[:, 2]
        p[:, 1] = up(y) * (1 - a) + (y - sh[1] + up(sh[1])) * a
        if "front" in f:
            deep = 1 + (np.interp(y, *np.array(f["front"]).T) - 1) * smooth(0.90, 0.95, y) * smooth(1.29, 1.24, y) * (1 - a)
            p[:, 2] = np.where(p[:, 2] > 0, p[:, 2] * deep, p[:, 2])
        if "feet" in f:
            foot, (apart, wide, long) = smooth(0.70, 0.30, y), f["feet"]
            hip = J["leftUpperLeg"][0]
            p[:, 0] = np.sign(p[:, 0]) * (np.abs(p[:, 0]) * (1 - foot) + (apart + (x - hip) * wide) * foot)
            p[:, 2] *= 1 + (long - 1) * smooth(0.25, 0.05, y)
        return p
    return move


def triangles(q):
    return np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]


def relax(v, tri, rounds, keep_edges=True, amount=0.6):
    n = len(v)
    e = np.r_[tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]
    a = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)).tocsr()
    a.data[:] = 1
    m = diags(1 / np.maximum(np.asarray(a.sum(axis=1)).ravel(), 1)) @ a
    fixed = np.zeros(n, bool)
    if keep_edges:
        s = np.sort(e, axis=1)
        u, c = np.unique(s, axis=0, return_counts=True)
        fixed[np.unique(u[c == 1])] = True
    for _ in range(rounds):
        new = v + amount * (m @ v - v)
        new[fixed] = v[fixed]
        v = new
    return v


def normals(v, tri):
    n = np.zeros_like(v)
    f = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    for i in range(3):
        np.add.at(n, tri[:, i], f)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


def simplify(v, tri, target):
    if len(tri) <= target:
        return v, tri
    a, b = fast_simplification.simplify(v.astype(np.float32), tri.astype(np.int32), target_reduction=1 - target / len(tri), agg=3)
    return a.astype(float), b.astype(int)


def part(v, tri, n, uv, W, material):
    return dict(verts=v, tris=tri, normals=n, uv=uv, W=W, material=material)


BELT = 0.016  # how far the belt stands off the body
PANEL = (0.75, 0.90, 1.42)  # the top's texture: half its width, its lowest and highest point, in metres


def top_texture(spec, pal, J, w=2048):
    """Front panel on the left half, back panel on the right: a cream blouse under a fitted vest."""
    hx, y0, y1 = PANEL
    ph = int(w / 2 * (y1 - y0) / (2 * hx))
    s = 2
    im = Image.new("RGB", (w * s, ph * s), rgb(pal["blouse"]))
    d = ImageDraw.Draw(im)
    scale = w * s / 2 / (2 * hx)
    o = spec["outfit"]
    for panel in (0, 1):
        ox = panel * w * s / 2
        px = lambda x, y: (ox + (x + hx) * scale, (y1 - y) * scale)
        for side in (1, -1):
            x0 = o["cuff"]
            d.polygon([px(side * x0, 1.0), px(side * (x0 + 0.08), 1.0), px(side * (x0 + 0.08), 1.4), px(side * x0, 1.4)], fill=mix(pal["blouse"], pal["blouse_shade"], 0.25))
            for k in (0.0, 0.034):
                d.line([px(side * (x0 + k), 1.0), px(side * (x0 + k), 1.4)], fill=rgb(pal["trim"]), width=int(0.004 * scale))
        neck = o["neckline"] if panel == 0 else o["neckline_back"]
        half = [(0.0, neck), (0.035, neck + 0.055), (0.062, 1.285), (0.080, 1.33), (0.106, 1.33), (0.110, 1.24), (0.112, 1.19), (0.125, 1.155), (0.20, 1.12), (0.20, 0.88), (0, 0.88)]
        pts = [px(x, y) for x, y in half] + [px(-x, y) for x, y in half[::-1]]
        d.polygon(pts, fill=rgb(pal["vest"]))
        edge = [px(-x, y) for x, y in half[3::-1]] + [px(x, y) for x, y in half[1:4]]
        d.line(edge, fill=rgb(pal["trim"]), width=int(0.0055 * scale), joint="curve")
        for side in (1, -1):
            d.line([px(side * x, y) for x, y in half[4:9]], fill=rgb(pal["trim"]), width=int(0.004 * scale), joint="curve")
            dart = [(0.066, 0.88), (0.060, 0.98), (0.070, 1.08), (0.092, 1.14)]
            d.line([px(side * x, y) for x, y in dart], fill=rgb(pal["vest_shade"]), width=int(0.0028 * scale), joint="curve")
        if panel == 0:
            d.line([px(0, neck), px(0, 0.88)], fill=rgb(pal["vest_shade"]), width=int(0.0028 * scale))
            for y in np.arange(neck - 0.03, 0.95, -0.042):
                x, yy = px(0.012, y)
                r = 0.0062 * scale
                d.ellipse([x - r, yy - r, x + r, yy + r], fill=rgb(pal["trim"]), outline=mix(pal["trim"], "#000000", 0.35), width=3)
    return im.resize((w, ph), Image.LANCZOS)


def top(body: Body, spec):
    v0 = body.v
    ax = np.abs(v0[:, 0])
    o = spec["outfit"]
    keep = (v0[:, 1] > o["waist"] - 0.035) & (v0[:, 1] < 1.335) & (ax < o["cuff"] + 0.045)
    v, q = body.region(keep)
    tri = triangles(q)
    W0 = body.weigh(v)
    # Clean edges: the cuffs end on one plane, the neck on one height under the collar.
    v[:, 0] = np.clip(v[:, 0], -(o["cuff"] + 0.036), o["cuff"] + 0.036)
    v[:, 1] = np.where(np.abs(v[:, 0]) < 0.1, np.minimum(v[:, 1], 1.312), v[:, 1])
    v = relax(v, tri, 10)
    torso = np.abs(v[:, 0]) < 0.125
    v = np.where(torso[:, None], relax(v, tri, 26), v)
    # Cloth spans the bust in one soft curve: the front's depth is blurred across the front view.
    front = (v[:, 2] > 0.02) & (np.abs(v[:, 0]) < 0.15) & (v[:, 1] > 0.94) & (v[:, 1] < 1.30)
    near = smooth(0.03, 0.06, v[:, 2]) * smooth(0.145, 0.10, np.abs(v[:, 0])) * smooth(0.98, 1.05, v[:, 1]) * smooth(1.27, 1.22, v[:, 1])
    d2 = ((v[:, None, :2] - v[front][None, :, :2]) ** 2).sum(-1)
    k = np.exp(-d2 / (2 * o["bust_blur"] ** 2)) + 1e-12
    v[:, 2] += (k @ v[front, 2] / k.sum(axis=1) - v[:, 2]) * near
    n = normals(v, tri)
    x = np.abs(v[:, 0])
    sh = body.J["leftUpperArm"]
    puff = o["puff"] * smooth(0.13, 0.20, x) * (1 - smooth(0.2, 0.50, x) * 0.15) + o["bell"] * np.exp(-((x - (o["cuff"] - 0.055)) / 0.075) ** 2)
    puff = puff * (1 - smooth(o["cuff"] - 0.018, o["cuff"] + 0.002, x))
    radial = np.stack([0 * x, v[:, 1] - sh[1], v[:, 2] - sh[2]], -1)
    radial /= np.linalg.norm(radial, axis=1, keepdims=True) + 1e-9
    droop = 1 + 0.45 * (radial[:, 1] < 0) * -radial[:, 1]
    v = v + n * 0.007 + radial * (puff * droop)[:, None]
    if o.get("sleeve"):  # as wide as the drawing's
        along, wide = np.array(o["sleeve"]).T
        want = np.interp((x - sh[0]) / (o["cuff"] + 0.046 - sh[0]), along, wide)
        r = np.linalg.norm(v[:, 1:] - sh[1:], axis=1)
        k = 1 + (want / np.maximum(r, 1e-6) - 1) * smooth(sh[0] - 0.01, sh[0] + 0.07, x)
        v[:, 1:] = sh[1:] + (v[:, 1:] - sh[1:]) * k[:, None]
    v, tri = simplify(v, tri, o["top_triangles"])
    n = relax(normals(v, tri), tri, 6, keep_edges=False)  # few triangles: their own normals leave scraps of shade
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    W = body.weigh(v)
    # Front and back panels each get their own half of the texture.
    front = n[tri].mean(axis=1)[:, 2] >= 0
    f, inv = np.unique(tri[front], return_inverse=True)
    b, inb = np.unique(tri[~front], return_inverse=True)
    vv, nn, ww = np.r_[v[f], v[b]], np.r_[n[f], n[b]], np.r_[W[f], W[b]]
    tt = np.r_[inv.reshape(-1, 3), inb.reshape(-1, 3) + len(f)]
    hx, y0, y1 = PANEL
    u = (vv[:, 0] + hx) / (4 * hx) + 0.5 * (np.arange(len(vv)) >= len(f))
    return part(vv, tt, nn, np.stack([u, (y1 - vv[:, 1]) / (y1 - y0)], -1), ww, "top")


def ring_mesh(rings, closed=True):
    r, n = len(rings), len(rings[0])
    tri = []
    for i in range(r - 1):
        for j in range(n if closed else n - 1):
            a, b = i * n + j, i * n + (j + 1) % n
            tri += [[a, b, b + n], [a, b + n, a + n]]
    return np.concatenate(rings), np.array(tri)


def outline_at(body: Body, y, n, x_max=0.2, centre=(0.0, 0.015)):
    """The body's outline at a height, as a radius for each of n angles (0 front, toward her left)."""
    v = body.v
    near = (np.abs(v[:, 1] - y) < 0.016) & (np.abs(v[:, 0]) < x_max)
    p = v[near][:, [0, 2]] - centre
    a, r = np.arctan2(p[:, 0], p[:, 1]), np.hypot(*p.T)
    want = np.arange(n) / n * 2 * np.pi
    out = np.zeros(n)
    for i, w in enumerate(want):
        d = np.abs((a - w + np.pi) % (2 * np.pi) - np.pi)
        out[i] = r[d < 0.35].max()
    return np.convolve(np.r_[out[-2:], out, out[:2]], np.ones(5) / 5, "valid")


def skirt(body: Body, spec):
    s, o = spec["skirt"], spec["outfit"]
    pl = s["pleats"]
    n = pl * 4
    c = np.array([0.0, 0.015])
    waist = outline_at(body, o["waist"], n) + 0.013
    hip = outline_at(body, 0.84, n) + 0.022
    a = np.arange(n) / n * 2 * np.pi
    rows = s["rows"]
    k = np.linspace(0, 1, rows) ** 1.45
    rings, uv = [], []
    drawn = np.array(s["outline"]).T if s.get("outline") else None
    for t in k:
        y = o["waist"] + (s["hem"] - o["waist"]) * t
        th = np.clip((o["waist"] - y) / (o["waist"] - 0.84), 0, 1)
        r = waist + (hip - waist) * np.sin(th * np.pi / 2) ** 0.9
        fl = np.clip((0.84 - y) / (0.84 - s["hem"]), 0, 1)
        r = r + (s["flare"] - hip.mean()) * (0.62 * fl + 0.38 * fl ** 2)
        if drawn is not None:
            y = s["top"] + (s["hem"] - s["top"]) * t
            half, ahead, behind = (np.interp(t, drawn[0], q) for q in drawn[1:])
            r = 1 / np.hypot(np.sin(a) / half, np.cos(a) / np.where(np.cos(a) > 0, ahead, -behind))
            r = r - s["pleat_depth"] * 0.7 * smooth(0.02, 0.75, t)
        phase = np.arange(n) % 4
        fold = np.array([1.0, 0.75, -1.0, 0.1])[phase]
        r = r + fold * s["pleat_depth"] * ((0.12 if drawn is None else 0.04) + 0.88 * smooth(0.02, 0.75, t))
        aa = a + np.array([0, 0.0, -0.35, -0.15])[phase] * (2 * np.pi / n) * smooth(0, 0.5, t)
        rings.append(np.stack([c[0] + np.sin(aa) * r, np.full(n, y) + 0.006 * fold * t, c[1] + np.cos(aa) * r], -1))
        uv.append(np.stack([np.arange(n) / 4.0, np.full(n, t)], -1))
    # One extra column so the texture closes.
    rings = [np.r_[r, r[:1]] for r in rings]
    uv = [np.r_[q, [[pl, q[0, 1]]]] for q in uv]
    v, tri = ring_mesh(rings, closed=False)
    out = v - [0, 0, c[1]]
    out[:, 1] = 0
    nn = normals(v, tri)
    m = n + 1
    for i in range(rows):
        nn[i * m] = nn[i * m + n] = nn[i * m] + nn[i * m + n]
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    if np.einsum("ij,ij->i", nn, out).mean() < 0:
        tri, nn = tri[:, ::-1], -nn
    nn = nn / np.linalg.norm(nn, axis=1, keepdims=True) * 0.55 + out * 0.6
    p = part(v, tri, nn, np.concatenate(uv), None, "skirt")
    p["t"] = np.repeat(k, m)
    p["az"] = np.tile(np.r_[a, 2 * np.pi], rows)
    return p


def skirt_chains(spec):
    s, o = spec["skirt"], spec["outfit"]
    out = {}
    hs = np.linspace(0.10, 0.98, s["joints"] + 1)
    for i in range(s["chains"]):
        a = i / s["chains"] * 2 * np.pi
        y = o["waist"] + (s["hem"] - o["waist"]) * hs
        r = np.interp(y, [s["hem"], 0.84, o["waist"]], [s["flare"], 0.165, 0.12])
        if s.get("outline"):
            drawn = np.array(s["outline"]).T
            y = s["top"] + (s["hem"] - s["top"]) * hs
            half, ahead, behind = (np.interp(hs, drawn[0], q) for q in drawn[1:])
            r = 1 / np.hypot(np.sin(a) / half, np.cos(a) / np.where(np.cos(a) > 0, ahead, -behind))
        out[f"Skirt{i + 1}"] = dict(az=a, t=hs, points=np.stack([np.sin(a) * r, y, 0.015 + np.cos(a) * r], -1))
    return out


def skirt_texture(pal, rows=None, w=64, h=1024):
    x = (np.arange(w) + 0.5) / w
    t = (np.arange(h) + 0.5) / h
    T, X = np.meshgrid(t, x, indexing="ij")
    c = lambda n: np.array(rgb(pal[n]), float)
    if rows:  # each row's own colour, from the drawing
        row = np.array([rgb(r) for r in rows], float)
        img = np.stack([np.interp(t, np.linspace(0, 1, len(row)), row[:, i]) for i in range(3)], -1)[:, None] * np.ones((1, w, 1))
        fold = smooth(0.35, 0.55, X) * (1 - smooth(0.62, 0.85, X)) * (0.25 + 0.5 * smooth(0, 0.6, T)) + 0.35 * (1 - smooth(0.0, 0.22, T))
        img *= 1 + (np.minimum(c("skirt_shade") / np.maximum(c("skirt"), 1), 1) - 1) * np.minimum(fold, 1)[..., None]
        return Image.fromarray(img.clip(0, 255).astype(np.uint8))
    img = np.zeros((h, w, 3)) + c("skirt")
    img += (c("skirt_shade") - img) * (smooth(0.35, 0.55, X) * (1 - smooth(0.62, 0.85, X)) * (0.25 + 0.5 * smooth(0, 0.6, T)))[..., None]
    img += (c("skirt_shade") - img) * (0.35 * (1 - smooth(0.0, 0.22, T)))[..., None]
    for a, b in ((0.905, 0.925), (0.938, 0.944)):
        img[(T > a) & (T < b)] = c("trim")
    return Image.fromarray(img.clip(0, 255).astype(np.uint8))


def bands(body: Body, spec):
    """A belt over the waist seam and a collar standing round the neck."""
    o, out = spec["outfit"], {}
    n = 64
    a = np.arange(n) / n * 2 * np.pi
    r = outline_at(body, o["waist"], n) + BELT
    rings = [np.stack([np.sin(a) * (r + d), np.full(n, o["waist"] + y), 0.015 + np.cos(a) * (r + d)], -1)
             for y, d in ((0.022, -0.006), (0.021, 0.001), (-0.019, 0.004), (-0.020, -0.006))]
    v, tri = ring_mesh(rings[::-1])
    out["Belt"] = part(v, tri, np.stack([np.sin(a), 0 * a, np.cos(a)], -1)[np.tile(np.arange(n), 4)], np.tile([0.5, 0.5], (len(v), 1)), body.weigh(v, {"hips", "spine", "chest"}), "belt")
    z = 0.0
    cz = body.J["neck"][2] - 0.006
    rings = []
    for y, rx, rz, d in ((1.284, 0.092, 0.074, 0), (1.306, 0.064, 0.062, 0), (1.352, 0.053, 0.055, 0.006), (1.354, 0.049, 0.051, 0.006), (1.312, 0.050, 0.052, 0)):
        k = spec["body"]["neck_radius"] / 0.040
        k = k if y > 1.33 or rx < 0.055 else 0.6 + 0.4 * k
        rx, rz = rx * k, rz * k
        rings.append(np.stack([np.sin(a) * rx, y - 0.016 * np.maximum(np.cos(a), 0) ** 2 + 0.004 * (np.cos(a) < 0), cz + d + np.cos(a) * rz], -1))
    v, tri = ring_mesh(rings[::-1])
    nn = np.stack([np.sin(a), 0 * a + 0.1, np.cos(a)], -1)[np.tile(np.arange(n), 5)]
    mid = slice(3 * n, 4 * n)  # the collar's outer face
    if np.einsum("ij,ij->i", normals(v, tri)[mid], nn[mid]).mean() < 0:
        tri = tri[:, ::-1]
    out["Collar"] = part(v, tri, nn, np.tile([0.5, 0.5], (len(v), 1)), body.weigh(v, {"neck", "upperChest"}), "cloth")
    return out


def blob(path, widths, thick, facing, material, W, n=8):
    """A soft tube along a 3D path: the bow's loops, tails and knot."""
    p = np.array(path, float)
    k = np.linspace(0, 1, len(p))
    m = np.linspace(0, 1, 9)
    q = PchipInterpolator(k, p)(m)
    w = PchipInterpolator(k, np.array(widths, float))(m)
    tan = np.gradient(q, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    f = np.array(facing, float)
    f = f - tan * (tan @ f)[:, None]
    f /= np.linalg.norm(f, axis=1, keepdims=True)
    s = np.cross(f, tan)
    a = np.arange(n) / n * 2 * np.pi
    rings = [q[i] + np.outer(np.cos(a), s[i]) * w[i] + np.outer(np.sin(a), f[i]) * thick for i in range(len(m))]
    v, tri = ring_mesh(rings)
    c = np.repeat(q, n, axis=0)
    nn = normals(v, tri)
    if np.einsum("ij,ij->i", nn, v - c).mean() < 0:
        tri, nn = tri[:, ::-1], -nn
    # Close the two ends.
    e0, e1 = [[0, i + 1, i] for i in range(1, n - 1)], [[(len(m) - 1) * n + j for j in (0, i, i + 1)] for i in range(1, n - 1)]
    return part(v, np.r_[tri, e0, e1], nn, np.tile([0.5, 0.5], (len(v), 1)), np.tile(W, (len(v), 1)), material)


def bow(body: Body, spec, cloth):
    W = np.zeros(len(body.bones))
    W[body.bones.index("upperChest")] = 1
    near = cloth[(np.abs(cloth[:, 0]) < 0.035) & (cloth[:, 2] > 0) & (cloth[:, 1] > 1.10) & (cloth[:, 1] < 1.31)]
    line = np.polynomial.Polynomial.fit(near[:, 1], near[:, 2], 4)  # the chest's own line down the middle
    zf = lambda y: float(line(y))
    y = 1.292
    z = zf(y) + 0.010
    out = {}
    for name, s in (("Left", 1), ("Right", -1)):
        out["BowLoop" + name] = blob([(0, y, z), (s * 0.020, y + 0.010, z + 0.006), (s * 0.046, y + 0.013, z + 0.002), (s * 0.058, y + 0.006, z - 0.006)], [0.005, 0.013, 0.020, 0.014], 0.0065, (0, 0, 1), "ribbon", W)
        out["BowTail" + name] = blob([(s * 0.003, y, z), (s * 0.012, y - 0.035, zf(y - 0.035) + 0.007), (s * 0.018, y - 0.078, zf(y - 0.078) + 0.006), (s * 0.024, y - 0.108, zf(y - 0.108) + 0.006)], [0.005, 0.009, 0.012, 0.014], 0.0028, (0, 0, 1), "ribbon", W)
    out["BowKnot"] = blob([(0, y + 0.010, z + 0.005), (0, y + 0.004, z + 0.009), (0, y - 0.004, z + 0.009), (0, y - 0.010, z + 0.005)], [0.004, 0.009, 0.009, 0.004], 0.006, (0, 0, 1), "ribbon", W)
    return out


def skin_parts(body: Body, spec):
    v0, out = body.v, {}
    o = spec["outfit"]
    ax = np.abs(v0[:, 0])
    # The neck: a plain column from inside the collar up into the head.
    n = 24
    a = np.arange(n) / n * 2 * np.pi
    lo, hi = body.J["neck"], body.J["head"]
    rings = []
    ks = np.linspace(0, 1, 7)
    for k in ks:
        r = spec["body"]["neck_radius"] * (1 + 0.16 * (1 - k) ** 2 + 0.05 * k ** 2)
        rings.append(np.stack([np.sin(a) * r, np.full(n, lo[1] - 0.03 + (hi[1] - lo[1] + 0.03) * k), lo[2] - 0.004 + (hi[2] - lo[2] - 0.026) * k + np.cos(a) * r * 1.04], -1))
    v, tri = ring_mesh(rings)
    nn = normals(v, tri)
    if np.einsum("ij,ij->i", nn, np.tile(np.stack([np.sin(a), 0 * a, np.cos(a)], -1), (7, 1))).mean() < 0:
        tri, nn = tri[:, ::-1], -nn
    shade = smooth(0.40, 0.75, np.repeat(ks, n)) * smooth(-0.6, 0.3, np.tile(np.cos(a), 7))
    W = np.zeros((len(v), len(body.bones)))
    k = np.repeat(ks, n)
    W[:, body.bones.index("head")] = smooth(0.55, 1.0, k)
    W[:, body.bones.index("neck")] = 1 - smooth(0.55, 1.0, k)
    out["Neck"] = part(v, tri, nn, np.stack([np.full(len(v), 0.02), 0.05 + 0.9 * shade], -1), W, "skin")
    for side, s in (("Left", 1), ("Right", -1)):
        v, q = body.region((v0[:, 0] * s > o["cuff"] + 0.012))
        tri = triangles(q)
        v = relax(v, tri, 2, amount=0.4)
        v, tri = simplify(v, tri, o["hand_triangles"])
        out["Hand" + side] = part(v, tri, normals(v, tri), np.tile([0.02, 0.05], (len(v), 1)), body.weigh(v, k=4), "skin")
        v, q = body.region((v0[:, 0] * s > 0.0) & (v0[:, 1] < 0.62) & (v0[:, 1] > spec["outfit"].get("boot_top", 0.262) - 0.022))
        tri = triangles(q)
        v, tri = simplify(relax(v, tri, 4), tri, 700)
        out["Leg" + side] = part(v, tri, normals(v, tri), np.tile([0.5, 0.5], (len(v), 1)), body.weigh(v), "stocking")
        out["Boot" + side] = boot(body, s, spec)
    return out


SOLE, HEEL = 0.0135, 0.0105  # how thick a sole is, and how much more there is under the heel


def shoe(v, z0, z1, rim=0.0025):
    """Makes the foot of a leg a shoe's: a sole that stands out a little all round, a heel, and daylight under the arch.
    v: points in order of rings; heights up to SOLE are the sole's. Heights change, so its painted line goes along."""
    y, out = v[:, 1].copy(), v.copy()
    k = (v[:, 2] - z0) / (z1 - z0)  # 0 at the heel's back, 1 at the toe
    sole = y <= SOLE + 1e-6
    c = np.array([v[sole, 0].mean(), (z0 + z1) / 2])
    d = v[:, [0, 2]] - c
    out[:, [0, 2]] += (d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9)) * rim * (sole & (y > 1e-6))[:, None]
    heel = 1 - smooth(0.34, 0.52, k)
    under = HEEL * smooth(0.30, 0.36, k) * (1 - smooth(0.40, 0.66, k))
    out[:, 1] += np.where(sole, HEEL * heel * smooth(0, SOLE, y) + under * (1 - smooth(0, SOLE, y)) + under * smooth(0, SOLE, y) * 0.6, HEEL * heel * (1 - smooth(SOLE, 0.09, y)))
    return out


def drawn_legs(spec, J, names):
    """Legs and shoes with the drawings' own outline, front and side, up past the knee. Drawn space: fit() is not for them."""
    o, n = spec["outfit"], 24
    rows = np.array(o["legs"])
    top = 0.62
    sole = rows[3]  # a drawn sole is round below; a shoe that stands is nearly as wide on the ground
    for i, k in ((0, 0.90), (1, 0.95), (2, 0.985)):
        middle, long = (sole[3] + sole[4]) / 2, (sole[3] - sole[4]) / 2 * k
        rows[i, 1:] = sole[1], max(rows[i, 2], sole[2] * k), max(rows[i, 3], middle + long), min(rows[i, 4], middle - long)
    rows = np.r_[[[0.0, *rows[0, 1:]]], rows]
    at_ = lambda y: [y, *(np.interp(y, rows[:, 0], rows[:, i]) for i in range(1, 5))]
    rows = np.r_[[at_(0.0), at_(SOLE - 0.0008), at_(SOLE + 0.0008)], rows[rows[:, 0] > SOLE + 0.004]]
    last = rows[-1]
    for y in np.arange(last[0] + 0.04, top, 0.05):  # under the skirt: on up to the thigh
        k = (y - last[0]) / (top - last[0])
        rows = np.r_[rows, [[y, last[1] * (1 - k) + J["leftUpperLeg"][0] * k, last[2] * (1 + 0.15 * k), last[3] * (1 + 0.1 * k), last[4] * (1 + 0.1 * k)]]]
    a = np.arange(n) / n * 2 * np.pi
    split, out = min(o.get("boot_top", 0.262), top), {}
    for side, s in (("Left", 1), ("Right", -1)):
        rings = []
        for y, x, half, ahead, behind in rows:
            # Nearer the ground a slice is a shoe's: longer than it is wide, blunt at both ends, widest at the ball.
            foot = smooth(0.11, 0.04, y)
            power = 1 - 0.25 * foot
            sx, cz = np.sin(a), np.cos(a)
            u, w = np.sign(sx) * np.abs(sx) ** power, np.sign(cz) * np.abs(cz) ** power
            waisted = 1 - 0.14 * foot * np.exp(-((w + 0.15) / 0.35) ** 2) - 0.10 * foot * smooth(-0.3, -0.9, w)
            rings.append(np.stack([s * (x + u * half * waisted), np.full(n, y), (ahead + behind) / 2 + w * (ahead - behind) / 2], -1))
        rings = [np.tile(rings[0].mean(axis=0), (n, 1)), rings[0], *rings]  # a flat sole with its own edge
        flat, tri = ring_mesh(rings)
        v = shoe(flat, rows[0, 4], rows[0, 3])
        nn = normals(v, tri)
        if np.einsum("ij,ij->i", nn, v - np.repeat([r.mean(axis=0) for r in rings], n, axis=0)).mean() < 0:
            tri, nn = tri[:, ::-1], -nn
        nn[:n] = [0, -1, 0]
        W = np.zeros((len(v), len(names)))
        low, foot, toes = J["leftLowerLeg"], J["leftFoot"], J["leftToes"]
        knee, ankle = smooth(low[1] + 0.05, low[1] - 0.05, v[:, 1]), smooth(foot[1] + 0.05, foot[1] - 0.02, v[:, 1])
        toe = smooth(toes[2] - 0.02, toes[2] + 0.02, v[:, 2]) * ankle
        for b, k in (("UpperLeg", 1 - knee), ("LowerLeg", knee * (1 - ankle)), ("Foot", ankle * (1 - toe)), ("Toes", ankle * toe)):
            W[:, names.index(side.lower() + b)] = k
        uv = np.stack([np.tile(np.abs(np.where(a > np.pi, a - 2 * np.pi, a)) / np.pi, len(rings)), 1 - flat[:, 1] / top], -1)
        above = v[tri].mean(axis=1)[:, 1] > split
        for name, keep, material in (("Leg", above, "stocking"), ("Boot", ~above, "boot")):
            used, at = np.unique(tri[keep], return_inverse=True)
            if len(used):
                out[name + side] = part(v[used], at.reshape(-1, 3), nn[used], uv[used], W[used], material) | {"drawn": True}
            else:
                out[name + side] = None
    return out


def boot_texture(pal, shoe=None, top=0.62, w=128, h=1024):
    """Down the leg, front (left edge) to back: one colour, and the shoe's edge where the drawing has it."""
    im = Image.new("RGB", (w * 2, h * 2), rgb(pal["boot"]))
    if shoe:
        ink = max((pal.get("shoe_line", pal["boot_shade"]), pal["boot_shade"]), key=lambda c: sum(abs(a - b) for a, b in zip(rgb(c), rgb(pal["boot"]))))
        u = np.linspace(0, 1, 33)
        y = shoe[0] + (shoe[1] - shoe[0]) * np.cos(u * np.pi) ** 2  # lowest in the middle, front and back
        ImageDraw.Draw(im).line([(float(a) * w * 2, (1 - float(b) / top) * h * 2) for a, b in zip(u, y)], fill=rgb(ink), width=int(0.0045 / top * h * 2))
    # The sole: its own tone, and a line where the upper ends.
    d, at = ImageDraw.Draw(im), lambda y: (1 - y / top) * h * 2
    tone = pal.get("sole") or "#%02x%02x%02x" % tuple(int(a + (b - a) * 0.42) for a, b in zip(rgb(pal["boot"]), rgb("#b9a08c") if sum(rgb(pal["boot"])) < 300 else rgb(pal["boot_shade"])))
    d.rectangle([0, at(SOLE), w * 2, h * 2], fill=rgb(tone))
    d.rectangle([0, at(SOLE + 0.0022), w * 2, at(SOLE - 0.0010)], fill=rgb(pal["boot_shade"]))
    return im.resize((w, h), Image.LANCZOS)


def over(belt, top, skirt, room=0.005, centre=(0.0, 0.015)):
    """Lets nothing but the belt show where the skirt begins: the belt's face goes just outside the skirt at its own lower
    edge, in one smooth line all round, and what hangs down inside the skirt from the top goes inside it."""
    polar = lambda p: (np.arctan2(p[..., 0] - centre[0], p[..., 2] - centre[1]), np.hypot(p[..., 0] - centre[0], p[..., 2] - centre[1]))
    grid = np.arange(180) / 180 * 2 * np.pi - np.pi
    apart = np.abs((grid[:, None] - grid + np.pi) % (2 * np.pi) - np.pi)
    blur = np.exp(-(apart / 0.10) ** 2)
    round_ = lambda f, a: np.interp(a, np.r_[grid, np.pi], np.r_[f, f[0]])

    def wide(y, pick):
        """The skirt's radius all round at a height."""
        at = np.array([[np.interp(-y, -c[:, 1], c[:, k]) for k in (0, 2)] for c in skirt.transpose(1, 0, 2)])
        a, r = polar(np.insert(at, 1, y, axis=1))
        near = np.abs((grid[:, None] - a + np.pi) % (2 * np.pi) - np.pi) < 0.16
        return pick(np.where(near, r, np.nan), axis=1)
    v = belt["verts"]
    a, r = polar(v)
    far = wide(v[:, 1].min(), np.nanmax)
    want = round_(blur @ far / blur.sum(axis=1), a) + room
    face = np.repeat([False, True, True, False], len(v) // 4)  # its inner edges stay a little inside
    v[:, [0, 2]] = centre + (v[:, [0, 2]] - centre) * np.maximum((want - np.where(face, 0, 0.010)) / r, 1)[:, None]
    if len(top):
        middle = belt["verts"][:, 1].mean()
        low = np.flatnonzero((top[:, 1] < middle) & (np.abs(top[:, 0]) < 0.3))
        for y in np.unique(np.round(top[low, 1], 3)):
            i = low[np.round(top[low, 1], 3) == y]
            a, r = polar(top[i])
            top[i[:, None], [0, 2]] = centre + (top[i][:, [0, 2]] - centre) * np.minimum((round_(wide(y, np.nanmin), a) - 0.012) / r, 1)[:, None]


def boot(body: Body, s, spec):
    """A lace-less ankle boot: the shin's own outline above, a smooth last with a low heel below."""
    n = 20
    a = np.arange(n) / n * 2 * np.pi
    J = body.J["leftFoot"]
    v = body.v[body.v[:, 0] * s > 0]
    rings = []
    top = spec["outfit"].get("boot_top", 0.262)
    for y in (top, top - 0.004, *np.arange(top - 0.06, 0.27, -0.06), 0.225, 0.18, 0.14, 0.11):
        p = v[np.abs(v[:, 1] - y) < 0.012][:, [0, 2]]
        c = (p.max(axis=0) + p.min(axis=0)) / 2
        r = (p.max(axis=0) - p.min(axis=0)) / 2 + (0.002 if y == top else 0.011 if top < 0.3 else 0.004)
        rings.append(np.stack([c[0] + np.sin(a) * r[0], np.full(n, y), c[1] + np.cos(a) * r[1]], -1))
    z0, z1 = v[v[:, 1] < 0.05][:, 2].min() - 0.008, v[v[:, 1] < 0.05][:, 2].max() + 0.012
    x0 = s * J[0] * 1.04
    def sole(y, w, lo, hi, rise, arch=0.0):
        z = (lo + hi) / 2 + np.cos(a) * (hi - lo) / 2
        k = (z - lo) / (hi - lo)
        ww = w * np.interp(k, [0, 0.25, 0.45, 0.72, 0.92, 1], [0.86, 0.84, 0.80, 1.05, 0.90, 0.8])
        x = x0 + np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.8 * ww + s * 0.006 * k
        return np.stack([x, y + rise * (1 - smooth(0.25, 0.7, k)) + arch * np.exp(-((k - 0.40) / 0.13) ** 2), z], -1)
    keys = np.array(rings[2:] + [sole(0.060, 0.029, z0 + 0.006, z1 - 0.075, 0.040), sole(0.043, 0.034, z0, z1 - 0.026, 0.034), sole(0.026, 0.037, z0, z1 - 0.004, 0.024)])
    # Straight from the ankle to the shoe leaves a corner: one curve runs through them all.
    k = np.r_[0, np.cumsum(np.linalg.norm(np.diff(keys, axis=0), axis=2).mean(axis=1))]
    rings = rings[:2] + list(PchipInterpolator(k, keys)(np.linspace(0, k[-1], 2 * len(keys))))
    rings += [sole(0.0145, 0.037, z0, z1, 0.018), sole(0.0120, 0.0395, z0 - 0.002, z1 + 0.003, 0.018), sole(0.0, 0.037, z0 + 0.003, z1 + 0.001, 0.0, 0.020), sole(0.0, 0.004, -0.002 + (z0 + z1) / 2, (z0 + z1) / 2, 0.0)]
    v, tri = ring_mesh(rings[::-1])
    nn = normals(v, tri)
    side = np.concatenate([r - r.mean(axis=0) for r in rings[::-1]])
    if np.einsum("ij,ij->i", nn, side).mean() < 0:
        tri, nn = tri[:, ::-1], -nn
    names = {"leftLowerLeg", "leftFoot", "leftToes"} if s > 0 else {"rightLowerLeg", "rightFoot", "rightToes"}
    flat = np.repeat([0.0, 0.0, 0.0120, 0.0145, *[0.05] * (len(rings) - 4)], n)  # which height of the texture: its sole, or the boot
    return part(v, tri, nn, np.stack([np.full(len(v), 0.5), 1 - flat / 0.62], -1), body.weigh(v, names), "boot")
