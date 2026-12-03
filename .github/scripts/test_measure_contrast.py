"""measure_contrast.py: the same cases as AmikaCore's ContrastMeterTests."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
import measure_contrast as mc  # noqa: E402


def bars(background, ink, rows, width=40, height=20, edge=None):
    pixels = []
    for y in range(height):
        for x in range(width):
            inside = 2 <= x < width - 2
            if inside and any(a <= y < b for a, b in rows):
                pixels.append(ink)
            elif inside and edge and any(y in (a - 1, b) for a, b in rows):
                pixels.append(edge)
            else:
                pixels.append(background)
    return pixels


def test_wcag_numbers():
    assert abs(mc.ratio(mc.luminance(0, 0, 0), mc.luminance(255, 255, 255)) - 21) < 1e-9
    assert abs(mc.ratio(mc.luminance(0x76, 0x76, 0x76), 1) - 4.54) < 0.01


def test_black_on_white():
    m = mc.measure(40, 20, bars((255, 255, 255), (0, 0, 0), [(5, 9)]))
    assert abs(m["ratio"] - 21) < 0.01 and m["lines"] == 1


def test_worst_line_decides():
    px = bars((255, 255, 255), (0, 0, 0), [(2, 5)])
    second = bars((255, 255, 255), (0x76, 0x76, 0x76), [(10, 13)])
    px[10 * 40:13 * 40] = second[10 * 40:13 * 40]
    m = mc.measure(40, 20, px)
    assert m["lines"] == 2 and abs(m["ratio"] - 4.54) < 0.01


def test_edges_do_not_lower_it():
    assert mc.measure(40, 20, bars((255, 255, 255), (0, 0, 0), [(5, 9)], edge=(170, 170, 170)))["ratio"] > 15


def test_low_contrast_fails_and_no_text_is_none():
    assert mc.measure(40, 20, bars((255, 255, 255), (0xAA,) * 3, [(4, 8)]))["ratio"] < 4.5
    assert mc.measure(10, 10, [(200, 200, 200)] * 100) is None


def test_frames_are_in_points_on_a_downscaled_shot():
    # A 1024-point screen captured 512 pixels wide: the frame (100, 50, 200, 40) is pixels (50, 25)-(150, 45).
    image = Image.new("RGB", (512, 384), (255, 255, 255))
    ImageDraw.Draw(image).rectangle((60, 30, 140, 38), fill=(0, 0, 0))
    ImageDraw.Draw(image).rectangle((300, 30, 400, 38), fill=(0xCC, 0xCC, 0xCC))  # outside the frame: not measured
    m = mc.measure_frame(image, 1024, (100, 50, 200, 40))
    assert abs(m["ratio"] - 21) < 0.01
