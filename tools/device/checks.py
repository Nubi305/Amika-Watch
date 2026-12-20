"""Checks on one screen of the app: her face is drawn, no error banner, the text fits (docs/PHONE_EYES.md).

Each check reads the accessibility elements iph gives (identifiers, frames in points) and, for the face, the
screenshot's pixels too. A check answers "pass", "fail" or "not measured", with one plain line; never a guess.

What these cannot see: text cut short with "..." on screen (the accessibility label holds the whole text), colours and
contrast, and anything inside her drawn face beyond "it is not one flat colour". The screenshots stay on the Mac for a
person to look at.
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

from .driver import Element, Rect, Screen

PASS, FAIL, NOT_MEASURED = "pass", "fail", "not measured"
ABSENT = "not in this build"  # a page the walk looks for that the app doesn't have yet: neither pass nor fail

FACE_ID = "amikaFace"
MIN_FACE_PT = 40.0
# The face's pixels: the spread of grey levels inside its frame. A face that did not draw is one flat colour.
MIN_FACE_SPREAD = 6.0
# Banners and lines the app shows when something is wrong (AmikaPhone: ResilienceViews, PairingView, Onboarding).
ERROR_IDS = ("storageFullBanner", "watchLinkProblem", "pairingError", "onboardingTestError", "mindRetry",
             "cameraPermissionText", "linkBanner", "pairingCameraProblem", "artPackProblem", "keepMemoryExportFailure")
ERROR_WORDS = re.compile(r"\b(error|failed|crashed|went wrong|couldn't load|can't load|try again later)\b", re.I)
TEXT_ROLES = ("text", "header", "static_text", "link", "button")
# Only plain text is held to "not on top of another": a button's own label sits inside it.
PLAIN_TEXT = ("text", "header", "static_text")
OVERLAP = 0.3


@dataclass(frozen=True)
class Check:
    name: str
    verdict: str
    line: str


def _on_screen(e: Element) -> bool:
    return e.on_screen and e.frame is not None and e.frame.area > 0


def _spread(path: Path, frame: Rect, screen: Screen) -> Optional[float]:
    """The standard deviation of grey levels inside `frame` (points) in the screenshot; None without Pillow or a
    readable picture."""
    try:
        from PIL import Image, ImageStat
    except ImportError:
        return None
    try:
        with Image.open(path) as image:
            image.load()
            if not screen.width or not screen.height:
                return None
            sx, sy = image.width / screen.width, image.height / screen.height
            box = (max(0, int(frame.x * sx)), max(0, int(frame.y * sy)),
                   min(image.width, int((frame.x + frame.w) * sx)), min(image.height, int((frame.y + frame.h) * sy)))
            if box[2] <= box[0] or box[3] <= box[1]:
                return None
            return float(ImageStat.Stat(image.crop(box).convert("L")).stddev[0])
    except (OSError, ValueError):
        return None


def face_drawn(screen: Screen, shot: Optional[Path]) -> Check:
    faces = [e for e in screen.by_id(FACE_ID) if _on_screen(e)]
    if not faces:
        return Check("face", FAIL, "Her face isn't on this screen (no amikaFace element on screen).")
    face = max(faces, key=lambda e: e.frame.area if e.frame else 0)
    assert face.frame is not None
    if face.frame.w < MIN_FACE_PT or face.frame.h < MIN_FACE_PT:
        return Check("face", FAIL, f"Her face is only {face.frame.w:.0f} x {face.frame.h:.0f} points.")
    if shot is None:
        return Check("face", NOT_MEASURED, "Her face is laid out, but there is no screenshot to look at its pixels.")
    spread = _spread(shot, face.frame, screen)
    if spread is None:
        return Check("face", NOT_MEASURED, "Her face is laid out; its pixels couldn't be read (Pillow or the picture).")
    if spread < MIN_FACE_SPREAD:
        return Check("face", FAIL, f"Her face's area is one flat colour (spread {spread:.1f}): she wasn't drawn.")
    return Check("face", PASS, f"Her face is drawn ({face.frame.w:.0f} x {face.frame.h:.0f} pt, spread {spread:.1f}).")


def no_error_banner(screen: Screen) -> Check:
    shown = [e for e in screen.elements if e.identifier in ERROR_IDS and e.on_screen]
    if shown:
        return Check("banner", FAIL, "An error line is on screen: " + ", ".join(sorted({str(e.identifier) for e in shown})) + ".")
    worded = [e for e in screen.elements if e.on_screen and ERROR_WORDS.search(e.label or "")]
    if worded:
        return Check("banner", FAIL, f"{len(worded)} element(s) on screen read like an error (by their words).")
    return Check("banner", PASS, "No error banner.")


def text_fits(screen: Screen) -> Check:
    if not screen.width:
        return Check("text", NOT_MEASURED, "The screen's size wasn't given.")
    texts = [e for e in screen.elements if e.role in TEXT_ROLES and _on_screen(e) and (e.label or e.value)]
    out = [e for e in texts if e.frame and (e.frame.x < -1 or e.frame.x + e.frame.w > screen.width + 1)]
    if out:
        return Check("text", FAIL, f"{len(out)} text element(s) run past the screen's edge.")
    clashes = 0
    plain = [e for e in texts if e.role in PLAIN_TEXT]
    for i, a in enumerate(plain):
        for b in plain[i + 1:]:
            if a.frame and b.frame and _overlap(a.frame, b.frame) > OVERLAP:
                clashes += 1
    if clashes:
        return Check("text", FAIL, f"{clashes} pair(s) of text elements lie on top of each other.")
    return Check("text", PASS, f"{len(texts)} text element(s) inside the screen, none on top of another.")


def _overlap(a: Rect, b: Rect) -> float:
    w = min(a.x + a.w, b.x + b.w) - max(a.x, b.x)
    h = min(a.y + a.h, b.y + b.h) - max(a.y, b.y)
    if w <= 0 or h <= 0:
        return 0.0
    smaller = min(a.area, b.area)
    return (w * h) / smaller if smaller > 0 else 0.0


def screen_checks(screen: Screen, shot: Optional[Path], face: bool = True) -> list[Check]:
    checks = [no_error_banner(screen), text_fits(screen)]
    if face:
        checks.insert(0, face_drawn(screen, shot))
    return checks
