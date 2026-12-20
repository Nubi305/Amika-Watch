"""The phone the device check drives: an interface, iphone-cli's `iph` behind it, and nothing else (docs/PHONE_EYES.md).

`PhoneDriver` is what tools/device/walk.py needs: launch Amika, read the screen (accessibility elements), tap by
identifier or label, type into the focused field, take a screenshot to a path. `IphDriver` runs `iph` with a fixed
argv and no shell; tests use tools/device/fake.py. Only these iph commands are ever run (ALLOWED), and `doctor` only
as `doctor --no-touch-test`: no script, batch, run, record, syslog, dnd, setup, diagnose, connect, button or key
presses but Return. Doctor's answer is reduced to `Doctor` (check names and verdicts) as it is parsed: it holds the
phone's identifiers, and nothing else of it is kept or printed.

This is the lead's check of their own app on their own phone, run on their Mac after they said yes. It is not her
reach: her tools on the tool host (bridge/hands/iphone.py) never tap or type.
"""
from __future__ import annotations

import json
import subprocess  # nosec B404: a fixed argv, no shell
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional, Protocol, Sequence

ALLOWED = ("read", "launch", "tap", "type", "screenshot", "scroll", "doctor")
DOCTOR_ARGV = ("doctor", "--no-touch-test")
# Required checks doctor reports as skipped because of --no-touch-test (it scrolls Settings otherwise).
SKIPPED_BY_US = frozenset({"touch_input"})
# The words iph passes on from the phone (the lead's lessons on the real phone, 2026-12): the codes the walk acts on.
LOCKED_WORDS = ("unlock the phone", "phone is locked", "device is locked")
CALL_WORDS = ("call is currently in progress",)


@dataclass(frozen=True)
class Rect:
    x: float
    y: float
    w: float
    h: float

    @property
    def area(self) -> float:
        return max(self.w, 0.0) * max(self.h, 0.0)


@dataclass(frozen=True)
class Element:
    role: str
    identifier: Optional[str] = None
    label: Optional[str] = None
    value: Optional[str] = None
    frame: Optional[Rect] = None
    on_screen: bool = True


@dataclass
class Screen:
    width: float
    height: float
    app: Optional[str] = None  # the bundle id in front, when iph gave one
    elements: list[Element] = field(default_factory=list)

    def by_id(self, identifier: str) -> list[Element]:
        return [e for e in self.elements if e.identifier == identifier]

    def first(self, identifier: str) -> Optional[Element]:
        found = self.by_id(identifier)
        return found[0] if found else None

    def text(self, identifier: str) -> Optional[str]:
        e = self.first(identifier)
        if e is None:
            return None
        return e.value if e.value not in (None, "") else e.label


class DriverError(Exception):
    """The phone did not do what was asked, or could not be read. `code` is iph's error code when it gave one, or
    "phone_locked" / "call_in_progress" when the phone said so (the walk stops on those with a plain line)."""

    def __init__(self, message: str, code: str = ""):
        super().__init__(message)
        self.code = code


@dataclass(frozen=True)
class Doctor:
    """What the walk keeps of `iph doctor --no-touch-test`: whether it is ready, and check names with their status.
    No udid, connection, detail or advice text: those are dropped as the answer is parsed."""
    ready: bool
    failing: tuple[str, ...]           # required checks that are not ok, less the one --no-touch-test skips
    statuses: tuple[tuple[str, str], ...]  # (check, status) for every check doctor ran

    @property
    def ok(self) -> bool:
        return not self.failing


def parse_doctor(got: dict) -> Doctor:
    checks = [c for c in got.get("checks") or [] if isinstance(c, dict)]
    statuses = tuple((str(c.get("check", "?")), str(c.get("status", "?"))) for c in checks)
    skipped = {str(c.get("check")) for c in checks if c.get("status") == "skipped" and c.get("check") in SKIPPED_BY_US}
    failing = tuple(str(name) for name in got.get("failing") or [] if str(name) not in skipped)
    return Doctor(ready=got.get("ready") is True, failing=failing, statuses=statuses)


def classify(error: dict, got: dict) -> str:
    """iph's error code, or what the phone's own words say: locked, or a call in progress."""
    words = " ".join(str(error.get(k) or "") for k in ("message", "hint")).lower()
    if got.get("phone_locked") is True or any(w in words for w in LOCKED_WORDS):
        return "phone_locked"
    if any(w in words for w in CALL_WORDS):
        return "call_in_progress"
    return str(error.get("code") or "")


class PhoneDriver(Protocol):
    def launch(self, app: str, restart: bool = True, args: Sequence[str] = ()) -> None: ...
    def read(self) -> Screen: ...
    def tap(self, selector: str) -> None: ...
    def type(self, text: str, submit: bool = False) -> None: ...
    def screenshot(self, path: Path) -> None: ...
    def scroll_to(self, selector: str, max_steps: int = 6) -> None: ...
    def doctor(self) -> Doctor: ...


def parse_screen(got: dict) -> Screen:
    size = got.get("screen") if isinstance(got.get("screen"), dict) else {}
    apps = got.get("apps") if isinstance(got.get("apps"), list) else []
    front = apps[0] if apps and isinstance(apps[0], dict) else {}
    elements = []
    for raw in got.get("elements") or []:
        if not isinstance(raw, dict):
            continue
        f = raw.get("frame")
        frame = None
        if isinstance(f, dict) and all(isinstance(f.get(k), (int, float)) for k in ("x", "y", "w", "h")):
            frame = Rect(float(f["x"]), float(f["y"]), float(f["w"]), float(f["h"]))
        elements.append(Element(role=str(raw.get("role") or ""), identifier=raw.get("identifier"),
                                label=raw.get("label"), value=raw.get("value"), frame=frame,
                                on_screen=raw.get("on_screen", True) is not False))
    return Screen(width=float(size.get("width") or 0), height=float(size.get("height") or 0),
                  app=front.get("bundle_id"), elements=elements)


def run_argv(argv: Sequence[str], timeout: float) -> tuple[int, str, str]:
    try:
        done = subprocess.run(list(argv), capture_output=True, text=True, timeout=timeout, check=False)  # nosec B603
    except FileNotFoundError:
        return 127, "", f"{argv[0]} not found"
    except subprocess.TimeoutExpired:
        return 124, "", f"{argv[0]} timed out"
    return done.returncode, done.stdout or "", done.stderr or ""


class IphDriver:
    """`iph` on the Mac, the one paired phone (no --udid: no identifier passes through here)."""

    def __init__(self, binary: str = "iph", run: Callable[[Sequence[str], float], tuple[int, str, str]] = run_argv):
        self.binary = binary
        self._run = run

    def _iph(self, *argv: str, timeout: float = 60.0, keep_failed: bool = False) -> dict:
        if not argv or argv[0] not in ALLOWED:
            raise ValueError(f"the device check does not run iph {argv[0] if argv else ''}")
        if argv[0] == "doctor" and tuple(argv) != DOCTOR_ARGV:
            raise ValueError("doctor runs only as `doctor --no-touch-test`")
        code, out, err = self._run([self.binary, *argv], timeout)
        if code == 127:
            raise DriverError("iph is not installed on this Mac (docs/PHONE_EYES.md)", "not_installed")
        try:
            got = json.loads(out)
        except ValueError:
            raise DriverError(f"iph {argv[0]} gave no JSON (exit {code})", "no_json") from None
        if not isinstance(got, dict):
            raise DriverError(f"iph {argv[0]} gave no JSON object", "no_json")
        if got.get("ok") is not True and not keep_failed:
            error = got.get("error") if isinstance(got.get("error"), dict) else {}
            code = classify(error, got)
            raise DriverError(f"iph {argv[0]}: {code or 'failed'} ({got.get('outcome', '?')})", code)
        return got

    def launch(self, app: str, restart: bool = True, args: Sequence[str] = ()) -> None:
        argv = ["launch", app] + (["--restart"] if restart else [])
        if args:
            argv += ["--", *args]
        self._iph(*argv)

    def read(self) -> Screen:
        got = self._iph("read", "--full")
        if got.get("outcome") == "pending":
            raise DriverError("the screen reading is still pending", "pending")
        return parse_screen(got)

    def tap(self, selector: str) -> None:
        """An iph selector: `id=homeSend`, `role=tab label="Settings"` (iph matches one element or refuses)."""
        if not selector or selector.startswith("-"):
            raise ValueError("a tap needs a selector")
        self._iph("tap", selector)

    def type(self, text: str, submit: bool = False) -> None:
        if text.startswith("-"):
            raise ValueError("typed text may not start with a dash (it would read as an iph option)")
        self._iph("type", text, *(["--submit"] if submit else []))

    def screenshot(self, path: Path) -> None:
        self._iph("screenshot", "-o", str(path))

    def scroll_to(self, selector: str, max_steps: int = 6) -> None:
        """Scrolls down until `selector` (an iph selector: `id=…`, `label~="…"`) is on screen, at most max_steps."""
        if not selector or selector.startswith("-"):
            raise ValueError("a scroll needs a selector")
        self._iph("scroll", "down", "--until", selector, "--max", str(max_steps))

    def doctor(self) -> Doctor:
        """`iph doctor --no-touch-test`, reduced to `Doctor` at once (its udid and details are never kept)."""
        return parse_doctor(self._iph(*DOCTOR_ARGV, timeout=300.0, keep_failed=True))
