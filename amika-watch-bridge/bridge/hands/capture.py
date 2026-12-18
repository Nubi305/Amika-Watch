"""Capture on the Mac, only when the person asks, never in the background (docs/MAC_HANDS.md).

- camera_photo    (capture.photo, ask first, always confirmed): one webcam still (`ffmpeg -f avfoundation`), saved
                  to the Captures folder, handed to her Look path and shown to the person.
- screen_capture  (capture.screen, ask first, always confirmed): a screenshot (`screencapture -x`) taken only to be
                  described: its bytes go to her vision model in the result, and the file is deleted at once. What it
                  shows is untrusted.
- voice_memo_start (capture.audio, ask first, always confirmed): the microphone to an .m4a in the Captures folder,
                  stopped by itself after MAX_MEMO_S; she says "recording" only once ffmpeg is still running after
                  MEMO_SETTLE_S, and says when it will stop by itself. One at a time.
- voice_memo_stop: stops the memo. It always runs (whatever AGENT.md, the turn's origin or a flag says): stopping a
                  recording is never held back. Delete All stops it too.

The Captures folder is ~/Library/Application Support/Amika/Captures: outside Documents and Desktop, which iCloud can
sync. Captures older than KEEP_DAYS are deleted at the next capture, and Delete All deletes them all (`forget`).
She says what the system reported: a file that is not there after the command is not a picture, whatever the exit
code. Calls are never recorded: she offers no call recording, and these tools record only the Mac's own microphone
or camera.
"""
from __future__ import annotations

import base64
import shutil
import time
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Mapping

from . import PermissionMissing, Result, Tool, ToolContext, ToolError, schema

MAX_MEMO_S = 30 * 60
MEMO_SETTLE_S = 0.5
KEEP_DAYS = 30
FFMPEG = ("/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg")
DENIED = ("not authorized", "not permitted", "permission", "denied")


def captures(ctx: ToolContext) -> Path:
    return Path(ctx.home) / "Library" / "Application Support" / "Amika" / "Captures"


def folder(ctx: ToolContext) -> Path:
    where = captures(ctx)
    where.mkdir(parents=True, exist_ok=True)
    prune(ctx, where)
    return where


def prune(ctx: ToolContext, where: Path) -> None:
    """Captures older than KEEP_DAYS go: the folder never keeps more than a month."""
    cutoff = ctx.now().timestamp() - timedelta(days=KEEP_DAYS).total_seconds()
    for item in where.iterdir():
        try:
            if item.is_file() and item.stat().st_mtime < cutoff:
                item.unlink()
        except OSError:
            continue


def forget(ctx: ToolContext) -> None:
    """Delete All: every capture deleted (a memo still recording is stopped first, by stop_memo's own hook)."""
    stop_memo(ctx)
    try:
        shutil.rmtree(captures(ctx))
    except FileNotFoundError:
        pass  # nothing captured: nothing to delete (any other error is Delete All's to report)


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


def _denied(err: str) -> bool:
    return any(word in err.lower() for word in DENIED)


def photo(args: Mapping, ctx: ToolContext) -> Result:
    out = fresh_path(folder(ctx), f"Photo {stamp(ctx)}", ".jpg")
    ran = ctx.run([ffmpeg(ctx), "-hide_banner", "-loglevel", "error", "-f", "avfoundation", "-framerate", "30",
                   "-video_size", "1280x720", "-i", "0", "-frames:v", "1", "-n", str(out)], timeout=30)
    if not _made(out):
        if _denied(ran.err):
            raise PermissionMissing("camera")
        raise ToolError("The camera didn't take a picture; nothing was saved.")
    return Result("I took the picture. It's in your Amika Captures folder.",
                  {"path": str(out), "kind": "photo", "look": True})


def screen(args: Mapping, ctx: ToolContext) -> Result:
    out = fresh_path(folder(ctx), f"Screen {stamp(ctx)}", ".png")
    try:
        ran = ctx.run(["/usr/sbin/screencapture", "-x", "-t", "png", str(out)], timeout=30)
        if not _made(out):
            if _denied(ran.err) or "could not create image" in ran.err.lower():
                raise PermissionMissing("screen_recording")
            raise ToolError("macOS didn't take the screenshot; nothing was saved.")
        image = out.read_bytes()
    finally:
        out.unlink(missing_ok=True)  # taken only to be described: never kept
    return Result("I took a screenshot. Let me look at it.",
                  {"kind": "screen", "describe": True, "png_base64": base64.b64encode(image).decode("ascii")},
                  untrusted=True)


def memo_start(args: Mapping, ctx: ToolContext) -> Result:
    running = ctx.state.get("voice_memo")
    if running is not None and running["process"].poll() is None:
        raise ToolError("I'm already recording a voice memo. Say stop recording to end it.")
    out = fresh_path(folder(ctx), f"Voice memo {stamp(ctx)}", ".m4a")
    process = ctx.spawn([ffmpeg(ctx), "-hide_banner", "-loglevel", "error", "-f", "avfoundation", "-i", ":0",
                         "-t", str(MAX_MEMO_S), "-c:a", "aac", "-n", str(out)])
    settle = float(ctx.state.get("memo_settle_s", MEMO_SETTLE_S))
    if settle > 0:
        time.sleep(settle)  # ffmpeg that can't open the microphone exits within this
    if process.poll() is not None:
        out.unlink(missing_ok=True)
        raise PermissionMissing("microphone")
    ctx.state["voice_memo"] = {"process": process, "path": out}
    minutes = MAX_MEMO_S // 60
    return Result(f"Recording now. It stops by itself after {minutes} minutes, or say stop recording.",
                  {"path": str(out), "recording": True, "max_s": MAX_MEMO_S})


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
    return Result("Stopped recording. The memo is in your Amika Captures folder.",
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
         ask_line=lambda a: "Start recording a voice memo? It stops by itself after 30 minutes. Say yes and I will."),
    Tool("voice_memo_stop", "capture.audio", "Stop the voice memo.", memo_stop, schema({}), kind="act",
         stops=True, title="Stop recording"),
)
