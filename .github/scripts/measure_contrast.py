"""Contrast measured from a screenshot already in a CI log (the same method as AmikaCore ContrastMeter.swift).

    python3 .github/scripts/measure_contrast.py SHOT.jpg SCREEN_WIDTH_PT "x,y,w,h" ["x,y,w,h" ...]

Frames are in screen points, as Apple's audit prints them; the shot may be downscaled (CI logs carry 700-pixel-wide
JPEGs), which blurs glyphs and so can only lower the measure: a frame that measures 4.5:1 or better here does better
at full size.
"""
import sys

from PIL import Image


def luminance(r: int, g: int, b: int) -> float:
    def lin(c: int) -> float:
        s = c / 255
        return s / 12.92 if s <= 0.04045 else ((s + 0.055) / 1.055) ** 2.4

    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)


def ratio(a: float, b: float) -> float:
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


INK = 1.5


def measure(width: int, height: int, rgb: list) -> dict | None:
    """rgb: width*height (r, g, b) tuples, row by row. Returns background, text, ratio (worst line), lines."""
    if width <= 0 or height <= 0 or len(rgb) < width * height:
        return None
    lum = [luminance(*p) for p in rgb]
    buckets: dict = {}
    for p, l in zip(rgb, lum):
        key = (p[0] >> 4, p[1] >> 4, p[2] >> 4)
        n, s = buckets.get(key, (0, 0.0))
        buckets[key] = (n + 1, s + l)
    n, s = max(buckets.values(), key=lambda v: v[0])
    background = s / n
    lines, current = [], []
    for y in range(height):
        row = [l for l in lum[y * width:(y + 1) * width] if ratio(l, background) >= INK]
        if row:
            current += row
        elif current:
            lines.append(current)
            current = []
    if current:
        lines.append(current)
    if not lines:
        return None
    worst = None
    for ink in lines:
        ink = sorted(ink, key=lambda l: ratio(l, background), reverse=True)
        take = min(len(ink), max(3, len(ink) // 20))
        text = sum(ink[:take]) / take
        r = ratio(text, background)
        if worst is None or r < worst[1]:
            worst = (text, r)
    return {"background": background, "text": worst[0], "ratio": worst[1], "lines": len(lines)}


def measure_frame(image: Image.Image, screen_width_pt: float, frame: tuple) -> dict | None:
    scale = image.width / screen_width_pt
    x, y, w, h = frame
    box = (round(x * scale), round(y * scale), round((x + w) * scale), round((y + h) * scale))
    crop = image.convert("RGB").crop(box)
    raw = crop.tobytes()
    return measure(crop.width, crop.height, list(zip(raw[0::3], raw[1::3], raw[2::3])))


def main(argv: list) -> int:
    image = Image.open(argv[1])
    width = float(argv[2])
    for spec in argv[3:]:
        frame = tuple(float(v) for v in spec.split(","))
        m = measure_frame(image, width, frame)
        print(f"{spec}: " + ("no text" if m is None else f"{m['ratio']:.2f}:1 over {m['lines']} line(s)"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
