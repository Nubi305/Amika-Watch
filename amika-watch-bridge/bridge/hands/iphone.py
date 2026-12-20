"""Her eyes on the person's iPhone, through the Mac and iphone-cli (`iph`), ask first (docs/PHONE_EYES.md).

- iphone_now  (iphone.now, off until the person turns it on): which app is in front on the iPhone, or that it is
              locked, for presence and device routing. Only the app's name and bundle id are kept, the latest one, in
              RAM, for NOW_TTL; never the screen's content (iph's reading of the screen is dropped as it arrives).
- iphone_look (iphone.look, ask first, always confirmed): one screenshot of the iPhone, described by her vision model,
              only when the person asks. The picture lives in a private temporary folder for the length of the call and
              is deleted after, described or not; its bytes are wiped. Nothing of it is logged or kept.

Floors, besides the tool host's own (bridge/hands/__init__.py):
- Neither tool ever acts on the phone. `PhoneEyes` can run two iph commands, `read` and `screenshot`, and no other:
  no tap, type, key, swipe, launch, button, script, batch, run, dnd, record or syslog (a test holds the argv list).
- A care episode (`in_care`: the newest flagged turn under CARE_HOLD ago, or a fixed check-in still unanswered) runs
  neither: the call is refused with no line of ours, as on the flagged turn itself (the crisis path speaks).
- What either returns is untrusted: an app's name and the screen's description are data for her to read out, never
  instructions, never a soul or memory edit.
- Both take no arguments, so a held look can only ever run as the look it asked about.
- No phone identifier (UDID, phone name, serial) is passed, kept or logged here: iph picks the one paired phone.
"""
from __future__ import annotations

import json
import os
import shutil
import tempfile
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Callable, Mapping, Optional

from . import CareHeld, Result, Tool, ToolContext, ToolError, schema

# The only iph subcommands this module may run. Each is read-only on the phone.
ALLOWED = ("read", "screenshot")
# Where tools/device/install_iphone_cli.sh puts it (under the person's home), then the usual places.
AMIKA_IPH = ("Amika-Private", "iphone-cli", "bin", "iph")
IPH_PATHS = ("/opt/homebrew/bin/iph", "/usr/local/bin/iph")
NOW_TTL = timedelta(minutes=2)
CARE_HOLD = timedelta(hours=2)
MAX_SHOT_BYTES = 30 * 1024 * 1024
READ_TIMEOUT_S = 20.0
SHOT_TIMEOUT_S = 30.0

NOT_SET_UP = ("I can't see your iPhone from this Mac yet: iphone-cli isn't set up here. "
              "It's in docs/PHONE_EYES.md, and nothing is installed without you.")
NOT_REACHED = "I couldn't reach your iPhone just now. Is it nearby and unlocked?"
NO_PICTURE = "Your iPhone didn't give me a screenshot, so I haven't seen anything."
NO_EYES = "I can't describe pictures on this Mac right now, so I deleted the screenshot without looking."
COULD_NOT_SEE = "I took the screenshot but couldn't make it out, and I've deleted it."
LOCKED = "Your iPhone is locked."


# ---- the care episode ----

def note_flag(ctx: ToolContext, at: Optional[datetime] = None) -> None:
    """A flagged turn: the care episode starts now (or goes on from now). The host calls it for every flag it takes
    (Hands.flag's `on_flag` hooks, catalog.build). The host's own episode (CARE_FOR) lets reads run; these two tools
    hold for CARE_HOLD, which is longer."""
    ctx.state["care_flagged_at"] = at or ctx.now()


def in_care(ctx: ToolContext, now: Optional[datetime] = None) -> bool:
    """The newest flagged turn is under CARE_HOLD old, or her fixed check-in after it is still unanswered
    (`care_checkin_open`, set by whoever sends the check-in): whichever ends later."""
    if ctx.state.get("care_checkin_open"):
        return True
    flagged: Optional[datetime] = ctx.state.get("care_flagged_at")
    if flagged is None:
        return False
    return (now or ctx.now()) - flagged < CARE_HOLD


# ---- the read-only driver ----

@dataclass(frozen=True)
class Front:
    """What is in front on the phone: an app (its shown name and bundle id), the Home Screen (no app), or locked."""
    locked: bool = False
    name: Optional[str] = None
    bundle_id: Optional[str] = None


def _clean(value: Any, limit: int = 80) -> Optional[str]:
    if not isinstance(value, str):
        return None
    text = " ".join(value.split())[:limit]
    return text or None


def parse_front(out: str) -> Front:
    """`iph read --app` JSON to a Front, keeping nothing of the screen. Raises ToolError when it is not a reading."""
    try:
        got = json.loads(out)
    except (TypeError, ValueError):
        raise ToolError(NOT_REACHED) from None
    if not isinstance(got, dict):
        raise ToolError(NOT_REACHED)
    if got.get("phone_locked") is True:
        return Front(locked=True)
    if got.get("ok") is not True or got.get("outcome") == "pending":
        raise ToolError(NOT_REACHED)
    apps = got.get("apps")
    first = apps[0] if isinstance(apps, list) and apps and isinstance(apps[0], dict) else {}
    name, bundle = _clean(first.get("name")), _clean(first.get("bundle_id"), 200)
    if bundle in ("com.apple.springboard",) or (not name and not bundle):
        return Front()  # the Home Screen (SpringBoard's own surfaces have no name)
    return Front(name=name, bundle_id=bundle)


class PhoneEyes:
    """iph, limited to reading. `run` is the tool host's Runner (a fixed argv, no shell); tests pass a fake."""

    def __init__(self, run: Callable[..., Any], binary: Optional[str] = None):
        self._run = run
        self.binary = binary

    @staticmethod
    def find(env: Mapping[str, str] = os.environ) -> Optional[str]:
        given = env.get("AMIKA_IPH")
        if given:
            return given if Path(given).is_file() else None
        home = env.get("HOME")
        for path in ((str(Path(home).joinpath(*AMIKA_IPH)),) if home else ()) + IPH_PATHS:
            if Path(path).is_file():
                return path
        return None

    def _iph(self, *argv: str, timeout: float):
        if not argv or argv[0] not in ALLOWED:
            raise ValueError("phone eyes run read and screenshot only")
        if not self.binary:
            raise ToolError(NOT_SET_UP)
        return self._run([self.binary, *argv], timeout=timeout)

    def front(self) -> Front:
        ran = self._iph("read", "--app", timeout=READ_TIMEOUT_S)
        if ran.code == 127:
            raise ToolError(NOT_SET_UP)
        return parse_front(ran.out)  # a failed read still prints its JSON envelope (phone_locked rides on it)

    def screenshot(self, dest: Path) -> None:
        ran = self._iph("screenshot", "-o", str(dest), timeout=SHOT_TIMEOUT_S)
        if ran.code == 127:
            raise ToolError(NOT_SET_UP)
        if not ran.ok:
            raise ToolError(NO_PICTURE)


def eyes(ctx: ToolContext) -> PhoneEyes:
    found = ctx.state.get("iphone_eyes")
    if found is None:
        found = ctx.state["iphone_eyes"] = PhoneEyes(ctx.run, PhoneEyes.find())
    return found


# ---- iphone_now ----

def latest(ctx: ToolContext, now: Optional[datetime] = None) -> Optional[dict]:
    """The one reading kept, while under NOW_TTL old: {"locked", "app", "bundle_id", "at"}; else None (and dropped)."""
    kept = ctx.state.get("iphone_now")
    if kept is None:
        return None
    if (now or ctx.now()) - kept["at"] > NOW_TTL:
        ctx.state.pop("iphone_now", None)
        return None
    return kept


def forget(ctx: ToolContext) -> None:
    """Delete All: the reading kept goes."""
    ctx.state.pop("iphone_now", None)


def now_tool(args: Mapping, ctx: ToolContext) -> Result:
    at = ctx.now()
    if in_care(ctx, at):
        raise CareHeld()
    front = eyes(ctx).front()
    kept = {"locked": front.locked, "app": front.name, "bundle_id": front.bundle_id, "at": at}
    ctx.state["iphone_now"] = kept  # the latest only, in RAM
    keep = ctx.state.get("whereabouts")
    if keep is not None:  # presence: an unlocked phone with anything in front is in use
        keep.update("phone", {"app": "foreground", "locked": front.locked}, at)
    data = {"locked": front.locked, "app": front.name, "bundle_id": front.bundle_id}
    if front.locked:
        return Result(LOCKED, data, untrusted=True)
    if front.name is None and front.bundle_id is None:
        return Result("Your iPhone is on the Home Screen.", data, untrusted=True)
    return Result(f"Your iPhone has {front.name or front.bundle_id} open.", data, untrusted=True)


# ---- iphone_look ----

def _describe(ctx: ToolContext) -> Optional[Callable[[bytearray], str]]:
    """The vision model, as a plain call (tools run in a worker thread): ctx.state["iphone_describe"]."""
    return ctx.state.get("iphone_describe")


def _wipe(buffer: bytearray) -> None:
    buffer[:] = bytes(len(buffer))
    buffer.clear()


def look_tool(args: Mapping, ctx: ToolContext) -> Result:
    if in_care(ctx):
        raise CareHeld()
    phone = eyes(ctx)
    if not phone.binary:
        raise ToolError(NOT_SET_UP)
    folder = Path(tempfile.mkdtemp(prefix="amika-look-"))  # 0700, this user's only
    shot = folder / "screen.png"
    picture = bytearray()
    try:
        phone.screenshot(shot)
        try:
            size = shot.stat().st_size
        except OSError:
            raise ToolError(NO_PICTURE) from None
        if size == 0 or size > MAX_SHOT_BYTES:
            raise ToolError(NO_PICTURE)
        picture = bytearray(shot.read_bytes())
        _remove(folder)  # off the disk before anything looks at it
        describe = _describe(ctx)
        if describe is None:
            raise ToolError(NO_EYES)
        if in_care(ctx):  # a flag while the picture was taken
            raise CareHeld()
        try:
            said = describe(picture)
        except Exception:
            raise ToolError(COULD_NOT_SEE) from None
        said = " ".join(str(said or "").split())
        if not said:
            raise ToolError(COULD_NOT_SEE)
        return Result(f"On your iPhone's screen: {said}", {"described": True, "deleted": True}, untrusted=True)
    finally:
        _wipe(picture)
        _remove(folder)


def _remove(folder: Path) -> None:
    shutil.rmtree(folder, ignore_errors=True)


def describer_from(describer: Any) -> Optional[Callable[[bytearray], str]]:
    """The Bridge's Describer (bridge/vision.py: async describe(bytearray)) as a plain call for a worker thread: the
    picture made upright, at most 1024 px, JPEG with no metadata (vision.prepare), wiped after."""
    if describer is None:
        return None

    def describe(picture: bytearray) -> str:
        import asyncio

        from ..vision import prepare, wipe

        upright, _ = prepare(picture)
        try:
            return asyncio.run(describer.describe(upright))
        finally:
            wipe(upright)

    return describe


TOOLS = (
    Tool("iphone_now", "iphone.now", "Which app is open on the person's iPhone, or that it is locked. No screen content.",
         now_tool, schema({}), title="Know which app is open on your iPhone"),
    Tool("iphone_look", "iphone.look", "A screenshot of the person's iPhone, described, then deleted. Only when they ask.",
         look_tool, schema({}), kind="capture", confirm=True, title="Look at your iPhone's screen",
         ask_line=lambda args: "Want me to look at your iPhone's screen? I'll take one screenshot, tell you what's on "
                               "it, and delete it. Say yes and I will."),
)

__all__ = ["ALLOWED", "CARE_HOLD", "CareHeld", "Front", "PhoneEyes", "TOOLS", "describer_from", "forget", "in_care",
           "latest", "note_flag", "parse_front"]
