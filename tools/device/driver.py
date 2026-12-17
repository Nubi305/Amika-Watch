"""The phone the device check drives: an interface, iphone-cli's `iph` behind it, and nothing else (docs/PHONE_EYES.md).

`PhoneDriver` is what tools/device/walk.py needs: launch Amika, read the screen (accessibility elements), tap by
identifier or label, type into the focused field, take a screenshot to a path. `IphDriver` runs `iph` with a fixed
argv and no shell; tests use tools/device/fake.py. Only these iph commands are ever run (ALLOWED): no script, batch,
run, record, syslog, dnd, doctor, setup, connect, button or key presses but Return.

This is the lead's check of their own app on their own phone, run on their Mac after they said yes. It is not her
reach: her tools on the tool host (bridge/hands/iphone.py) never tap or type.
"""
from __future__ import annotations

import json
import subprocess  # nosec B404: a fixed argv, no shell
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional, Protocol, Sequence

ALLOWED = ("read", "launch", "tap", "type", "screenshot", "scroll")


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
    """The phone did not do what was asked, or could not be read. `code` is iph's error code when it gave one."""

    def __init__(self, message: str, code: str = ""):
        super().__init__(message)
        self.code = code


class PhoneDriver(Protocol):
    def launch(self, app: str, restart: bool = True, args: Sequence[str] = ()) -> None: ...
    def read(self) -> Screen: ...
    def tap(self, selector: str) -> None: ...
    def type(self, text: str, submit: bool = False) -> None: ...
    def screenshot(self, path: Path) -> None: ...
    def scroll_to(self, identifier: str, max_steps: int = 6) -> None: ...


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

    def _iph(self, *argv: str, timeout: float = 60.0) -> dict:
        if not argv or argv[0] not in ALLOWED:
            raise ValueError(f"the device check does not run iph {argv[0] if argv else ''}")
        code, out, err = self._run([self.binary, *argv], timeout)
        if code == 127:
            raise DriverError("iph is not installed on this Mac (docs/PHONE_EYES.md)", "not_installed")
        try:
            got = json.loads(out)
        except ValueError:
            raise DriverError(f"iph {argv[0]} gave no JSON (exit {code})", "no_json") from None
        if not isinstance(got, dict):
            raise DriverError(f"iph {argv[0]} gave no JSON object", "no_json")
        if got.get("ok") is not True:
            error = got.get("error") if isinstance(got.get("error"), dict) else {}
            raise DriverError(f"iph {argv[0]}: {error.get('code', 'failed')} ({got.get('outcome', '?')})",
                              str(error.get("code", "")))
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

    def scroll_to(self, identifier: str, max_steps: int = 6) -> None:
        self._iph("scroll", "down", "--until", f"id={identifier}", "--max", str(max_steps))
