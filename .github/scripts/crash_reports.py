"""The app's crash reports after a probe (compile.yml), a few lines each, in the job log.

Ways-in round 54 (Compile 49030318585): three probe tests ended on a fresh Home with no sheet and no card, a state no
link makes, as if the app had been started again under the test; xcodebuild's log says nothing of a crash. A crashed
simulator app leaves an .ips report in the runner's ~/Library/Logs/DiagnosticReports. This prints the newest ones for
the app: when, the exception, the reason, and the frames of the thread that crashed (the exception's own backtrace
first, when there is one), each line starting with CRASH- so the log is searched for it.

    python3 crash_reports.py [--dir DIR] [--app NAME] [--bundle ID] [--dsym DSYM ...] [--prefix P] [--since EPOCH]
                             [--newest N] [--frames N]

--since: only reports written after that time (the job's start), so an older run's report on the runner is not read
as this run's. Prints "CRASH-NONE" when there is no report: the run left none, which is said rather than left out.

--app: the start of the report's file name, which is the process name: the iPhone and Watch apps' executable is
"Amika" (PRODUCT_NAME), so the default "Amika" reads both, and an older "AmikaPhone" report too. --bundle keeps only
the reports whose header names that bundle id: the iPhone's and the Watch's apps are both Amika.app, and only the
bundle id tells them apart (crash-storm, F-crash-27800).

--dsym (crash-storm): the build's own dSYMs. A frame in an image whose UUID is one of theirs is symbolicated with
`atos` (function, file and line), so a Release report names the code; a dSYM of the other app has another UUID and is
never used for this one. --prefix changes the "CRASH-" start of each line (crash-storm prints STORM-CRASH-).
--count prints only how many reports there are (storm_turns.sh: did the app crash, or did the test stop?).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable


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


def norm_uuid(value: object) -> str:
    return re.sub(r"[^0-9A-F]", "", str(value).upper())


# (dwarf file, load address, addresses) -> one line of atos output per address
Symbolizer = Callable[[str, int, list[int]], list[str]]


def atos(dwarf: str, load: int, addresses: list[int]) -> list[str]:
    out = subprocess.run(["xcrun", "atos", "-o", dwarf, "-l", hex(load)] + [hex(a) for a in addresses],
                         capture_output=True, text=True, timeout=120, check=False).stdout
    return out.splitlines()


def dsym_uuids(dsym: str) -> dict[str, str]:
    """UUID -> DWARF file, for each architecture in a dSYM (`dwarfdump --uuid`)."""
    try:
        out = subprocess.run(["xcrun", "dwarfdump", "--uuid", dsym], capture_output=True, text=True, timeout=60,
                             check=False).stdout
    except (OSError, subprocess.SubprocessError):
        return {}
    found = {}
    for line in out.splitlines():
        match = re.match(r"UUID: ([0-9A-Fa-f-]+) \(\S+\) (.+)$", line.strip())
        if match:
            found[norm_uuid(match.group(1))] = match.group(2)
    return found


def symbolicate(body: dict, dwarfs: dict[str, str], symbolizer: Symbolizer = atos) -> dict[tuple[int, int], str]:
    """(image index, image offset) -> "function (file:line)" for the frames of images a dSYM matches."""
    images = body.get("usedImages") or []
    wanted: dict[int, set[int]] = {}
    frames = list(body.get("lastExceptionBacktrace") or [])
    for thread in body.get("threads") or []:
        frames += thread.get("frames") or []
    for frame in frames:
        index, offset = frame.get("imageIndex"), frame.get("imageOffset")
        if isinstance(index, int) and 0 <= index < len(images) and isinstance(offset, int) \
                and norm_uuid(images[index].get("uuid", "")) in dwarfs:
            wanted.setdefault(index, set()).add(offset)
    names: dict[tuple[int, int], str] = {}
    for index, offsets in wanted.items():
        image = images[index]
        base = image.get("base") if isinstance(image.get("base"), int) else 0
        ordered = sorted(offsets)
        try:
            lines = symbolizer(dwarfs[norm_uuid(image["uuid"])], base, [base + o for o in ordered])
        except (OSError, subprocess.SubprocessError):
            continue
        for offset, line in zip(ordered, lines):
            if line.strip() and not line.strip().startswith("0x"):
                names[(index, offset)] = line.strip()
    return names


def frame_line(frame: dict, images: list, names: dict[tuple[int, int], str] | None = None) -> str:
    index = frame.get("imageIndex")
    image = images[index].get("name", "?") if isinstance(index, int) and 0 <= index < len(images) else "?"
    named = (names or {}).get((index, frame.get("imageOffset")))
    symbol = named or frame.get("symbol") or f"+{frame.get('imageOffset', '?')}"
    return f"{image} {symbol}"


def bundle_of(text: str) -> str:
    header, body = parse_ips(text)
    return str(header.get("bundleID") or (body.get("bundleInfo") or {}).get("CFBundleIdentifier") or "")


def summary(text: str, frames: int = 25, dwarfs: dict[str, str] | None = None,
            symbolizer: Symbolizer = atos, others: str = "") -> list[str]:
    """The report's lines to print, without the CRASH- prefixes' file name."""
    header, body = parse_ips(text)
    if not body:
        return ["unreadable (not an .ips report): " + text.splitlines()[0][:200] if text else "empty"]
    images = body.get("usedImages") or []
    names = symbolicate(body, dwarfs, symbolizer) if dwarfs else {}
    exception = body.get("exception") or {}
    termination = body.get("termination") or {}
    lines = [
        f"when={header.get('timestamp') or body.get('captureTime', '?')} app={header.get('app_name') or body.get('procName', '?')}"
        + (f" bundle={header['bundleID']}" if header.get("bundleID") else ""),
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
        lines += [f"  {i} {frame_line(f, images, names)}" for i, f in enumerate(backtrace[:frames])]
    threads = body.get("threads") or []
    faulting = body.get("faultingThread")
    if isinstance(faulting, int) and 0 <= faulting < len(threads):
        lines.append(f"thread {faulting} (crashed):")
        lines += [f"  {i} {frame_line(f, images, names)}" for i, f in enumerate((threads[faulting].get("frames") or [])[:frames])]
    if others:  # what the rest of the app was doing with it: every other thread with such a frame
        shown = 0
        for n, thread in enumerate(threads):
            said = [frame_line(f, images, names) for f in thread.get("frames") or []]
            if n == faulting or not any(others.lower() in s.lower() for s in said):
                continue
            shown += 1
            lines.append(f"thread {n}, also in {others} (queue {thread.get('queue') or 'none'}):")
            lines += [f"  {i} {s}" for i, s in enumerate(said[:frames])]
        lines.append(f"{shown} other thread(s) of {len(threads)} had a frame with '{others}' in it")
    if names:
        lines.append(f"symbolicated {len(names)} frame(s) with the build's dSYM")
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
    parser.add_argument("--bundle", default="")
    parser.add_argument("--dsym", action="append", default=[])
    parser.add_argument("--prefix", default="CRASH-")
    parser.add_argument("--count", action="store_true", help="print only how many reports there are")
    parser.add_argument("--since", type=float, default=0)
    parser.add_argument("--newest", type=int, default=3)
    parser.add_argument("--frames", type=int, default=25)
    parser.add_argument("--others", default="", help="print each other thread with a frame that holds this word too")
    args = parser.parse_args(argv)
    p = args.prefix
    found = reports(Path(args.dir), args.app, 10_000, args.since)
    texts = []
    for path in found:
        try:
            text = path.read_text(errors="replace")
        except OSError as error:
            print(f"{p}REPORT {path.name} unreadable: {error}")
            continue
        if args.bundle and bundle_of(text) != args.bundle:
            continue
        texts.append((path, text))
    if args.count:
        print(len(texts))
        return 0
    texts = texts[:args.newest]
    if not texts:
        what = args.app + (f" ({args.bundle})" if args.bundle else "")
        print(f"{p}NONE no {what} report in {args.dir} since {args.since:.0f}")
        return 0
    dwarfs: dict[str, str] = {}
    for dsym in args.dsym:
        dwarfs.update(dsym_uuids(dsym))
    for path, text in texts:
        print(f"{p}REPORT {path.name}")
        for line in summary(text, args.frames, dwarfs, others=args.others):
            print(f"{p} {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
