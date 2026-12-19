#!/usr/bin/env python3
"""Amika's crash reports and log lines from his iPhone (and, through it, his Watch) into a folder on his Mac.

Uses pymobiledevice3 (the tool resideload.sh already installs with) over the USB cable or the Wi-Fi pairing it uses.
Only reads from the devices; nothing is uploaded anywhere: the files land in a folder on this Mac and stay there.

    tools/device_logs.py crashes [--out ~/AmikaLogs] [--udid UDID] [--prefix com.yourname] [--erase]
        Pulls Amika's crash reports (.ips) from the iPhone. The Watch's reach the iPhone when it syncs (they sit in
        the iPhone's crash folder under a ProxiedDevice-... folder, which Xcode's Devices window also reads) and come
        along. Saved as <out>/crashes/<YYYY-MM-DD>/<iphone|watch>-<report name>; a report already there is skipped.
        --erase removes each pulled report from the iPhone (off by default).
    tools/device_logs.py follow [--out ~/AmikaLogs] [--udid UDID] [--prefix com.yourname]
        Follows the iPhone's live log, keeps only Amika's lines (her processes Amika, AmikaWidgets, AmikaComplication,
        or her bundle ids in the line's subsystem label), prints them and appends them to
        <out>/logs/amika-<YYYY-MM-DD>.log (a new file each day). Ctrl+C stops. The Watch's live log does not come
        through the iPhone this way: use Console.app on the Mac for it.

Her bundle ids come from --prefix, else AMIKA_BUNDLE_PREFIX, else Config/Base.xcconfig (as resideload.sh does).
Standard library only. Tested with a fake pymobiledevice3 (amika-watch-bridge/tests/test_device_logs.py); never run
against the user's devices here (not measured).
"""
from __future__ import annotations

import argparse
import datetime as dt
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# The executables' names (project.yml PRODUCT_NAME): the iPhone app and the Watch app are both "Amika".
PROCESSES = ("Amika", "AmikaComplication", "AmikaWidgets", "AmikaShare")
# Crash report names start with the process name: "Amika-2026-12-04-101010.ips", "AmikaWidgets-...".
REPORT_NAME = re.compile(r"^(?:%s)[-_.]" % "|".join(PROCESSES))
REPORT_DATE = re.compile(r"(\d{4})-(\d{2})-(\d{2})-\d{6}")
# A rendered pymobiledevice3 syslog line: "<date> <time> <process>{<image>}[<pid>] <LEVEL>: <message> [sub][cat]".
LOG_PROCESS = re.compile(r"^\S+ \S+ (?:%s)\{" % "|".join(PROCESSES))
ANSI = re.compile(r"\x1b\[[0-9;]*m")
# The only pymobiledevice3 commands this tool runs: all of them read from the device (or move its own pending
# reports into its crash folder). Tests check every call against this list.
ALLOWED = (("crash", "flush"), ("crash", "pull"), ("syslog", "live"))


def bundle_prefix(given: str | None) -> str:
    prefix = given or os.environ.get("AMIKA_BUNDLE_PREFIX", "")
    if not prefix:
        config = ROOT / "Config" / "Base.xcconfig"
        if config.exists():
            for line in config.read_text().splitlines():
                m = re.match(r"\s*AMIKA_BUNDLE_PREFIX\s*=\s*(\S+)", line)
                if m:
                    prefix = m.group(1)
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.-]*", prefix or ""):
        raise SystemExit("Set --prefix (or AMIKA_BUNDLE_PREFIX) to the prefix Amika was installed with, e.g. com.yourname")
    return prefix


def bundle_ids(prefix: str) -> list[str]:
    """Her bundle ids (project.yml): the iPhone app, the Watch app, its complication, the iPhone widgets, the share sheet."""
    base = f"{prefix}.amikawatch"
    return [base, f"{base}.watchkitapp", f"{base}.watchkitapp.faces", f"{base}.widgets", f"{base}.share"]


def pmd_command() -> list[str]:
    """pymobiledevice3 as resideload.sh finds it: on PATH, else where `pip install --user` puts it, else the module."""
    found = shutil.which("pymobiledevice3")
    if found:
        return [found]
    for candidate in sorted(glob.glob(os.path.expanduser("~/Library/Python/*/bin/pymobiledevice3"))):
        if os.access(candidate, os.X_OK):
            return [candidate]
    return [sys.executable, "-m", "pymobiledevice3"]


def check_allowed(args: list[str]) -> None:
    if tuple(args[:2]) not in ALLOWED:
        raise RuntimeError(f"device_logs runs only {ALLOWED}, not {args[:2]}")


def run_pmd(args: list[str], udid: str | None) -> subprocess.CompletedProcess:
    check_allowed(args)
    extra = ["--udid", udid] if udid else []
    return subprocess.run(pmd_command() + args + extra, capture_output=True, text=True)


def report_header(path: Path) -> dict:
    """An .ips report's first line is a JSON header (bundleID, app_name, timestamp); {} when it is not."""
    try:
        with path.open(encoding="utf-8", errors="replace") as f:
            first = f.readline()
        header = json.loads(first)
        return header if isinstance(header, dict) else {}
    except (OSError, ValueError):
        return {}


def is_hers(path: Path, ids: list[str]) -> bool:
    """Named like her processes, and, when the header names a bundle id, one of hers."""
    if not REPORT_NAME.match(path.name):
        return False
    bundle = report_header(path).get("bundleID")
    return bundle is None or bundle in ids


def report_day(path: Path) -> str:
    m = REPORT_DATE.search(path.name)
    if m:
        return f"{m.group(1)}-{m.group(2)}-{m.group(3)}"
    return dt.datetime.fromtimestamp(path.stat().st_mtime).strftime("%Y-%m-%d")


def which_device(relative: Path) -> str:
    """The iPhone keeps a paired Watch's reports in a ProxiedDevice-... folder of its crash folder."""
    return "watch" if any(part.startswith("ProxiedDevice") for part in relative.parts[:-1]) else "iphone"


def pull_crashes(out: Path, udid: str | None, prefix: str, erase: bool = False) -> list[Path]:
    ids = bundle_ids(prefix)
    run_pmd(["crash", "flush"], udid)  # pending reports into the crash folder; harmless when it fails
    saved: list[Path] = []
    with tempfile.TemporaryDirectory(prefix="amika-crash-") as staging:
        args = ["crash", "pull", staging, "--match", REPORT_NAME.pattern] + (["--erase"] if erase else [])
        result = run_pmd(args, udid)
        if result.returncode != 0:
            raise SystemExit(f"pymobiledevice3 crash pull failed ({result.returncode}): {result.stderr.strip()[-400:]}\n"
                             "Is the iPhone plugged in (or paired over Wi-Fi), unlocked and trusting this Mac?")
        stage = Path(staging)
        for path in sorted(p for p in stage.rglob("*") if p.is_file()):
            if not is_hers(path, ids):
                continue
            target = out / "crashes" / report_day(path) / f"{which_device(path.relative_to(stage))}-{path.name}"
            if target.exists():
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)
            saved.append(target)
    return saved


def is_her_line(line: str, ids: list[str]) -> bool:
    return bool(LOG_PROCESS.match(line)) or any(f"[{bundle}]" in line for bundle in ids)


def log_path(out: Path, now: dt.datetime) -> Path:
    return out / "logs" / f"amika-{now.strftime('%Y-%m-%d')}.log"


def follow_lines(lines, out: Path, ids: list[str], now=dt.datetime.now, echo=print) -> int:
    """Keeps her lines from `lines`, appending each to the day's file. Returns how many were kept."""
    kept = 0
    for raw in lines:
        line = ANSI.sub("", raw).rstrip("\n")
        if not is_her_line(line, ids):
            continue
        path = log_path(out, now())
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a", encoding="utf-8") as f:
            f.write(line + "\n")
        echo(line)
        kept += 1
    return kept


def follow(out: Path, udid: str | None, prefix: str) -> int:
    ids = bundle_ids(prefix)
    args = ["syslog", "live", "--label"]
    for name in PROCESSES:
        args += ["--regex", r"(^|\s)%s\{" % name]
    args += ["--regex", re.escape(f"{prefix}.amikawatch")]
    check_allowed(args)
    cmd = pmd_command() + args + (["--udid", udid] if udid else [])
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, text=True, errors="replace")
    try:
        assert proc.stdout is not None
        follow_lines(proc.stdout, out, ids)
    except KeyboardInterrupt:
        pass
    finally:
        proc.terminate()
        proc.wait()
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("what", choices=["crashes", "follow"])
    parser.add_argument("--out", default=os.path.expanduser("~/AmikaLogs"), help="folder on this Mac")
    parser.add_argument("--udid", help="the iPhone's UDID (default: the one plugged in)")
    parser.add_argument("--prefix", help="the bundle prefix Amika was installed with (AMIKA_BUNDLE_PREFIX)")
    parser.add_argument("--erase", action="store_true", help="crashes: remove pulled reports from the iPhone")
    args = parser.parse_args(argv)
    out = Path(args.out).expanduser()
    prefix = bundle_prefix(args.prefix)
    if args.what == "crashes":
        saved = pull_crashes(out, args.udid, prefix, erase=args.erase)
        for path in saved:
            print(path)
        print(f"{len(saved)} new crash report(s) of Amika's in {out / 'crashes'}")
        return 0
    return follow(out, args.udid, prefix)


if __name__ == "__main__":
    sys.exit(main())
