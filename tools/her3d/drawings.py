"""Reads a front, a side and a back drawing and turns them into the design make.py builds.

A person marks some pixels and names some colours in settings.json (GUIDE.md says how). The rest is measured here: scale,
silhouette, the face's profile, the skirt's shape and bands, the hair's length and volume, the sleeves, the top's picture.
What the drawings do not say comes from the grown-up anime figure in standin/design.json.
"""
from __future__ import annotations

import copy
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import outfit
from face import Head, smooth
import hair as hair_maker
from hair import at

HERE = Path(__file__).resolve().parent
NEEDED = {"front": ["chin", "eye_inner", "eye_outer", "eye_upper", "eye_lower", "iris", "brow", "mouth_corner", "mouth_middle", "jaw", "parting", "bangs", "neck", "shoulder", "wrist", "waist", "hem"]}
COLOURS = ["skin", "hair", "iris", "top", "skirt", "boot"]


def lab(rgb):
    """sRGB 0..255 to CIE Lab."""
    c = np.asarray(rgb, float) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1.0, 1.089]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def tohex(c):
    return "#%02x%02x%02x" % tuple(int(round(float(np.clip(x, 0, 255)))) for x in c)


def values(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def blend(a, b, k):
    return tohex(values(a) * (1 - k) + values(b) * k)


def darker(h, k, warm=0.0):
    c = values(h) * k
    return tohex(c * [1 + warm, 1, 1 - warm])


class Drawing:
    """One view: its pixels, which of them she covers, and which colour family each belongs to."""

    def __init__(self, path: Path, view: str, chin_y=None):
        im = Image.open(path)
        if im.mode in ("RGBA", "LA", "P"):
            im = im.convert("RGBA")
            page = Image.new("RGBA", im.size, "#ffffff")
            page.alpha_composite(im)
            im = page
        self.rgb = np.asarray(im.convert("RGB"), float)
        self.view, (self.h, self.w) = view, self.rgb.shape[:2]
        self.lab = lab(self.rgb)
        edge = np.concatenate([self.lab[0], self.lab[-1], self.lab[:, 0], self.lab[:, -1]])
        paper = np.linalg.norm(self.lab - np.median(edge, axis=0), axis=-1)
        marks, n = ndimage.label(paper < 6)
        outside = np.unique(np.r_[marks[0], marks[-1], marks[:, 0], marks[:, -1]])
        size = ndimage.sum_labels(paper < 1.5, marks, np.arange(n + 1))
        low = ndimage.maximum(np.arange(self.h)[:, None] * np.ones((1, self.w)), marks, np.arange(n + 1))
        gap = (size > 400) & (np.asarray(low) > (chin_y or self.h * 0.25))  # paper seen between an arm and the body
        gap[outside] = True
        gap[0] = False
        body = ~gap[marks]
        big, n = ndimage.label(body)
        self.body = big == 1 + int(np.argmax(ndimage.sum_labels(body, big, np.arange(1, n + 1))))  # specks and notes beside her go
        rows = np.flatnonzero(self.body.any(axis=1))
        self.top, self.ground = int(rows[0]), int(rows[-1]) + 1

    def classify(self, families: dict[str, list[str]]):
        self.names = list(families)
        rows = [(i, c) for i, f in enumerate(families.values()) for c in f]
        want = lab(np.array([values(c) for _, c in rows]))
        near = np.zeros((self.h, self.w), int)
        best = np.full((self.h, self.w), np.inf)
        for (i, _), c in zip(rows, want):
            d = np.linalg.norm(self.lab - c, axis=-1)
            near[d < best] = i
            best = np.minimum(best, d)
        near[~self.body] = -1
        self.family = near

    def of(self, *names):
        return np.isin(self.family, [self.names.index(n) for n in names if n in self.names])


def runs(row):
    """The [start, end) stretches of True in a row."""
    d = np.diff(np.r_[0, row.astype(int), 0])
    return np.stack([np.flatnonzero(d == 1), np.flatnonzero(d == -1)], -1)


class Reader:
    def __init__(self, folder: Path):
        self.folder, self.s = folder, json.loads((folder / "settings.json").read_text())
        s = self.s
        missing = [f"front.{k}" for k in NEEDED["front"] if k not in s.get("front", {})] + [f"colours.{k}" for k in COLOURS if k not in s.get("colours", {})]
        missing += [k for k in ("name", "height", "authors") if k not in s]
        if missing:
            raise SystemExit("settings.json lacks: " + ", ".join(missing) + ". GUIDE.md says how to measure each.")
        files = s.get("files", {})
        chin = s["front"]["chin"]
        self.front = Drawing(folder / files.get("front", "front.png"), "front", chin[1])
        self.side = Drawing(folder / files.get("side", "side.png"), "side")
        self.back = Drawing(folder / files.get("back", "back.png"), "back")
        if s.get("side", {}).get("facing", "right") == "left":
            for name in ("rgb", "lab", "body"):
                setattr(self.side, name, getattr(self.side, name)[:, ::-1])
        self.colours = {k: [self.colour(c) for c in (v if isinstance(v, list) and not self.point(v) else [v])] for k, v in s["colours"].items()}
        self.fill_colours()
        c = self.colours
        families = {"line": c["line"], "skin": c["skin"], "hair": c["hair"], "top": c["top"], "skirt": c["skirt"], "boot": c["boot"], "belt": c["belt"]}
        for d in (self.front, self.side, self.back):
            d.classify(families)
            d.px = (d.ground - d.top) / s["height"]  # pixels a metre
        f = self.front
        self.cx = float(chin[0])
        self.crown, self.full, self.deep, self.lift = 1.06, 0.0, 1.0, 0.062  # the hair's top in head heights, its extra width, the skull's depth, the fringe's lift: see design()
        rows = np.flatnonzero(self.back.body.any(axis=1))
        mid = [np.flatnonzero(self.back.body[y])[[0, -1]].mean() for y in rows[:: max(len(rows) // 60, 1)]]
        self.back.cx = float(np.median(mid))

    @staticmethod
    def point(v):
        return len(v) == 3 and v[0] in ("front", "side", "back")

    def colour(self, c):
        """A hex colour, or [view, x, y]: the median of the 5 x 5 pixels there."""
        if isinstance(c, str):
            return c.lower()
        view, x, y = c
        im = getattr(self, view).rgb
        if view == "side" and self.s.get("side", {}).get("facing", "right") == "left":
            x = im.shape[1] - 1 - x
        return tohex(np.median(im[y - 2:y + 3, x - 2:x + 3].reshape(-1, 3), axis=0))

    def fill_colours(self):
        """A family with one colour gets its shade: darker, and a little warmer for skin."""
        c = self.colours
        c.setdefault("line", [darker(c["hair"][0], 0.35)])
        c.setdefault("belt", [c["boot"][0]])
        for k in ("hair", "top", "skirt", "boot", "belt", "skin"):
            if len(c[k]) == 1:
                c[k] = c[k] + [darker(c[k][0], 0.90 if k == "skin" else 0.76, 0.06 if k == "skin" else -0.03)]

    @property
    def head(self):
        return (self.s["front"]["chin"][1] - self.front.top) / self.front.px / self.crown

    # --- places ------------------------------------------------------------------------------------------------
    def face_xy(self, p):
        """A front pixel in head units, on her left side."""
        return np.array([abs(p[0] - self.cx), self.s["front"]["chin"][1] - p[1]]) / self.front.px / self.head

    def body_xy(self, p):
        return np.array([abs(p[0] - self.cx), self.front.ground - p[1]]) / self.front.px

    # --- the design --------------------------------------------------------------------------------------------
    def design(self) -> dict:
        # The hair is built, measured against the drawings and built again, until its top, width and depth agree.
        back, side = self.back, self.side
        for _ in range(5):
            d = self.face_and_hair()
            v = np.concatenate([p["verts"] for p in hair_maker.build(Head(d))])
            unit, su = back.px * self.head, side.px * self.head
            y = int(back.top + (self.crown - 0.55) * unit)
            want_x = np.ptp(np.flatnonzero(back.body[y])) / 2 / unit
            want_z = (np.flatnonzero(side.body[int(side.top + (self.crown - 0.55) * su)])[0] - self.bridge) / su + 0.372
            near = np.abs(v[:, 1] - 0.55) < 0.07
            self.full += float(np.clip(want_x - np.abs(v[near, 0]).max(), -0.05, 0.05))
            self.deep *= float(np.clip((want_z + 0.06) / (v[near, 2].min() + 0.06), 0.85, 1.15))
            row = np.flatnonzero(side.body[int(side.top + (self.crown - 0.80) * su)])
            near = np.abs(v[:, 1] - 0.80) < 0.05
            self.lift = float(np.clip(self.lift + ((row[-1] - self.bridge) / su + 0.372 - v[near, 2].max()) * 0.8, 0.045, 0.13))
            self.crown = float(v[:, 1].max())
        s, f = self.s, self.s["front"]
        self.body(d, f)
        d["parts"] = {"belt": True, "bow": False, "clip": False, "collar": True} | s.get("parts", {})
        merge(d, s.get("set", {}))
        d["images"] = {"top": self.top_picture(d)}
        return d

    def face_and_hair(self) -> dict:
        d = copy.deepcopy(json.loads((HERE / "standin/design.json").read_text()))
        s, f = self.s, self.s["front"]
        d |= {"name": s["name"], "authors": s["authors"], "height": s["height"], "head_height": round(self.head, 4), "about": "Read from drawings."}
        d["palette"] |= self.palette()
        self.face(d, f)
        d["head"]["back"] = [[t, z * self.deep] for t, z in d["head"]["back"]]
        self.hair(d, f)
        return d

    def palette(self):
        c, o = self.colours, {}
        skin, shade = c["skin"][:2]
        hair, dark = c["hair"][:2]
        line = c["line"][0]
        o |= {"skin": skin, "skin_shade": blend(shade, skin, 0.35), "blush": blend(skin, "#f0604f", 0.38), "eyeshadow": blend(shade, "#c06a50", 0.35), "lip": blend(shade, "#d9505a", 0.45), "nose_line": darker(shade, 0.80),
              "lash": line, "lash_soft": blend(line, shade, 0.4), "brow": blend(dark, line, 0.3), "crease": blend(shade, line, 0.3), "mouth_line": blend(line, "#a03c3c", 0.6), "lid": blend(shade, "#c07a64", 0.4)}
        iris = c["iris"] + [blend(c["iris"][0], "#ffffff", 0.4)] * (len(c["iris"]) < 2)
        o |= {"iris_top": iris[0], "iris_bottom": iris[1], "iris_glow": blend(iris[1], "#ffffff", 0.45), "iris_rim": darker(iris[0], 0.45), "pupil": darker(iris[0], 0.28)}
        tint = lambda a, b: tohex(255 * (1 - 0.8 * (1 - np.clip(values(b) / np.maximum(values(a), 1), 0.45, 1))))
        o |= {"hair": hair, "hair_shade": dark, "hair_dark": blend(hair, dark, 0.7), "hair_light": c["hair"][2] if len(c["hair"]) > 2 else blend(hair, "#ffffff", 0.35), "hair_tint": tint(hair, dark), "hair_line": blend(line, dark, 0.3)}
        o |= {"blouse": c["top"][0], "blouse_shade": c["top"][1], "vest": c["top"][0], "vest_shade": c["top"][1], "cloth_tint": tint(*c["top"][:2]), "cloth_line": blend(line, c["top"][1], 0.35),
              "skirt": c["skirt"][0], "skirt_shade": c["skirt"][1], "belt": c["belt"][0], "belt_shade": c["belt"][1], "boot": c["boot"][0], "boot_shade": c["boot"][1], "shoe_line": line}
        if "trim" in c:
            o["trim"] = c["trim"][0]
        if "ribbon" in c:
            o |= {"ribbon": c["ribbon"][0], "ribbon_shade": darker(c["ribbon"][0], 0.7)}
        return o | {k: c[k][0] for k in ("brow", "lash", "lip", "blush", "stocking", "mouth_line") if k in c}

    def face(self, d, f):
        n = self.face_xy
        centre, right, low = (n(p) for p in f["iris"])
        jaw = sorted((n(p) for p in f["jaw"]), key=lambda p: p[0])
        side = 0.76 * jaw[-1][0]  # past here the face turns away: a corner drawn further out would stretch

        def n(p, plain=n):
            q = plain(p)
            return np.array([min(q[0], side) + max(q[0] - side, 0) * 0.4, q[1]])
        ends = [n(f["eye_inner"]), n(f["eye_outer"])]
        trace = lambda ps: [[round(float(x), 4) for x in p - centre] for p in [ends[0], *sorted((n(p) for p in ps), key=lambda p: p[0]), ends[1]]]
        wide = (ends[1][0] - ends[0][0]) / 0.186
        e = d["eye"]
        e |= {"x": float(centre[0]), "y": float(centre[1]), "scale": 1.0, "upper": trace(f["eye_upper"]), "lower": trace(f["eye_lower"]), "iris": [float(abs(right[0] - centre[0])), float(abs(centre[1] - low[1]))],
              "iris_in": 0.0, "iris_up": 0.0, "crease": e["crease"] * wide}
        lash = e["lash"]
        lash |= {"thick": f["lash"] / self.front.px / self.head if "lash" in f else lash["thick"] * wide, "wing": [x * wide for x in lash["wing"]], "points": [[a, l * wide, r] for a, l, r in lash["points"]]}
        inner, peak, outer = (n(p) for p in f["brow"])
        k = np.clip((peak[0] - inner[0]) / (outer[0] - inner[0]), 0.1, 0.9)
        drop = inner[1] - outer[1]
        d["brow"] |= {"y": float(inner[1]), "inner": float(inner[0]), "outer": float(outer[0]), "drop": float(drop), "arch": float((peak[1] - inner[1] + drop * k * k) / np.sin(np.pi * k ** 0.8))}
        if "brow_thick" in f:
            d["brow"]["thick"] = f["brow_thick"] / self.front.px / self.head
        corner, middle = n(f["mouth_corner"]), n(f["mouth_middle"])
        d["mouth"] = {"y": float(middle[1]), "half": float(corner[0]), "curve": float((corner[1] - middle[1]) / corner[0])}
        wide = jaw[-1][0]
        h = d["head"]
        # Below the ear the outline is the jaw's lower edge; above, the head's width at that height.
        line = np.array([[0, 0], *jaw])
        edge = 0.33
        x_at = lambda y: float(np.interp(y, line[:, 1], line[:, 0]))
        first = x_at(edge * 0.94)
        h["jaw"] = [[float(x), float(y)] for x, y in line if y < edge * 0.9] + [[first, edge * 0.94], [wide * 1.09, edge]]
        h["width"] = [[t, w * wide / 0.368 if t > 0.45 else min(x_at(edge + (0.5 - edge) * t / 0.5), w * wide / 0.368)] for t, w in h["width"]]
        h["squareness"] = [[0, 1.6], [0.2, 2.2], [0.45, 2.5], [0.7, 2.4], [1, 2.0]]  # flatter in front, so an eye drawn wide does not wrap round the side
        h["profile"], h["nose"]["y"] = self.profile(d)
        d["ear"]["y"] = float(centre[1]) - 0.045
        d["body"]["neck_radius"] = float(abs(f["neck"][0] - self.cx) / self.front.px)

    def profile(self, d):
        """The face's midline from the side drawing: its front-most skin, row by row from the brow to the chin."""
        s, base = self.side, np.array(sorted(d["head"]["profile"]))
        unit = s.px * self.head
        chin = s.top + (self.s["front"]["chin"][1] - self.front.top) * s.px / self.front.px
        chin = self.s.get("side", {}).get("chin", [0, chin])[1]
        skin, ys, xs = s.of("skin"), [], []
        for t in np.arange(0.02, 0.62, 0.008):
            y = int(round(chin - t * unit))
            row = np.flatnonzero(skin[y])
            if len(row) and not s.of("hair")[y, row[-1]:].any():  # nothing hangs before the face here
                last = np.flatnonzero(s.body[y])[-1]
                if last - row[-1] < 0.05 * unit:
                    ys.append(t), xs.append(last)
        if len(ys) < 15:
            raise SystemExit("The side drawing shows too little of the face's outline: check colours.skin and side.chin.")
        ys, xs = np.array(ys), ndimage.gaussian_filter1d(np.array(xs, float), 0.7)
        default = lambda t: np.interp(t, base[:, 0], base[:, 1])
        bridge = d["eye"]["y"]
        self.bridge = float(np.interp(bridge, ys, xs))  # where the drawing's x meets the head's own z
        z = (xs - self.bridge) / unit + default(0.43)
        rows = [[float(t), float(q)] for t, q in zip(ys[::2], z[::2])]
        top = rows[-1]
        rows += [[t, float(q + (top[1] - default(top[0])) * (1 - (t - top[0]) / (1 - top[0])))] for t, q in base if t > top[0] + 0.03]
        rows = [[0.0, rows[0][1] - 0.034]] + rows
        nose = (ys > d["mouth"]["y"] + 0.05) & (ys < bridge - 0.03)
        return rows, float(ys[nose][np.argmax(z[nose])]) - 0.006

    def hair(self, d, f):
        head, h, n = Head(d), d["hair"], self.face_xy
        side_of = lambda p: 1 if p[0] >= self.cx else -1
        flat = lambda p: n(p) * [side_of(p), 1]

        def azimuth(x, t, off):
            """The angle at which a lock at this height shows at x."""
            a = np.linspace(-1.5, 1.5, 601)
            return float(a[np.argmin(np.abs(at(head, a, np.full(601, t), np.full(601, off))[:, 0] - x))])
        h["bang_lift"] = self.lift
        h["parting"] = azimuth(flat(f["parting"])[0], 0.80, 0.03)
        tips = sorted((flat(p) for p in f["bangs"]), key=lambda p: p[0])
        az = np.array([azimuth(x, y, h["bang_lift"] - 0.03) for x, y in tips])
        gap = np.gradient(az) if len(az) > 1 else np.array([0.4])
        lean = [0.08 * np.sign(a - h["parting"]) for a in az]
        h["bangs"] = [[a - b * 0.9, float(y), float(np.clip(g * 0.34, 0.045, 0.115)), b] for a, (x, y), g, b in zip(az, tips, gap, lean)]
        # Two tips far apart round the head look close from the front; from the side bare temple would show between them.
        for (a, t, *_), (b, u, *_) in list(zip(h["bangs"], h["bangs"][1:])):
            if b - a > 0.6 and max(abs(a), abs(b)) > 0.85:
                h["bangs"].append([float((a + b) / 2), max(t, u) + 0.06, 0.115, 0.0])
        half = lambda im, y, cx: (lambda r: (r[-1] - r[0]) / 2 if len(r) else 0)(np.flatnonzero(im.of("hair")[y]))
        back, unit = self.back, self.back.px * self.head
        chin = back.top + (self.s["front"]["chin"][1] - self.front.top) * back.px / self.front.px
        row = lambda t: int(np.clip(round(chin - t * unit), 0, back.h - 1))
        full = self.full
        h["dome"] = max(full, 0.0) * 0.75
        locks = f.get("side_locks")
        if locks is not None:
            h["locks"] = []
            for a, b, tip in ((flat(a), flat(b), flat(t)) for a, b, t in locks):
                off = 0.055 + full * 0.5
                x = (abs(a[0]) + abs(b[0])) / 2
                h["locks"].append([azimuth(x, 0.4, off), float(tip[1]), float(np.clip(abs(a[0] - b[0]) * 0.62, 0.03, 0.15)), off, azimuth(abs(tip[0]), 0.4, off), x, float(abs(tip[0]))])
            h["locks"].append([1.08, 0.22, 0.085, 0.045 + full * 0.4, 0.96])  # fills the temple behind them
        hair = back.of("hair")
        ys = np.flatnonzero(hair.sum(axis=1) > 3)
        tip = (chin - ys[-1]) / unit
        b = h["back"]
        longest = min(l["length"] - l["ragged"] / 2 for l in b["layers"])
        for l in b["layers"]:
            l["length"], l["offset"] = l["length"] * tip / longest, l["offset"] + full
            l["ragged"], l["round"] = l["ragged"] * tip / longest, l["round"] * tip / longest
        # How far the hanging hair reaches sideways, forward and back, by height.
        side, su = self.side, self.side.px * self.head
        chin2 = side.top + (chin - back.top) * side.px / back.px
        shape = []
        for t in np.linspace(0.30, tip * 0.80, 9):
            y = row(t)
            z = runs(ndimage.binary_closing(side.of("hair")[int(round(chin2 - t * su))], iterations=3))
            if not len(z):
                continue
            z0 = (z[0][0] - self.bridge) / su + 0.372
            z1 = (z[0][1] - self.bridge) / su + 0.372
            shape.append([round(float(t), 3), round(half(back, y, back.cx) / unit, 4), round(float(min(z1, 0.02) if t < 0 else 0.0), 4), round(float(z0), 4)])
        b["shape"] = shape
        # Where the strand before the ear hangs, seen from the side: the middle of the front-most hair, from the eye down.
        ends, low = [], min((l[1] for l in h["locks"]), default=0.2)
        for t in np.linspace(d["eye"]["y"] - 0.06, max(low, tip) + 0.06, 24):
            z = runs(ndimage.binary_closing(side.of("hair")[int(round(chin2 - t * su))], iterations=2))
            if len(z):
                ends.append([float(t), *((np.array(z[-1]) - self.bridge) / su + 0.372)])
        alone = [q for q in ends if q[2] - q[1] < 0.25]  # higher up it runs into the hair behind it
        if len(alone) > 5:
            half_ = np.median([q[2] - q[1] for q in alone[:6]]) / 2
            alone = [[t, max((z0 + z1) / 2, z1 - half_)] for t, z0, z1 in ends if ends.index([t, z0, z1]) <= ends.index(alone[-1])]
            h["beside"] = [[round(float(t), 3), round(float(z), 4)] for t, z in alone]
        b["strays"] = 7
        # No lock reaches the full length it is given (each is shortened by chance and by its place): measured, then made up.
        for _ in range(3):
            more = tip * 1.02 / hair_maker.build(Head(d))[1]["t"].min()
            for l in b["layers"]:
                l["length"], l["ragged"], l["round"] = l["length"] * more, l["ragged"] * more, l["round"] * more

    def body(self, d, f):
        """The figure's knots: which height of the base body goes to which height of the drawing."""
        base = outfit.Body(d).J
        P, m = self.front.px, self.body_xy
        chin, shoulder, wrist, waist, hem = (m(f[k]) for k in ("chin", "shoulder", "wrist", "waist", "hem"))
        sh = base["leftUpperArm"]
        belt = float(outfit.outline_at(outfit.Body(d), d["outfit"]["waist"], 64)[16]) + outfit.BELT
        reach = wrist - shoulder
        d["fit"] = {"y": [[0, 0], [d["outfit"]["waist"], float(waist[1])], [float(sh[1]), float(shoulder[1])], [float(base["head"][1] + d["body"]["chin"]), float(chin[1])]],
                    "waist": float(waist[0]) / belt, "shoulder": float(shoulder[0] / sh[0]), "arm": float(np.hypot(*reach)) / (d["outfit"]["cuff"] + 0.046 - float(sh[0])), "chin": float(chin[1])}
        d["pose"] = {"arm": float(np.arctan2(-reach[1], reach[0]))}
        # The face's place over the body, from the side: the middle of her waist is the skirt's own middle.
        side = self.side
        r = np.flatnonzero(side.of("belt", "skirt", "top")[side.ground - int(waist[1] * side.px)])
        z = float(Head(d).front(np.array([0.0]), np.array([d["eye"]["y"]]))[0, 2]) * self.head
        if len(r):
            ahead = (self.bridge - (r[0] + r[-1]) / 2) / side.px + 0.015
            d["body"]["face_forward"] = float(np.clip(ahead - z - base["head"][2], -0.07, 0.04))
        self.z = lambda px: (px - self.bridge) / side.px + z + base["head"][2] + d["body"]["face_forward"]
        # How far forward the chest reaches, by height.
        chest = []
        body = outfit.Body(d)
        ys = np.array([k[0] for k in d["fit"]["y"]])
        for y in (0.965, 1.03, 1.10, 1.17, 1.22):
            row = side.ground - int(np.interp(y, ys, [k[1] for k in d["fit"]["y"]]) * side.px)
            cloth = np.flatnonzero(side.of("top", "belt")[row])
            if len(cloth) and not side.body[row, cloth[-1] + 6]:
                chest.append([y, float(np.clip((self.z(cloth[-1]) - 0.008) / (outfit.outline_at(body, y, 8)[0] + 0.015), 0.55, 1.35))])
        d["fit"]["front"] = chest or [[1.0, 1.0]]
        # The boots: how far apart, how wide, how long.
        boots, low = self.front.of("boot", "line"), self.front.ground - int(0.10 * self.front.px)
        r = np.flatnonzero(boots[low, int(self.cx):])
        toe = np.flatnonzero(side.body[side.ground - int(0.03 * side.px)])
        if len(r) and len(toe):
            d["fit"]["feet"] = [float(r[0] + r[-1]) / 2 / self.front.px, float(np.clip((r[-1] - r[0]) / 2 / self.front.px / 0.040, 0.6, 1.4)), float(np.clip(np.ptp(toe) / side.px / 0.235, 0.6, 1.3))]
        under = self.front.family[self.front.ground - int((hem[1] - 0.025) * self.front.px), int(self.cx):]
        if (under == self.front.names.index("boot")).sum() > 5:  # boots up to the skirt
            d["palette"]["stocking"], d["outfit"]["boot_top"] = d["palette"]["boot"], 0.52
        elif "stocking" not in self.colours:
            d["palette"]["stocking"] = d["palette"]["skin"]
        im = self.front
        hand = np.argwhere(im.of("skin") & (np.arange(im.h)[:, None] > f["wrist"][1]) & (np.abs(np.abs(np.arange(im.w) - self.cx) / P - wrist[0]) < 0.08))
        if len(hand) > 200:
            d["fit"]["hand"] = float(np.clip((np.percentile(hand[:, 0], 99.5) - f["wrist"][1]) / P / np.sin(d["pose"]["arm"]) / (0.152 * d["fit"]["arm"]), 0.8, 1.35))
        self.sleeves(d, shoulder, wrist)
        self.skirt(d, waist, hem)
        self.legs(d, float(hem[1]))

    def legs(self, d, hem):
        """Legs and shoes from the ground to the hem: (height, middle, half width, front, back) as drawn, and the line where
        the shoe ends, if there is one."""
        front, side, rows = self.front, self.side, []
        for y in np.r_[0.004, 0.010, 0.018, 0.028, np.arange(0.040, 0.13, 0.015), np.arange(0.145, hem - 0.03, 0.03)]:
            row, here = front.ground - int(round(y * front.px)), []
            for s in (1, -1):
                r = np.flatnonzero(front.body[row][int(self.cx):] if s > 0 else front.body[row][: int(self.cx) + 1][::-1])
                if len(r) > 3:
                    here.append((r[0] / front.px, r[-1] / front.px))
            r = np.flatnonzero(side.body[side.ground - int(round(y * side.px))])
            if here and len(r) > 3 and min(a for a, _ in here) > 0.004:  # legs that touch have no inner edge to read
                a, b = np.mean(here, axis=0)
                rows.append([round(float(x), 4) for x in (y, (a + b) / 2, (b - a) / 2, self.z(r[-1]), self.z(r[0]))])
        if len(rows) < 8:
            return
        d["outfit"]["legs"] = rows
        # The shoe's edge is a thin line across the leg: in nearly every column, one row unlike those above and below it.
        x0, x1 = (self.cx + (rows[8][1] + k * rows[8][2]) * front.px for k in (-0.6, 0.6))
        top, low = (front.ground - int(y * front.px) for y in (0.30, 0.05))
        px, gap = front.lab[top:low, int(x0):int(x1)], max(int(0.004 * front.px), 3)
        odd = np.minimum(np.linalg.norm(px[gap:-gap] - px[2 * gap:], axis=-1), np.linalg.norm(px[gap:-gap] - px[:-2 * gap], axis=-1))
        at, much = odd.argmax(axis=0), odd.max(axis=0)
        near = (much > 4) & (np.abs(at - np.median(at[much > 4]) if (much > 4).any() else at) < 0.02 * front.px)
        if near.mean() > 0.7:
            up = (front.ground - top - gap - at) / front.px
            third = max(len(up) // 3, 1)
            sides = np.r_[up[:third][near[:third]], up[-third:][near[-third:]]]
            middle = up[third:-third][near[third:-third]]
            if len(sides) and len(middle):
                d["outfit"]["shoe"] = [round(float(np.median(sides)), 4), round(float(np.median(middle)), 4)]

    def sleeves(self, d, a, b):
        """How far the cloth reaches from the arm's middle line, along the arm."""
        im, P = self.front, self.front.px
        cloth = ndimage.binary_closing(im.of("top", "skin"), iterations=3) & im.body
        along = (b - a) / np.hypot(*(b - a))
        across = np.array([-along[1], along[0]])
        steps = np.arange(0, 0.11, 0.5 / P)
        rows = []
        for k in np.linspace(0.12, 0.97, 18):
            widths = []
            for side in (1, -1):
                ends = []
                for way in (1, -1):
                    q = a + (b - a) * k + np.outer(steps * way, across)
                    hit = cloth[np.clip(np.round(im.ground - q[:, 1] * P).astype(int), 0, im.h - 1), np.clip(np.round(self.cx + side * q[:, 0] * P).astype(int), 0, im.w - 1)]
                    ends.append(steps[np.argmin(hit)] if not hit.all() else np.nan)  # nan: it runs into the body
                widths.append(np.nanmin(ends) if np.isnan(ends).any() and not np.isnan(ends).all() else np.mean(ends))
            if np.isfinite(widths).any() and np.nanmin(widths) > 0.02:  # thinner: hair lies over the arm here
                rows.append([float(k), float(min(np.nanmax(widths), 0.10))])
        if not rows:
            return
        r = ndimage.median_filter(np.array(rows)[:, 1], 3)
        d["outfit"]["sleeve"] = [[k, round(float(x), 4)] for (k, _), x in zip(rows, r)]

    def skirt(self, d, waist, hem):
        s = d["skirt"]
        y0, y1 = float(waist[1]), float(hem[1])
        ts = np.linspace(0.04, 0.985, 32)

        def edges(im, inside):
            """The skirt's left and right end in each row, or nan where hair, a hand or an arm lies over the end."""
            cloth = ndimage.binary_closing(im.of("skirt", "top", "belt"), iterations=4) & im.body
            out = np.full((len(ts), 2), np.nan)
            for i, t in enumerate(ts):
                y = min(im.ground - 1, int(round(im.ground - (y0 + (y1 - y0) * t) * im.px)))
                mine = [q for q in runs(cloth[y]) if q[0] <= inside < q[1]]
                if mine:
                    a, b = mine[0]
                    paper = max(int(0.008 * im.px), 4)  # the outline's own width, then nothing
                    out[i] = a if not im.body[y, max(a - paper, 0)] else np.nan, b if not im.body[y, min(b + paper, im.w - 1)] else np.nan
            return out
        near = np.flatnonzero(self.side.of("belt", "skirt")[int(self.side.ground - y0 * self.side.px)])
        middle = (near[0] + near[-1]) / 2 if len(near) else self.bridge
        front, side = edges(self.front, self.cx), edges(self.side, middle)
        half = np.abs(front - self.cx) / self.front.px
        half = np.fmax(half[:, 0], half[:, 1])  # the end that shows; nan where neither does
        belt = float(waist[0]) - 0.017  # the skirt starts inside the belt

        def fill(v, start):
            ok = np.isfinite(v)
            if ok.sum() < 4:
                raise SystemExit("The skirt's outline can't be read: check colours.skirt, front.waist and front.hem.")
            v = np.interp(np.r_[0, ts], np.r_[0, ts[ok]], np.r_[start, v[ok]])
            # A drawn hem curves up at its ends, so the lowest rows are carried on from the ones above.
            k, m = np.r_[0, ts], (np.r_[0, ts] > 0.70) & (np.r_[0, ts] < 0.93)
            return np.where(k > 0.93, np.polyval(np.polyfit(k[m], v[m], 1), k), v)
        z = lambda v: self.z(v) - 0.015
        zb, zf = fill(z(side[:, 0]), -belt * 0.76), fill(z(side[:, 1]), belt * 0.76)
        h = fill(half, belt)
        s["outline"] = [[round(float(x), 4) for x in row] for row in zip(np.r_[0, ts], h, zf, zb)]
        s["top"], s["hem"] = y0, y1 + 0.004
        s["pleats"] = int(self.s.get("pleats", s["pleats"]))
        # The colour of each row, folds left out: bands and hems keep their place.
        shade = lab(values(self.colours["skirt"][1]))
        rows, last = [], self.colours["skirt"][0]
        im = self.front
        for t in np.linspace(0, 1, 160):
            y = int(round(im.ground - (y0 + (y1 - y0) * t) * im.px))
            w = float(np.interp(t, np.r_[0, ts], h)) * im.px * 0.4
            x = slice(int(self.cx - w), int(self.cx + w))
            px, ok = im.lab[y, x], im.of("skirt", "belt", "top")[y, x]
            ok = ok & (np.linalg.norm(px - shade, axis=-1) > 9)
            if ok.sum() > 0.2 * len(ok):
                last = tohex(np.median(im.rgb[y, x][ok], axis=0))
            rows.append(last)
        rows[:8] = [rows[8]] * 8
        s["rows_colour"] = rows

    def top_picture(self, d) -> Image.Image:
        """The top as it is drawn, front and back, laid out as outfit.py's texture wants it: arms straight out."""
        hx, lo, hi = outfit.PANEL
        w, h = 1024, int(1024 * (hi - lo) / (2 * hx))
        body = outfit.Body(d)
        fit = outfit.fit(d, body.J)
        gx, gy = np.meshgrid(np.linspace(-hx, hx, 151), np.linspace(hi, lo, 53))
        p = np.stack([gx.ravel(), gy.ravel(), np.full(gx.size, 0.03)], -1)
        W = body.weigh(p)
        J = fit(np.array([body.J["leftUpperArm"], body.J["rightUpperArm"]]))
        q = fit(p)
        out = q[:, :2].copy()
        for s, name, j in ((1, "left", J[0]), (-1, "right", J[1])):
            a = W[:, [i for i, b in enumerate(body.bones) if b.startswith(name) and not any(k in b for k in ("Leg", "Foot", "Toes", "Shoulder"))]].sum(axis=1)
            t = -s * d["pose"]["arm"]
            R = np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
            out += a[:, None] * ((q[:, :2] - j[:2]) @ R.T + j[:2] - q[:, :2])
        panels = []
        for im, cx, s in ((self.front, self.cx, 1), (self.back, self.back.cx, -1)):
            grow = lambda v: ndimage.zoom(v.reshape(gx.shape), (h / gx.shape[0], w / gx.shape[1]), order=1, grid_mode=False)
            x, y = grow(cx + s * out[:, 0] * im.px), grow(im.ground - out[:, 1] * im.px)
            cloth = ndimage.binary_opening(im.of("top", "skin", "belt"), iterations=2)  # the blur beside a pen line looks like cloth: it goes
            cloth = ndimage.binary_erosion(ndimage.binary_closing(cloth, iterations=5), iterations=3) & ndimage.binary_erosion(im.body, iterations=6)
            seen = ndimage.map_coordinates(cloth.astype(float), [y, x], order=1) > 0.95
            rgb = np.stack([ndimage.map_coordinates(im.rgb[..., i], [y, x], order=1) for i in range(3)], -1)
            # What hair or a hand covers: her other side, then the nearest cloth, then the plain colour.
            other = seen[:, ::-1] & ~seen
            rgb[other], seen = rgb[:, ::-1][other], seen | other
            far, near = ndimage.distance_transform_edt(~seen, return_indices=True)
            k = smooth(6, 40, far)[..., None]
            filled = rgb[near[0], near[1]] * (1 - k) + values(self.colours["top"][0]) * k
            soft = np.stack([ndimage.gaussian_filter(filled[..., i], 3) for i in range(3)], -1)
            panels.append(np.where(seen[..., None], rgb, soft))
        return Image.fromarray(np.concatenate(panels, axis=1).clip(0, 255).astype(np.uint8)).resize((2048, h), Image.LANCZOS)


def merge(a: dict, b: dict) -> None:
    for k, v in b.items():
        if isinstance(v, dict) and isinstance(a.get(k), dict):
            merge(a[k], v)
        else:
            a[k] = v


def read(folder: Path) -> tuple[dict, Reader]:
    r = Reader(folder)
    return r.design(), r
