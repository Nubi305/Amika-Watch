"""Capture on the Mac, only when the person asks, never in the background (docs/MAC_HANDS.md).

- camera_photo    (capture.photo, ask first, always confirmed): one webcam still (`ffmpeg -f avfoundation`), saved
                  to ~/Documents/Amika/Captures, handed to her Look path and shown to the person.
- screen_capture  (capture.screen, ask first, always confirmed): a screenshot (`screencapture -x`), for her vision
                  model to describe; what it shows is untrusted.
- voice_memo_start (capture.audio, ask first, always confirmed): the microphone to an .m4a in ~/Documents/Amika,
                  at most MAX_MEMO_S, with a spoken start line; one at a time.
- voice_memo_stop: stops the memo. It always runs (whatever AGENT.md, the turn's origin or a flag says): stopping a
                  recording is never held back. Delete All stops it too.

She says what the system reported: a file that is not there after the command is not a picture, whatever the exit
code. Each capture stays where the person can see and delete it (the Captures folder), nowhere else. Calls are never
recorded: she offers no call recording, and these tools record only the Mac's own microphone or camera.
"""
from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any, Mapping

from . import PermissionMissing, Result, Tool, ToolContext, ToolError, schema

MAX_MEMO_S = 30 * 60
FFMPEG = ("/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg")


def folder(ctx: ToolContext, *parts: str) -> Path:
    where = Path(ctx.home) / "Documents" / "Amika"
    for part in parts:
        where = where / part
    where.mkdir(parents=True, exist_ok=True)
    return where


def stamp(ctx: ToolContext) -> str:
    now: datetime = ctx.now()
    return now.astimezone().strftime("%Y-%m-%d at %H.%M.%S")


def ffmpeg(ctx: ToolContext) -> str:
    given = ctx.state.get("ffmpeg")
    if given:
        return str(given)
    for path in FFMPEG:
        if Path(path).exists():
            return path
    raise ToolError("I need ffmpeg for the camera and voice memos, and it isn't installed. setup-mac.sh installs it.")


def fresh_path(where: Path, stem: str, suffix: str) -> Path:
    """A name no capture has yet: never overwrites one the person kept."""
    path = where / f"{stem}{suffix}"
    n = 2
    while path.exists():
        path = where / f"{stem} {n}{suffix}"
        n += 1
    return path


def _made(path: Path) -> bool:
    try:
        return path.stat().st_size > 0
    except OSError:
        return False


def photo(args: Mapping, ctx: ToolContext) -> Result:
    out = fresh_path(folder(ctx, "Captures"), f"Photo {stamp(ctx)}", ".jpg")
    ran = ctx.run([ffmpeg(ctx), "-hide_banner", "-loglevel", "error", "-f", "avfoundation", "-framerate", "30",
                   "-video_size", "1280x720", "-i", "0", "-frames:v", "1", "-n", str(out)], timeout=30)
    if not _made(out):
        if "not authorized" in ran.err.lower() or "permission" in ran.err.lower():
            raise PermissionMissing("camera")
        raise ToolError("The camera didn't take a picture; nothing was saved.")
    return Result("I took the picture. It's in your Amika Captures folder.",
                  {"path": str(out), "kind": "photo", "look": True})


def screen(args: Mapping, ctx: ToolContext) -> Result:
    out = fresh_path(folder(ctx, "Captures"), f"Screen {stamp(ctx)}", ".png")
    ran = ctx.run(["/usr/sbin/screencapture", "-x", "-t", "png", str(out)], timeout=30)
    if not _made(out):
        if ran.code != 0 or "not permitted" in ran.err.lower():
            raise PermissionMissing("screen_recording")
        raise ToolError("macOS didn't take the screenshot; nothing was saved.")
    return Result("I took a screenshot. Let me look at it.", {"path": str(out), "kind": "screen", "describe": True},
                  untrusted=True)


def memo_start(args: Mapping, ctx: ToolContext) -> Result:
    running = ctx.state.get("voice_memo")
    if running is not None and running["process"].poll() is None:
        raise ToolError("I'm already recording a voice memo. Say stop recording to end it.")
    out = fresh_path(folder(ctx), f"Voice memo {stamp(ctx)}", ".m4a")
    process = ctx.spawn([ffmpeg(ctx), "-hide_banner", "-loglevel", "error", "-f", "avfoundation", "-i", ":0",
                         "-t", str(MAX_MEMO_S), "-c:a", "aac", "-n", str(out)])
    if process.poll() not in (None, 0):
        raise PermissionMissing("microphone")
    ctx.state["voice_memo"] = {"process": process, "path": out}
    return Result("Recording now. Say stop recording when you're done.", {"path": str(out), "recording": True})


def stop_memo(ctx: ToolContext) -> Any:
    running = ctx.state.pop("voice_memo", None)
    if running is None:
        return None
    process = running["process"]
    if process.poll() is None:
        try:
            process.stdin.write(b"q")  # ffmpeg's own clean stop: the file is finished, not cut
            process.stdin.flush()
            process.stdin.close()
        except (OSError, ValueError, AttributeError):
            pass
        try:
            process.wait(timeout=5)
        except Exception:  # noqa: BLE001 - a recorder that won't stop is ended
            process.kill()
    return running["path"]


def memo_stop(args: Mapping, ctx: ToolContext) -> Result:
    path = stop_memo(ctx)
    if path is None:
        return Result("I wasn't recording anything.", {"recording": False})
    if not _made(Path(path)):
        raise ToolError("I stopped, but the memo didn't save; macOS may not have let me use the microphone.")
    return Result("Stopped recording. The memo is in your Amika folder in Documents.",
                  {"path": str(path), "recording": False})


TOOLS = (
    Tool("camera_photo", "capture.photo", "Take one picture with the Mac's camera.", photo, schema({}),
         kind="capture", confirm=True, title="Take a picture", permission="camera",
         ask_line=lambda a: "Take a picture with the Mac's camera now? Say yes and I will."),
    Tool("screen_capture", "capture.screen", "Take a screenshot of the Mac's screen and describe it.", screen,
         schema({}), kind="capture", confirm=True, title="Look at your screen", permission="screen_recording",
         ask_line=lambda a: "Take a screenshot to see what's on your screen? Say yes and I will."),
    Tool("voice_memo_start", "capture.audio", "Record a voice memo with the Mac's microphone.", memo_start,
         schema({}), kind="capture", confirm=True, title="Record a voice memo", permission="microphone",
         ask_line=lambda a: "Start recording a voice memo? Say yes and I will."),
    Tool("voice_memo_stop", "capture.audio", "Stop the voice memo.", memo_stop, schema({}), kind="act",
         stops=True, title="Stop recording"),
)
