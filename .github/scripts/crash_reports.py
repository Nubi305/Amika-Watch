"""The app's crash reports after a probe (compile.yml), a few lines each, in the job log.

Ways-in round 54 (Compile 49030318585): three probe tests ended on a fresh Home with no sheet and no card, a state no
link makes, as if the app had been started again under the test; xcodebuild's log says nothing of a crash. A crashed
simulator app leaves an .ips report in the runner's ~/Library/Logs/DiagnosticReports. This prints the newest ones for
the app: when, the exception, the reason, and the frames of the thread that crashed (the exception's own backtrace
first, when there is one), each line starting with CRASH- so the log is searched for it.

    python3 crash_reports.py [--dir DIR] [--app NAME] [--since EPOCH] [--newest N] [--frames N]

--since: only reports written after that time (the job's start), so an older run's report on the runner is not read
as this run's. Prints "CRASH-NONE" when there is no report: the run left none, which is said rather than left out.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path


def parse_ips(text: str) -> tuple[dict, dict]:
    """An .ips file: a JSON header line, then the JSON body (both {} when unreadable)."""
    first, _, rest = text.partition("\n")
    try:
        header = json.loads(first)
    except ValueError:
        header = {}
    try:
        body = json.loads(rest) if rest.strip() else {}
    except ValueError:
        body = {}
    return (header if isinstance(header, dict) else {}), (body if isinstance(body, dict) else {})


def frame_line(frame: dict, images: list) -> str:
    index = frame.get("imageIndex")
    image = images[index].get("name", "?") if isinstance(index, int) and 0 <= index < len(images) else "?"
    symbol = frame.get("symbol") or f"+{frame.get('imageOffset', '?')}"
    return f"{image} {symbol}"


def summary(text: str, frames: int = 25) -> list[str]:
    """The report's lines to print, without the CRASH- prefixes' file name."""
    header, body = parse_ips(text)
    if not body:
        return ["unreadable (not an .ips report): " + text.splitlines()[0][:200] if text else "empty"]
    images = body.get("usedImages") or []
    exception = body.get("exception") or {}
    termination = body.get("termination") or {}
    lines = [
        f"when={header.get('timestamp') or body.get('captureTime', '?')} app={header.get('app_name') or body.get('procName', '?')}",
        f"exception={exception.get('type', '?')} signal={exception.get('signal', '?')} codes={exception.get('codes', '?')}",
    ]
    reasons = termination.get("reasons") or []
    if termination:
        lines.append(f"termination={termination.get('indicator', '?')} " + " | ".join(str(r) for r in reasons)[:400])
    info = body.get("asi")
    if isinstance(info, dict):
        for owner, words in info.items():
            for word in words if isinstance(words, list) else [words]:
                lines.append(f"info {owner}: {str(word)[:400]}")
    backtrace = body.get("lastExceptionBacktrace")
    if isinstance(backtrace, list) and backtrace:
        lines.append("exception backtrace:")
        lines += [f"  {i} {frame_line(f, images)}" for i, f in enumerate(backtrace[:frames])]
    threads = body.get("threads") or []
    faulting = body.get("faultingThread")
    if isinstance(faulting, int) and 0 <= faulting < len(threads):
        lines.append(f"thread {faulting} (crashed):")
        lines += [f"  {i} {frame_line(f, images)}" for i, f in enumerate((threads[faulting].get("frames") or [])[:frames])]
    return lines


def reports(folder: Path, app: str, newest: int, since: float = 0) -> list[Path]:
    if not folder.is_dir():
        return []
    found = [p for p in folder.iterdir()
             if p.name.startswith(app + "-") and p.suffix in (".ips", ".crash") and p.stat().st_mtime > since]
    return sorted(found, key=lambda p: p.stat().st_mtime, reverse=True)[:newest]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", default=os.path.expanduser("~/Library/Logs/DiagnosticReports"))
    # The iPhone app's executable is "Amika" (project.yml PRODUCT_NAME): its reports are "Amika-<time>.ips".
    parser.add_argument("--app", default="Amika")
    parser.add_argument("--since", type=float, default=0)
    parser.add_argument("--newest", type=int, default=3)
    parser.add_argument("--frames", type=int, default=25)
    args = parser.parse_args(argv)
    found = reports(Path(args.dir), args.app, args.newest, args.since)
    if not found:
        print(f"CRASH-NONE no {args.app} report in {args.dir} since {args.since:.0f}")
        return 0
    for path in found:
        try:
            text = path.read_text(errors="replace")
        except OSError as error:
            print(f"CRASH-REPORT {path.name} unreadable: {error}")
            continue
        print(f"CRASH-REPORT {path.name}")
        for line in summary(text, args.frames):
            print(f"CRASH- {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
