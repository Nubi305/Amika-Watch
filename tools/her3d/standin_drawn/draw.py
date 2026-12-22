"""Draws the front, side and back sheet of "Ione", a made-up adult: nobody's character, drawn by hand-placed curves.

Nothing here knows the 3D maker: the sheet is a flat drawing, as an artist's would be, so building her from it is a fair
test of make.py. Run it to make front.png, side.png and back.png again: python3 tools/her3d/standin_drawn/draw.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.interpolate import CubicSpline

W, H, SS = 1200, 2000, 3
C = dict(paper="#ffffff", line="#3a2a3c", skin="#f9dccb", skin2="#e6ac98", hair="#5b4a86", hair2="#43346a", hair3="#8d7cc0", blouse="#cfdcea", blouse2="#a3b2cc",
         skirt="#c9953f", skirt2="#9d6c2c", band="#5a2f3f", belt="#4a3038", boot="#33303f", boot2="#211f2b", iris="#a8611f", iris2="#e9b04a", white="#fffdfb",
         lip="#d97f78", blush="#f2a596", mouth="#8c4040", button="#5a2f3f")


def spline(points, closed=False, n=16):
    p = np.array(points, float)
    if closed:
        p = np.r_[p, p[:1]]
    if len(p) < 3:
        return p
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1) ** 0.5)]
    return CubicSpline(d, p, bc_type="periodic" if closed else "natural")(np.linspace(0, d[-1], n * len(p)))


class Page:
    def __init__(self, flip=1):
        self.im = Image.new("RGB", (W * SS, H * SS), C["paper"])
        self.cx, self.flip = W / 2, flip

    def px(self, p, m=1):
        p = np.asarray(p, float)
        return [((self.cx + self.flip * m * x) * SS, y * SS) for x, y in p]

    def fill(self, p, colour, line=3.0, m=1):
        d = ImageDraw.Draw(self.im)
        q = self.px(p, m)
        d.polygon(q, fill=C[colour])
        if line:
            d.line(q + q[:2], fill=C["line"], width=int(line * SS), joint="curve")

    def stroke(self, p, colour="line", width=3.0, m=1, taper=True):
        """A pen line, thin at both ends."""
        q = np.array(self.px(p, m))
        n = len(q)
        d = ImageDraw.Draw(self.im)
        k = np.linspace(0, 1, n)
        w = width * SS / 2 * (np.sin(np.pi * k) ** 0.5 * 0.85 + 0.15 if taper else np.ones(n))
        for i in range(n - 1):
            for t in np.linspace(0, 1, 2 + int(np.hypot(*(q[i + 1] - q[i])) / 1.5)):
                x, y = q[i] * (1 - t) + q[i + 1] * t
                r = w[i] * (1 - t) + w[i + 1] * t
                d.ellipse([x - r, y - r, x + r, y + r], fill=C[colour])

    def both(self, f, *a, **k):
        for m in (1, -1):
            f(*a, m=m, **k)

    def shade(self, p, colour, inside, m=1):
        """Fills p only where it lies inside another shape."""
        a, b = Image.new("L", self.im.size), Image.new("L", self.im.size)
        ImageDraw.Draw(a).polygon(self.px(p, m), fill=255)
        ImageDraw.Draw(b).polygon(self.px(inside, m), fill=255)
        self.im.paste(C[colour], mask=Image.composite(a, Image.new("L", a.size), b))

    def soft(self, x, y, rx, ry, colour, strength, m=1):
        a = Image.new("L", self.im.size)
        (x0, y0), = self.px([(x, y)], m)
        ImageDraw.Draw(a).ellipse([x0 - rx * SS, y0 - ry * SS, x0 + rx * SS, y0 + ry * SS], fill=int(255 * strength))
        self.im.paste(C[colour], mask=a.filter(ImageFilter.GaussianBlur(5 * SS)))

    def save(self, name):
        self.im.resize((W, H), Image.LANCZOS).save(Path(__file__).with_name(name), optimize=True)


def broad(p):
    """The figure's curves were laid out narrow: shoulders and waist a third wider, the arms moved out as they are."""
    p = np.array(p, float)
    x = np.abs(p[:, 0])
    p[:, 0] = np.sign(p[:, 0]) * np.where(x < 84, x * 1.36, x + 30)
    return p


SLEEVE = broad(spline([(48, 446), (84, 458), (106, 488), (124, 560), (146, 660), (172, 760), (204, 838), (206, 862), (160, 874), (128, 800), (102, 690), (82, 575), (60, 500)]))
CUFF = broad([(163, 866), (206, 853), (213, 884), (174, 898)])
HAND = broad(spline([(178, 892), (208, 882), (222, 915), (232, 950), (240, 985), (236, 1006), (226, 1000), (222, 1010), (212, 1006), (206, 1000), (198, 975), (192, 955), (184, 975), (176, 968), (180, 930)], True))
TORSO = broad([(0, 430), (40, 440), (80, 462), (88, 540), (86, 590), (80, 640), (70, 700), (64, 742), (0, 748)])
SKIRT_EDGE = spline([(66, 764), (92, 815), (112, 900), (136, 1040), (160, 1200), (178, 1360), (190, 1500)]) * [1.34, 1]


def skirt(pg, back=False):
    hem = spline([(190, 1500), (150, 1514), (90, 1520), (0, 1524)]) * [1.34, 1]
    half = np.r_[SKIRT_EDGE, hem]
    whole = np.r_[[(0, 760)], half, (half * [-1, 1])[::-1]]
    pg.fill(whole, "skirt")
    for x0, x1, w in ((8, 18, 9), (26, 62, 12), (45, 112, 13), (58, 156, 11)):
        fold = spline([(x0 * 0.98, 790), (x0 * 0.7 + x1 * 0.3, 1000), (x1, 1512), (x1 + w * 1.6, 1510), (x0 * 0.7 + x1 * 0.3 + w * 0.5, 1040), (x0, 790)]) * [1.34, 1]
        pg.both(pg.shade, fold, "skirt2", np.r_[[(0, 760)], half, [(0, 1524)]])
    band = np.r_[spline([(180, 1428), (145, 1440), (88, 1446), (0, 1450)]), [(0, 1484)], spline([(0, 1484), (90, 1481), (147, 1474), (187, 1462)])]
    pg.both(pg.fill, band * [1.34, 1], "band", 0)
    pg.stroke(half, width=3)
    pg.stroke(half * [-1, 1], width=3)


def boots(pg, back=False):
    for m in (1, -1):
        if back:
            b = spline([(28, 1500), (76, 1500), (74, 1640), (68, 1760), (74, 1850), (72, 1892), (32, 1892), (30, 1850), (34, 1760), (28, 1640)], True) + [14, 0]
        else:
            b = spline([(28, 1500), (76, 1500), (74, 1640), (68, 1760), (76, 1820), (84, 1870), (78, 1896), (34, 1896), (28, 1870), (34, 1820), (34, 1760), (28, 1640)], True) + [14, 0]
        pg.fill(b, "boot", m=m)
        pg.shade(spline([(28, 1500), (42, 1500), (44, 1760), (44, 1896), (20, 1896), (20, 1500)]) + [14, 0], "boot2", b, m=m)
        pg.stroke(spline([(33, 1790), (52, 1798), (70, 1790)]) + [14, 0], width=2.5, m=m)


def blouse(pg, back=False):
    for m in (1, -1):
        pg.fill(HAND, "skin", 2.5, m=m)
        if not back:
            pg.stroke(broad(spline([(214, 962), (220, 982), (222, 1004)])), width=2, m=m)
        pg.fill(SLEEVE, "blouse", m=m)
        pg.shade(broad(spline([(60, 500), (92, 575), (112, 690), (140, 800), (170, 880), (120, 880), (70, 640)])), "blouse2", SLEEVE, m=m)
        pg.fill(CUFF, "band", m=m)
    t = np.array(TORSO, float)
    whole = np.r_[t, (t * [-1, 1])[::-1]]
    pg.fill(whole, "blouse", 0)
    for m in (1, -1):
        pg.shade(broad(spline([(88, 540), (72, 600), (58, 680), (52, 750), (90, 750), (100, 600)])), "blouse2", whole, m=m)
        pg.stroke(broad(spline([(80, 470), (87, 540), (86, 590), (80, 640), (70, 700), (64, 742)])), width=3, m=m)
    pg.fill([(-90, 736), (90, 736), (94, 770), (-94, 770)], "belt")


def glints(pg, places):
    """The hair's shine: short bent strokes that follow the curve of the head."""
    for x, y, w in places:
        k = np.linspace(-1, 1, 24)
        arc = np.stack([x + k * w, y - 5 * (1 - k ** 2) + 0.0006 * (x + k * w) ** 2], -1)
        teeth = np.stack([x + k[::-1] * w * 0.96, y + 9 + 5 * np.abs(np.sin(k * 5 + x)) * (1 - k ** 2) + 0.0006 * (x + k * w)[::-1] ** 2], -1)
        pg.fill(np.r_[arc, teeth], "hair3", 0)


def collar(pg):
    pg.fill([(-31, 412), (31, 412), (37, 452), (-37, 452)], "blouse")
    for m in (1, -1):
        pg.fill([(0, 446), (30, 418), (58, 452), (28, 484)], "blouse", m=m)


FACE = [(0, 392), (18, 387), (42, 371), (68, 346), (88, 314), (99, 278), (104, 240), (102, 190), (80, 150), (0, 140)]
BACK_HAIR = spline([(0, 104), (62, 110), (110, 138), (136, 190), (143, 260), (142, 350), (138, 470), (142, 600), (150, 740), (152, 860), (140, 960), (128, 1040), (118, 985), (104, 930), (98, 1085),
                    (80, 1000), (62, 1130), (40, 1020), (22, 1150), (0, 1040)])


def eye(pg, m):
    white = spline([(26, 294), (34, 279), (50, 270), (68, 274), (80, 288), (72, 300), (54, 306), (36, 303)], True)
    pg.fill(white, "white", 0, m=m)
    ex, ey, rx, ry = 53, 287, 15.5, 18.5
    circle = lambda x, y, a, b: np.stack([x + np.cos(np.linspace(0, 6.2832, 40)) * a, y + np.sin(np.linspace(0, 6.2832, 40)) * b], -1)
    for (x, y, a, b), c in (((ex, ey, rx, ry), "line"), ((ex, ey, rx - 1.6, ry - 1.6), "iris"), ((ex, ey + 8, rx - 5, 8), "iris2"), ((ex, ey, 5, 6.5), "line")):
        pg.shade(circle(x, y, a, b), c, white, m=m)
    pg.shade(circle(ex + (-5) * m, ey - 7, 4.6, 5), "white", white, m=m)
    pg.fill(np.r_[spline([(24, 296), (33, 279), (50, 269), (69, 272), (84, 286), (90, 282)]), spline([(90, 282), (82, 291), (68, 279), (50, 275), (36, 283), (27, 297)])], "line", 0, m=m)
    pg.stroke(spline([(42, 306), (56, 308), (72, 301)]), "skin2", 2.2, m=m)
    pg.stroke(spline([(36, 270), (52, 261), (70, 263)]), "skin2", 2.0, m=m)
    pg.stroke(spline([(20, 243), (44, 232), (66, 234), (84, 246)]), "hair2", 5.0, m=m)


def front():
    pg = Page()
    whole = np.r_[BACK_HAIR, (BACK_HAIR * [-1, 1])[::-1]]
    pg.fill(whole, "hair2")
    boots(pg), skirt(pg), blouse(pg)
    pg.stroke([(0, 486), (0, 734)], width=2.2, taper=False)
    for y in (510, 560, 610, 660, 710):
        a = np.linspace(0, 6.2832, 20)
        pg.fill(np.stack([9 + np.cos(a) * 5, y + np.sin(a) * 5], -1), "button", 0)
    pg.fill([(-25, 370), (25, 370), (28, 440), (-28, 440)], "skin", 2.5)
    pg.shade([(-30, 360), (30, 360), (27, 402), (0, 412), (-27, 402)], "skin2", [(-25, 370), (25, 370), (28, 440), (-28, 440)])
    collar(pg)
    half = spline(FACE)
    pg.fill(np.r_[half, (half * [-1, 1])[::-1]], "skin", 2.5)
    pg.both(pg.soft, 62, 322, 17, 7, "blush", 0.75)
    for m in (1, -1):
        eye(pg, m)
    pg.stroke([(-1, 327), (3, 331)], "skin2", 3.5)
    pg.stroke(spline([(-19, 351), (-10, 354), (0, 353), (10, 354), (19, 351)]), "mouth", 3.0)
    pg.stroke(spline([(-6, 362), (0, 363), (6, 362)]), "lip", 3.0)
    # Fringe swept from a parting on her left, and two long locks before the ears.
    x0 = 24
    for a, tip, b in (((-100, 200), (-104, 330), (-66, 190)), ((-84, 180), (-72, 300), (-40, 180)), ((-60, 170), (-40, 268), (-8, 170)), ((-30, 160), (-6, 258), (20, 165)),
                      ((22, 160), (52, 252), (62, 170)), ((50, 170), (88, 282), (86, 180)), ((78, 180), (108, 326), (106, 200))):
        lock = np.r_[spline([(x0, 112), ((x0 + a[0]) / 2, 128), a, ((a[0] * 0.5 + tip[0] * 0.5) - 3, (a[1] + tip[1]) / 2 + 10), tip]),
                     spline([tip, ((b[0] + tip[0]) / 2 + 9, (b[1] + tip[1]) / 2 + 4), b, ((x0 + b[0]) / 2, 135), (x0, 112)])]
        pg.fill(lock, "hair", 2.2)
    for m in (1, -1):
        lock = np.r_[spline([(100, 170), (134, 240), (134, 380), (128, 520), (112, 640)]), spline([(112, 640), (108, 520), (104, 400), (104, 300), (92, 190)])]
        pg.fill(lock, "hair", 2.4, m=m)
        pg.stroke(spline([(114, 230), (121, 380), (115, 560)]), "hair2", 2.5, m=m)
    top = np.r_[spline([(-137, 215), (-128, 170), (-104, 134), (-62, 109), (0, 103), (62, 109), (104, 134), (128, 170), (137, 215)]), spline([(120, 214), (90, 176), (24, 124), (-30, 140), (-90, 176), (-120, 214)])]
    pg.fill(top, "hair", 0)
    pg.stroke(top[: len(top) * 9 // 15], width=3)
    pg.stroke(spline([(24, 106), (23, 120), (28, 140)]), "hair2", 3)
    glints(pg, ((-88, 180, 15), (-46, 180, 19), (54, 178, 17), (92, 180, 11)))
    pg.save("front.png")


def back():
    pg = Page()
    boots(pg, True), skirt(pg, True), blouse(pg, True)
    whole = np.r_[BACK_HAIR, (BACK_HAIR * [-1, 1])[::-1]]
    pg.fill(whole, "hair")
    for x0, x1, y in ((16, 24, 1100), (44, 62, 1080), (80, 100, 1030), (112, 132, 990), (124, 146, 800)):
        for m in (1, -1):
            pg.stroke(spline([(x0 * 0.6, 170), (x0, 420), (x0 * 0.9, 700), (x1, y)]), "hair2", 3.5, m=m)
            pg.shade(spline([(x0 * 0.9, 400), (x0 * 0.9, 700), (x1, y), (x1 - 14, y - 60), (x0 * 0.8 - 5, 640)]), "hair2", whole[: len(BACK_HAIR)], m=m)
    glints(pg, ((-94, 190, 17), (-48, 188, 22), (2, 187, 20), (50, 188, 22), (96, 190, 15)))
    pg.save("back.png")


def side():
    """She faces the picture's right."""
    pg = Page()
    pg.fill(spline([(-46, 1500), (22, 1500), (20, 1640), (12, 1750), (20, 1806), (66, 1846), (92, 1874), (88, 1896), (-44, 1896), (-48, 1850), (-42, 1760), (-48, 1640)], True), "boot")
    s = np.r_[spline([(-66, 764), (-92, 830), (-118, 1000), (-146, 1250), (-166, 1500)]), spline([(-166, 1500), (-90, 1518), (0, 1524), (90, 1518), (150, 1500)]), spline([(150, 1500), (132, 1250), (106, 1000), (72, 830), (48, 764)])] * [1.3, 1]
    pg.fill(s, "skirt")
    for a, b in ((-40, -110), (-14, -50), (8, 14), (28, 76), (40, 118)):
        pg.shade(spline([(a, 780), (a * 0.6 + b * 0.4, 1050), (b, 1516), (b + 18, 1516), (a * 0.6 + b * 0.4 + 7, 1050), (a + 3, 780)]) * [1.3, 1], "skirt2", s)
    pg.shade(np.r_[spline([(-170, 1428), (-80, 1444), (0, 1450), (80, 1444), (160, 1428)]), spline([(160, 1462), (80, 1478), (0, 1484), (-80, 1478), (-170, 1462)])] * [1.3, 1], "band", s)
    t = np.r_[spline([(-22, 440), (-56, 490), (-62, 560), (-52, 650), (-60, 745)]), spline([(44, 745), (46, 680), (62, 600), (64, 555), (44, 490), (24, 440)])] * [1.15, 1]
    pg.fill(t, "blouse")
    pg.fill([(-78, 736), (60, 736), (64, 770), (-84, 770)], "belt")
    pg.fill([(-22, 372), (28, 372), (24, 440), (-24, 440)], "skin", 2.5)
    pg.fill([(-26, 420), (30, 428), (38, 462), (-34, 452)], "blouse")
    pg.fill(spline([(-18, 886), (20, 886), (32, 930), (30, 985), (18, 1008), (6, 990), (-6, 960)], True), "skin", 2.5)
    arm = spline([(-34, 470), (0, 450), (30, 476), (38, 560), (34, 660), (30, 760), (36, 850), (28, 876), (-26, 876), (-34, 840), (-30, 740), (-38, 640), (-44, 550)], True)
    pg.fill(arm, "blouse")
    pg.shade(spline([(-50, 470), (-26, 560), (-18, 700), (-20, 880), (-60, 880), (-60, 500)]), "blouse2", arm)
    pg.fill([(-26, 866), (30, 866), (28, 896), (-24, 896)], "band")
    # The face, brow to throat.
    face = np.r_[spline([(70, 140), (92, 180), (99, 220), (100, 256), (97, 278), (101, 298), (111, 317), (114, 326), (104, 334), (100, 341), (104, 350), (100, 354), (102, 361), (97, 368), (98, 380), (90, 391), (66, 392), (34, 384), (0, 366)]), [(0, 150)]]
    pg.fill(face, "skin", 2.5)
    pg.soft(58, 322, 14, 7, "blush", 0.7)
    white = spline([(66, 290), (76, 272), (90, 270), (92, 290), (86, 304), (72, 302)], True)
    pg.fill(white, "white", 0)
    a = np.linspace(0, 6.2832, 40)
    for rx, ry, c in ((8, 18, "line"), (6.6, 16.5, "iris"), (2.6, 6, "line")):
        pg.shade(np.stack([85 + np.cos(a) * rx, 287 + np.sin(a) * ry], -1), c, white)
    pg.stroke(spline([(58, 288), (70, 273), (84, 267), (96, 271)]), width=7)
    pg.stroke(spline([(56, 246), (74, 235), (92, 238)]), "hair2", 5)
    pg.stroke(spline([(86, 350), (94, 354), (102, 353)]), "mouth", 3)
    h = np.r_[spline([(40, 104), (-20, 100), (-84, 124), (-124, 178), (-134, 250), (-126, 360), (-112, 470), (-110, 600), (-122, 760), (-132, 900), (-128, 1000), (-112, 1130), (-96, 1010), (-84, 1090), (-66, 960), (-58, 800), (-52, 640), (-40, 500), (-10, 380), (14, 280), (40, 180)])]
    pg.fill(h, "hair")
    for x in (-100, -76, -48):
        pg.stroke(spline([(x * 0.4, 150), (x, 330), (x * 0.9, 600), (x - 14, 940)]), "hair2", 3)
    lock = np.r_[spline([(30, 130), (52, 230), (44, 380), (36, 520), (28, 640)]), spline([(28, 640), (14, 520), (12, 380), (8, 250), (8, 150), (30, 130)])]
    pg.fill(lock, "hair", 2.4)
    for a, tip, b in (((60, 170), (52, 322), (34, 190)), ((92, 176), (74, 286), (54, 180)), ((112, 190), (104, 262), (76, 180))):
        pg.fill(np.r_[spline([(-6, 101), (30, 103), (a[0] * 0.80, 122), a, tip]), spline([tip, b, (b[0] * 0.6, 136), (-6, 101)])], "hair", 2.2)
    glints(pg, ((-88, 196, 18), (-40, 190, 22), (16, 188, 22), (72, 184, 15)))
    pg.save("side.png")


if __name__ == "__main__":
    front(), back(), side()
