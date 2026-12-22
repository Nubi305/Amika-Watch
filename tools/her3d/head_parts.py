"""The head's meshes and textures: skin, eyes, lashes, brows, mouth, ears."""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from face import Head, push, ribbon, skin_mesh, warp, smooth

SWATCHES = ["lash", "brow", "crease", "mouth_line", "cavity", "tongue", "teeth", "lid", "lash_soft"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def tint(a, b):
    """The colour that turns a into b when a texture of a is multiplied by it."""
    return "#%02x%02x%02x" % tuple(min(int(round(255 * y / max(x, 1))), 255) for x, y in zip(rgb(a), rgb(b)))


def mix(a, b, k):
    return tuple(int(round(x + (y - x) * k)) for x, y in zip(rgb(a) if isinstance(a, str) else a, rgb(b) if isinstance(b, str) else b))


def swatch_uv(name, n):
    i = SWATCHES.index(name)
    return np.tile([(i + 0.5) / len(SWATCHES), 0.5], (n, 1))


def paint_texture(pal) -> Image.Image:
    im = Image.new("RGB", (len(SWATCHES) * 16, 16))
    d = ImageDraw.Draw(im)
    for i, s in enumerate(SWATCHES):
        d.rectangle([i * 16, 0, i * 16 + 15, 15], fill=rgb(pal[s]))
    return im


def skin_texture(head: Head, pal, size=1024) -> Image.Image:
    ss = 2 * size
    im = Image.new("RGB", (ss, ss), rgb(pal["skin"]))
    px = lambda x, y: ((x + 0.5) * ss, (1 - y) * ss)

    def soft(shape, colour, blur, strength):
        m = Image.new("L", (ss, ss), 0)
        shape(ImageDraw.Draw(m))
        m = m.filter(ImageFilter.GaussianBlur(blur * ss)).point(lambda v: int(v * strength))
        im.paste(Image.new("RGB", (ss, ss), rgb(colour)), mask=m)

    def ell(d, x, y, rx, ry, fill=255):
        a, b = px(x - rx, y + ry), px(x + rx, y - ry)
        d.ellipse([*a, *b], fill=fill)

    e, m, n = head.spec["eye"], head.spec["mouth"], head.nose
    for s in (1, -1):
        soft(lambda d: ell(d, s * (e["x"] + 0.035), e["y"] - 0.125, 0.062, 0.026), pal["blush"], 0.020, 0.62)
        u, l = head.eye_lines(17)
        poly = lambda pts: [px(s * x, y) for x, y in pts]
        up = np.r_[u + [0, 0.026], u[::-1] - [0, 0.01]]
        soft(lambda d: d.polygon(poly(up), fill=255), pal["eyeshadow"], 0.009, 0.55)
        soft(lambda d: d.line(poly(l[5:] - [0, 0.004]), fill=255, width=int(0.010 * ss)), pal["eyeshadow"], 0.006, 0.45)
    # A nose is one small shadow; the lower lip one soft tint and a highlight.
    soft(lambda d: d.polygon([px(0.006, n["y"] - 0.004), px(-0.011, n["y"] - 0.012), px(0.010, n["y"] - 0.016)], fill=255), pal["nose_line"], 0.0022, 0.85)
    soft(lambda d: ell(d, 0, n["y"] + 0.014, 0.006, 0.010), "#ffffff", 0.004, 0.55)
    ly = m["y"]
    soft(lambda d: ell(d, 0, ly - 0.013, m["half"] * 0.62, 0.012), pal["lip"], 0.006, 0.75)
    soft(lambda d: ell(d, 0, ly + 0.008, m["half"] * 0.62, 0.006), pal["lip"], 0.005, 0.5)
    soft(lambda d: ell(d, 0, ly - 0.034, m["half"] * 0.36, 0.004), pal["skin_shade"], 0.004, 0.7)
    # The margin holds the neck's colours: plain skin at the top, the chin's shadow at the bottom.
    m = Image.new("L", (1, ss))
    m.putdata([int(255 * 0.9 * smooth(0.25, 0.75, i / ss)) for i in range(ss)])
    im.paste(Image.composite(Image.new("RGB", (1, ss), rgb(pal["skin_shade"])), Image.new("RGB", (1, ss), rgb(pal["skin"])), m).resize((int(0.05 * ss), ss)), (0, 0))
    return im.resize((size, size), Image.LANCZOS)


def iris_texture(pal, size=512) -> Image.Image:
    ss = size * 2
    y, x = np.mgrid[0:ss, 0:ss]
    u, v = (x + 0.5) / ss * 2 - 1, (y + 0.5) / ss * 2 - 1  # v down
    r = np.hypot(u, v)
    c = lambda n: np.array(rgb(pal[n]), float)
    k = np.clip((v + 0.75) / 1.55, 0, 1)[..., None]
    k = k * k * (3 - 2 * k)
    col = c("iris_top") * (1 - k) + c("iris_bottom") * k
    ang = np.arctan2(v, u)
    ray = (0.5 + 0.5 * np.cos(ang * 26 + 2 * np.sin(ang * 7))) * smooth(0.34, 0.6, r) * (1 - smooth(0.78, 0.9, r))
    col = col + (c("iris_glow") - col) * (0.30 * ray * np.clip(v + 0.5, 0, 1))[..., None]
    glow = np.exp(-((u / 0.62) ** 2 + ((v - 0.52) / 0.30) ** 2) ** 1.3)[..., None]
    col = col + (c("iris_glow") - col) * 0.75 * glow
    pupil = 1 - smooth(0.27, 0.33, np.hypot(u, v * 0.86))[..., None]
    col = col + (c("pupil") - col) * pupil * 0.95
    rim = smooth(0.80, 0.90, r)[..., None]
    col = col + (c("iris_rim") - col) * rim
    shade = (1 - smooth(-0.62, -0.18, v + 0.10 * u * u))[..., None]
    col = col + (c("iris_rim") - col) * shade * 0.72
    im = Image.fromarray(col.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)

    def spot(cx, cy, rx, ry, fill=(255, 255, 255)):
        d.ellipse([(cx - rx + 1) / 2 * ss, (cy - ry + 1) / 2 * ss, (cx + rx + 1) / 2 * ss, (cy + ry + 1) / 2 * ss], fill=fill)
    spot(-0.10, 0.62, 0.05, 0.035, rgb(pal["iris_glow"]))
    return im.resize((size, size), Image.LANCZOS)


def white_texture(pal, size=128) -> Image.Image:
    v = np.linspace(0, 1, size)[:, None, None] * np.ones((1, size, 1))
    a, b = np.array(rgb(pal["eye_white_shade"]), float), np.array(rgb(pal["eye_white"]), float)
    k = smooth(0.30, 0.52, v)
    return Image.fromarray((a * (1 - k) + b * k).astype(np.uint8))


def grid(nx, ny):
    q = []
    for j in range(ny - 1):
        for i in range(nx - 1):
            a = j * nx + i
            q += [[a, a + 1, a + nx + 1], [a, a + nx + 1, a + nx]]
    return np.array(q)


def build(head: Head):
    """name -> dict(verts, tris, normals, uv, xy, bone, material); xy is each vertex's place in the front drawing."""
    out = {}
    s = head.spec
    e, m = s["eye"], s["mouth"]
    v, tri, xy = skin_mesh(head)
    uv = np.stack([v[:, 0] + 0.5, 1 - v[:, 1]], -1)
    out["Skin"] = dict(verts=v, tris=tri, normals=head.normal(v), uv=uv, xy=xy, bone="head", material="skin")

    def flat(name, p2, tri, z, uv, material="paint", bone="head"):
        p2 = head.within(p2, 0.955)  # nothing drawn on the face hangs past its edge
        p = head.front(p2[:, 0], p2[:, 1])
        n = head.normal(p)
        zz = np.broadcast_to(np.asarray(z, float), len(p2))
        if name.startswith("Lash"):  # past the eye's corner the lashes go straight on, off the face: in a three-quarter view they cross its outline
            over = np.maximum(np.abs(p2[:, 0]) - corner[0], 0)
            p[:, 2] = np.maximum(p[:, 2], np.where(over > 0, corner[2] - over * corner[3], -9))
        a, b, c = p[tri[:, 0]], p[tri[:, 1]], p[tri[:, 2]]
        nn = np.cross(b - a, c - a)
        tri = np.where((nn[:, 2] < 0)[:, None], tri[:, ::-1], tri)
        out[name] = dict(verts=p + n * zz[:, None], tris=tri, normals=n, uv=uv, xy=p2, bone=bone, material=material)

    u, l = head.eye_lines(25)
    q = head.front(u[-1, 0] - np.array([0, 0.02]), np.full(2, u[-1, 1]))
    corner = [u[-1, 0], u[-1, 1], q[0, 2], (q[1, 2] - q[0, 2]) / 0.02]
    # Ribbon offsets point up when the line runs from the inner to the outer corner.
    t = np.linspace(0, 1, 25)
    L = e["lash"]
    for side, sx in (("Left", 1), ("Right", -1)):
        mir = lambda p: p * [sx, 1]
        # Eye white: a patch behind the opening.
        c0 = e["x"] + e["iris_in"]
        gx, gy = np.meshgrid(u[0, 0] - 0.02 + (u[-1, 0] - u[0, 0] + 0.04) * np.linspace(0, 1, 15) ** 0.6, np.linspace(l[:, 1].min() - 0.026, u[:, 1].max() + 0.030, 11))
        p2 = np.stack([gx.ravel(), gy.ravel()], -1)
        vv = (gy.ravel() - gy.min()) / (gy.max() - gy.min())
        flat("White" + side, mir(p2), grid(15, 11), -0.024, np.stack([gx.ravel() * 0 + 0.5, 1 - vv], -1), "eyewhite")
        out["White" + side]["xy"] = None
        shallow(out["White" + side]["verts"], c0, 0.024)
        # Iris: a disc just in front of it, on the eye bone.
        rr, aa = np.meshgrid(np.linspace(0, 1, 7)[1:], np.linspace(0, 2 * np.pi, 33)[:-1], indexing="ij")
        d2 = np.r_[[[0, 0]], np.stack([(rr * np.cos(aa)).ravel(), (rr * np.sin(aa)).ravel()], -1)]
        tr = [[0, 1 + i, 1 + (i + 1) % 32] for i in range(32)]
        for k in range(5):
            for i in range(32):
                a, b = 1 + k * 32 + i, 1 + k * 32 + (i + 1) % 32
                tr += [[a, a + 32, b + 32], [a, b + 32, b]]
        c2 = np.array([sx * (e["x"] + e["iris_in"]), e["y"] + e["iris_up"]])
        # The highlight sits on the same side in both eyes, so the texture is never mirrored.
        flat("Iris" + side, c2 + d2 * e["iris"], np.array(tr), -0.007, np.stack([d2[:, 0] / 2 + 0.5, 0.5 - d2[:, 1] / 2], -1), "iris", side.lower() + "Eye")
        out["Iris" + side]["xy"] = None
        # The catchlights sit on the head, a little before the iris: when she looks away they stay with the light, and
        # when she turns they slide over the eye.
        sv, st = [], []
        for cx, cy, r in ((-0.34, 0.36, 0.22), (0.36, -0.42, 0.10)):
            o = len(sv)
            sv += [c2 + np.array([cx, cy]) * e["iris"]] + [c2 + (np.array([cx, cy]) + r * np.array([np.cos(w), np.sin(w)])) * e["iris"] for w in np.linspace(0, 2 * np.pi, 15)[:-1]]
            st += [[o, o + 1 + i, o + 1 + (i + 1) % 14] for i in range(14)]
        flat("Shine" + side, np.array(sv), np.array(st), -0.0022, swatch_uv("teeth", len(sv)))
        out["Shine" + side]["xy"] = None
        # Upper lashes: thin at the inner corner, thick past the middle, one wing past the outer corner.
        wing = np.array(L["wing"]) + u[-1]
        line = np.r_[u, [(u[-1] * 0.45 + wing * 0.55) + [0.0, -0.002], wing]]
        tt = np.linspace(0, 1, len(line))
        thick = 1.18 * L["thick"] * np.interp(tt, [0, 0.12, 0.45, 0.8, 0.93, 1], [0.12, 0.5, 0.95, 1.1, 0.7, 0.02])
        q, rt = ribbon(line, thick, 0.002 * (tt < 0.93))
        flat("Lash" + side, mir(q), rt, 0.005, swatch_uv("lash", len(q)))
        # Three lash points at the outer corner.
        sp, st = [], []
        for at, ln, lean in L["points"]:
            i = at * 24
            b0 = np.array([np.interp(i - 1.3, range(25), u[:, k]) for k in (0, 1)])
            b1 = np.array([np.interp(i + 1.3, range(25), u[:, k]) for k in (0, 1)])
            th = L["thick"] * 0.75
            tip = (b0 + b1) / 2 + np.array([np.cos(lean), np.sin(lean)]) * ln
            st.append([len(sp), len(sp) + 1, len(sp) + 2])
            sp += [b0 + [0, th * 0.4], b1 + [0, th * 0.2], tip]
        flat("LashPoints" + side, mir(np.array(sp)), np.array(st), 0.006, swatch_uv("lash", len(sp)))
        lo = l[8:-1]
        k = np.linspace(0, 1, len(lo))
        q, rt = ribbon(lo, 0.001 + 0 * k, 0.0052 * np.sin(np.pi * np.clip(k * 0.7 + 0.12, 0, 1)))
        flat("LowerLash" + side, mir(q), rt, 0.004, swatch_uv("lash_soft", len(q)))
        cr = u[3:-1] + np.stack([0.004 * t[3:-1], e["crease"] * (0.75 + 0.35 * np.sin(np.pi * t[3:-1]))], -1)
        k = np.linspace(0, 1, len(cr))
        q, rt = ribbon(cr, 0.0030 * np.sin(np.pi * k) + 1e-4, 0 * k)
        flat("Crease" + side, mir(q), rt, 0.004, swatch_uv("crease", len(q)))
        b = s["brow"]
        x = np.linspace(0, 1, 13)
        line = np.stack([b["inner"] + (b["outer"] - b["inner"]) * x, b["y"] + b["arch"] * np.sin(np.pi * x ** 0.8) - b["drop"] * x ** 2], -1)
        q, rt = ribbon(line, b["thick"] * np.interp(x, [0, 0.1, 0.6, 1], [0.35, 0.6, 0.5, 0.04]), b["thick"] * np.interp(x, [0, 0.1, 0.6, 1], [0.35, 0.6, 0.45, 0.04]))
        flat("Brow" + side, mir(q), rt, 0.006, swatch_uv("brow", len(q)))
        # The lid's inner wall, so no gap shows between the lids and the eye.
        loop = np.r_[u, l[-2:0:-1]]
        wall(out, head, "Wall" + side, mir(loop), [(0.0, 1.0), (0.029, 1.0)], "lid", False)
        shallow(out["Wall" + side]["verts"][len(loop):], c0, 0.029)
    mu, ml = head.mouth_lines(21)
    x = np.linspace(0, 1, 21)
    q, rt = ribbon(mu + [0, 0.0005], 0.0034 * np.interp(x, [0, 0.1, 0.5, 0.9, 1], [0.3, 1, 0.75, 1, 0.3]), 0.0014 * np.sin(np.pi * x) + 2e-4)
    flat("MouthLine", q, rt, 0.0030, swatch_uv("mouth_line", len(q)))
    # The whole line rides on the upper lip, so it never stretches over an open mouth.
    out["MouthLine"]["xy"] = np.r_[mu, mu] + [0, 0.0005]
    loop = np.r_[mu, ml[-2:0:-1]]
    wall(out, head, "Mouth", loop, [(0.0, 1.0), (0.03, 0.98), (0.09, 0.85), (0.12, 0.5)], "cavity", True)
    # Upper teeth and tongue, hidden behind the closed lips.
    gx, gy = np.meshgrid(np.linspace(-1, 1, 13), [0.0, 1.0])
    p2 = np.stack([gx.ravel() * m["half"] * 1.12, m["y"] + 0.018 - gy.ravel() * (0.028 - 0.012 * np.abs(gx.ravel()) ** 2)], -1)
    flat("Teeth", p2, grid(13, 2), -0.022, swatch_uv("teeth", len(p2)))
    out["Teeth"]["xy"] = None
    gx, gy = np.meshgrid(np.linspace(-1, 1, 9), np.linspace(-1, 1, 7))
    r = np.clip(np.hypot(gx, gy), 1, None)
    p2 = np.stack([(gx / r).ravel() * 0.042, m["y"] - 0.066 + (gy / r).ravel() * 0.030], -1)
    flat("Tongue", p2, grid(9, 7), -0.034 + 0.008 * (1 - (gy / r).ravel() ** 2), swatch_uv("tongue", len(p2)))
    out["Tongue"]["xy"] = None
    ears(out, head)
    return out


def shallow(v, x, depth):
    """Brings what lies `depth` behind an eye forward on its outer side (past x): from the far side the lid's wall would
    hide the white of the eye. Each by the same share of its depth and straight toward the front view, so there the two
    still meet on the same line."""
    v[:, 2] += 0.54 * depth * smooth(x - 0.02, x + 0.02, np.abs(v[:, 0]))


def wall(out, head, name, loop, rings, swatch, cap):
    n = len(loop)
    c = loop.mean(axis=0)
    base = head.front(loop[:, 0], loop[:, 1])
    vs, xy = [], []
    for depth, k in rings:
        q = c + (loop - c) * k
        # A lid goes in square to the face, or its outer corner would come out through the temple.
        vs.append(np.stack([q[:, 0], q[:, 1], base[:, 2] - depth], -1) if cap else base - head.normal(base) * depth)
        xy.append(loop)
    tri = []
    for r in range(len(rings) - 1):
        for i in range(n):
            a, b = r * n + i, r * n + (i + 1) % n
            tri += [[a, a + n, b + n], [a, b + n, b]]
    v = np.concatenate(vs)
    if cap:
        o = (len(rings) - 1) * n
        tri += [[o, o + i, o + i + 1] for i in range(1, n - 1)]
    tri = np.array(tri)
    # Seen from inside the loop.
    a, b, c3 = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    nn = np.cross(b - a, c3 - a)
    mid = np.r_[c, base[:, 2].mean() - 0.02]
    flip = np.einsum("ij,ij->i", nn, mid - (a + b + c3) / 3) < 0
    tri[flip] = tri[flip][:, ::-1]
    out[name] = dict(verts=v, tris=tri, normals=head.normal(np.tile(base, (len(rings), 1))), uv=swatch_uv(swatch, len(v)),
                     xy=np.concatenate(xy), bone="head", material="paint")


def ears(out, head):
    a = np.linspace(0, 2 * np.pi, 15)[:-1]
    e = head.spec["ear"]
    base = head.around(np.pi / 2, e["y"])
    outline = np.stack([np.cos(a) * (0.040 + 0.012 * np.sin(a)), np.sin(a) * 0.085 + 0.012 * np.cos(a)], -1)
    vs, tri = [], []
    for r, (k, d) in enumerate([(0.75, -0.02), (1.0, 0.022), (0.86, 0.034), (0.55, 0.016), (0.05, 0.012)]):
        z = -outline[:, 0] * k
        vs.append(np.stack([d + 0.35 * np.maximum(-z, 0) * 0 + 0.45 * np.maximum(outline[:, 0] * k, 0), outline[:, 1] * k, z], -1))
    n = len(a)
    for r in range(4):
        for i in range(n):
            p, q = r * n + i, r * n + (i + 1) % n
            tri += [[p, p + n, q + n], [p, q + n, q]]
    v = np.concatenate(vs) + base + [-0.006, 0, 0]
    tri = np.array(tri)
    x = v[tri]
    nn = np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0])
    c = base + [-0.05, 0, 0]
    flip = np.einsum("ij,ij->i", nn, x.mean(axis=1) - c) < 0
    tri[flip] = tri[flip][:, ::-1]
    for side, sx in (("Left", 1), ("Right", -1)):
        vv = v * [sx, 1, 1]
        out["Ear" + side] = dict(verts=vv, tris=tri if sx > 0 else tri[:, ::-1], normals=head.normal(vv),
                                 uv=np.tile([0.02, 0.05], (len(vv), 1)), xy=None, bone="head", material="skin")


def morphs(head: Head, parts: dict, names: dict) -> None:
    """Adds each part's morph targets: the expression's warp of the drawing, lifted back onto the head."""
    for key, part in parts.items():
        part["morphs"] = {}
        xy = part["xy"]
        for name, e in names.items():
            v = part["verts"]
            d = np.zeros_like(v)
            m = e.get("mouth", {})
            if key in ("Teeth", "Tongue"):
                d += inside_mouth(key, v, e)
            elif key.startswith("Iris") and "iris" in e and e.get("side", 1 if key.endswith("Left") else -1) == (1 if key.endswith("Left") else -1):
                k, dx, dy = e["iris"]
                q = v[:, :2] + [dx, dy]  # it slides over the face's own curve, or the eye white would cover it
                d += (v - v[0]) * (k - 1) + [dx, dy, 0]
                d[:, 2] += head.front(q[:, 0], q[:, 1])[:, 2] - head.front(v[:, 0], v[:, 1])[:, 2]
            elif xy is not None:
                ok = np.isfinite(xy[:, 0])
                q = warp(head, e, xy[ok])
                d[ok] = head.front(q[:, 0], q[:, 1]) - head.front(xy[ok, 0], xy[ok, 1])
                d[ok, 2] += push(head, e, xy[ok, 0], xy[ok, 1])
            if key == "Skin" and m and not e.get("still_jaw"):
                # The jaw follows an open mouth: the chin and the skin under it drop together.
                jaw = (1 - smooth(0.02, 0.15, v[:, 1])) * smooth(-0.05, 0.22, v[:, 2])
                d[:, 1] -= 0.34 * m.get("open_", 0) * np.exp(-(v[:, 0] / 0.34) ** 2) * jaw
                low = ~np.isfinite(xy[:, 0]) & (v[:, 1] < 0.15)
                d[low, 0] += m.get("jaw", 0) * smooth(0.0, 0.22, v[low, 2])
            if np.abs(d).max() > 2e-4:
                part["morphs"][name] = d


def inside_mouth(key, v, e):
    """Teeth and tongue: a round mouth hides them, a dropped jaw takes the tongue along, tongueOut brings it out."""
    m, d = e.get("mouth", {}), np.zeros_like(v)
    hide = smooth(0.2, 0.55, m.get("round_", 0))
    if key == "Teeth":
        d[:, 1] += 0.030 * hide
    else:
        d[:, 1] -= 0.030 * hide
        if e.get("tongue"):
            k = smooth(v[:, 1].min(), v[:, 1].max(), v[:, 1])
            d += np.stack([-0.35 * v[:, 0], 0.028 - 0.012 * k, 0.075 - 0.03 * k], -1)
    return d
