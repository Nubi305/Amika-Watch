"""How close the built model comes to the drawings: she is drawn from the front, the side and the back in the drawings' own
pose and scale, and each view is compared: silhouette overlap, colour distance, and the things most off in words.
"""
from __future__ import annotations

import numpy as np
from PIL import Image
from scipy import ndimage

from drawings import Reader, lab
from render import Model, camera, draw, euler

BANDS = [("crown", 0.88, 1.01), ("face", 0.0, 0.88), ("neck and shoulders", None, None), ("chest and arms", None, None), ("upper skirt", None, None), ("skirt hem", None, None), ("legs and boots", None, None)]
KNOBS = {"crown": "hair volume: hair.back.layers offset", "face": "front.jaw and front.side_locks", "neck and shoulders": "front.neck, front.shoulder", "chest and arms": "front.wrist, outfit.sleeve",
         "upper skirt": "front.waist, skirt.outline", "skirt hem": "front.hem, skirt.outline", "legs and boots": "body.leg"}


def bands(design, d, chin):
    """Rows of the drawing for each named band: (name, first, last)."""
    fit = design["fit"]
    at = lambda y: int(d.ground - y * d.px)
    s, w = fit["y"][2][1], fit["y"][1][1]
    hem = design["skirt"]["hem"]
    brow = chin - int(0.55 * design["head_height"] * d.px)
    cuts = [d.top, brow, chin, at(s - 0.04), at(w), at((w + hem) / 2), at(hem - 0.01), d.ground]
    return [(b[0], a, z) for b, a, z in zip(BANDS, cuts, cuts[1:])]


def pictures(model: Model, design: dict, r: Reader):
    """view -> (drawing, its silhouette, her picture in the same frame, her silhouette)."""
    a = design["pose"]["arm"]
    model.weights = {}
    model.pose({"leftUpperArm": euler(0, 0, -a), "rightUpperArm": euler(0, 0, a)})
    model.settle(3.0)
    out = {}
    for d, yaw, cx in ((r.front, 0.0, r.cx), (r.side, -np.pi / 2, None), (r.back, np.pi, r.back.cx)):
        if cx is None:  # line the side view up at the bridge of the nose
            bridge = design["eye"]["y"]
            from face import Head
            z = float(Head(design).front(np.array([0.0]), np.array([bridge]))[0, 2]) * design["head_height"]
            head = model.P[model.bones["head"]]
            z += head[2] + design["body"]["face_forward"]
            cx = r.bridge - z * d.px
        # The picture's middle, in metres, seen flat.
        up, off = (d.ground - d.h / 2) / d.px, (d.w / 2 - cx) / d.px
        at = np.array([off * np.cos(yaw), up, -off * np.sin(yaw)])
        im, mask = draw(model, camera(at, yaw, tall=d.h / d.px) | {"light": "camera"}, d.w, d.h, background="#ffffff", fine=1, mask=True)
        out[d.view] = (d, d.body, np.asarray(im, float), mask)
    return out


def compare(model: Model, design: dict, r: Reader) -> tuple[dict, dict]:
    """(the report, the pictures)."""
    shots, report, worst = pictures(model, design, r), {}, []
    chin_front = r.s["front"]["chin"][1]
    for view, (d, want, got, mask) in shots.items():
        chin = int(d.top + (chin_front - r.front.top) * d.px / r.front.px)
        blur = lambda im: np.stack([ndimage.gaussian_filter(im[..., i], 5) for i in range(3)], -1)
        off = np.linalg.norm(lab(blur(d.rgb)) - lab(blur(got)), axis=-1)
        both = want & mask
        report[view] = {"silhouette": round(float(both.sum() / (want | mask).sum()), 3), "colour": round(float(off[both].mean()), 1)}
        for name, y0, y1 in bands(design, d, chin):
            w, g = want[y0:y1], mask[y0:y1]
            if not len(w):
                continue
            ends = lambda m: (np.argmax(m, axis=1), m.shape[1] - np.argmax(m[:, ::-1], axis=1))
            ok = w.any(axis=1) & g.any(axis=1)
            if not ok.any():
                continue
            (a0, a1), (b0, b1) = ends(w[ok]), ends(g[ok])
            mm = 1000 / d.px
            left, right = float(np.mean(a0 - b0) * mm), float(np.mean(b1 - a1) * mm)
            for side, x in (("left", left), ("right", right)):
                worst.append((abs(x) / 10, f"{view}, {name}: the outline on the picture's {side} is {abs(x):.0f} mm too far {'out' if x > 0 else 'in'} ({KNOBS[name]})"))
            c = float(off[y0:y1][both[y0:y1]].mean()) if both[y0:y1].any() else 0.0
            worst.append((c / 10, f"{view}, {name}: colours are {c:.0f} apart (colours, or what covers what)"))
    worst.sort(key=lambda w: -w[0])
    report["most_off"] = [t for _, t in worst[:3]]
    return report, shots


def side_by_side(shots) -> Image.Image:
    """Drawing, model, and where the outlines differ (red: missing, blue: too much), for each view."""
    rows = []
    for d, want, got, mask in shots.values():
        diff = np.full(d.rgb.shape, 255.0)
        diff[want & mask] = 215
        diff[want & ~mask] = (214, 69, 65)
        diff[~want & mask] = (52, 110, 200)
        x = np.flatnonzero((want | mask).any(axis=0))
        cut = slice(max(x[0] - 20, 0), x[-1] + 20)
        rows.append(np.concatenate([d.rgb[:, cut], got[:, cut], diff[:, cut]], axis=1))
    im = Image.fromarray(np.concatenate(rows, axis=1).clip(0, 255).astype(np.uint8))
    return im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
