"""Amika's device walk on the plugged-in iPhone, from the Mac (docs/PHONE_EYES.md). The lead runs it once the person
has agreed to iphone-cli; nothing here installs anything.

    ~/Amika-Private/device-walk/walk.sh [--plan] [--device-day] [--bundle-id ID] [--store DIR] [--iph PATH]
    python3 -m tools.device ...        (the same, from a checkout of the repository)

Exit 0: every step passed. 1: a step failed, or the walk stopped (a locked phone, a call, doctor not ready).
2: nothing failed, but something was not measured. 3: not set up (no iph, no bundle id, a store inside the repo).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess  # nosec B404: a fixed argv, no shell
import sys
from pathlib import Path
from typing import Callable, Optional, Sequence

from .checks import FAIL, PASS
from .driver import IphDriver
from .report import render, tilde
from .walk import KEEP_DAYS, KEEP_RUNS, MANUAL, STORE, TURNS, ShotStore, Walk

INSTALLED = Path("~/Amika-Private/iphone-cli/bin/iph")  # tools/device/install_iphone_cli.sh
APP_SUFFIX = ".amikawatch"  # project.yml: PRODUCT_BUNDLE_IDENTIFIER $(AMIKA_BUNDLE_PREFIX).amikawatch
REPO = "Nubi305/Amika-Watch"
PREFIX_VARIABLE = "AMIKA_BUNDLE_PREFIX"
BUNDLE = re.compile(r"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$")
Gh = Callable[[Sequence[str]], "tuple[int, str]"]


def run_gh(argv: Sequence[str]) -> tuple[int, str]:
    gh = shutil.which("gh")
    if gh is None:
        return 127, ""
    try:
        done = subprocess.run([gh, *argv], capture_output=True, text=True, timeout=30, check=False)  # nosec B603
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""
    return done.returncode, done.stdout


def bundle_id(given: Optional[str], env: dict, repo: str, gh: Gh) -> tuple[Optional[str], str]:
    """The app's bundle id and where it came from: --bundle-id, else AMIKA_BUNDLE_PREFIX from the environment, else
    the repository variable through `gh` (signed in on this Mac). Never written into this code."""
    if given:
        return (given, "--bundle-id") if BUNDLE.match(given) else (None, "--bundle-id is not a bundle id")
    prefix = (env.get(PREFIX_VARIABLE) or "").strip()
    source = f"${PREFIX_VARIABLE}"
    if not prefix:
        code, out = gh(["api", f"repos/{repo}/actions/variables/{PREFIX_VARIABLE}"])
        if code == 0:
            try:
                prefix = str(json.loads(out).get("value") or "").strip()
            except (ValueError, AttributeError):
                prefix = ""
        source = f"the repository variable {PREFIX_VARIABLE}"
    if not prefix:
        return None, (f"set {PREFIX_VARIABLE} to the repository variable's value (GitHub: Settings > Secrets and "
                      f"variables > Actions > Variables), sign in with gh, or pass --bundle-id")
    found = prefix + APP_SUFFIX
    return (found, source) if BUNDLE.match(found) else (None, f"{PREFIX_VARIABLE} doesn't make a bundle id")


def main(argv=None, prog: str = "python3 -m tools.device", env: Optional[dict] = None, gh: Gh = run_gh,
         driver=None) -> int:
    env = dict(os.environ) if env is None else env
    ap = argparse.ArgumentParser(prog=prog, description=__doc__.split("\n\n")[0])
    ap.add_argument("--bundle-id", default=None, help=f"the app's bundle id (default: ${PREFIX_VARIABLE}{APP_SUFFIX})")
    ap.add_argument("--repo", default=REPO, help="where gh reads the bundle prefix variable")
    ap.add_argument("--store", default=str(STORE), help="where screenshots and reports go (outside the repository)")
    ap.add_argument("--iph", default=None,
                    help="the iph command (default: ~/Amika-Private/iphone-cli/bin/iph, else iph on PATH)")
    ap.add_argument("--device-day", action="store_true", help="also run Device day's 10 scripted turns (minutes)")
    ap.add_argument("--keep-runs", type=int, default=KEEP_RUNS)
    ap.add_argument("--keep-days", type=int, default=KEEP_DAYS)
    ap.add_argument("--plan", action="store_true", help="print the steps and touch nothing")
    args = ap.parse_args(argv)
    if args.plan:
        print("Steps:", ", ".join(Walk.plan(args.device_day)))
        print("Typed in Chat:", "; ".join(f'"{said}"' for _, said in TURNS))
        print(f"Screenshots and report: {tilde(Path(args.store).expanduser())}/<date>/")
        print("By hand:")
        for line in MANUAL:
            print(" -", line)
        return 0
    app, source = bundle_id(args.bundle_id, env, args.repo, gh)
    if app is None:
        print(f"No bundle id for Amika: {source}.", file=sys.stderr)
        return 3
    if driver is None:
        installed = INSTALLED.expanduser()
        binary = args.iph or (str(installed) if installed.is_file() else None) or shutil.which("iph")
        if not binary:
            print("iph is not on this Mac: tools/device/install_iphone_cli.sh (docs/PHONE_EYES.md), after the person "
                  "said yes.", file=sys.stderr)
            return 3
        driver = IphDriver(binary)
    try:
        store = ShotStore(Path(args.store), keep_runs=max(1, args.keep_runs), keep_days=max(1, args.keep_days))
    except ValueError as e:
        print(e, file=sys.stderr)
        return 3
    print(f"Walking Amika (bundle id from {source}) on the plugged-in iPhone. Keep it unlocked and leave it alone "
          "until the report prints.", flush=True)
    run = Walk(driver, store, app=app).run(device_day=args.device_day)
    text = render(run)
    report = run.folder / "report.md"
    report.write_text(text, encoding="utf-8")
    os.chmod(report, 0o600)
    print(text)
    return 0 if run.verdict == PASS else (1 if run.verdict == FAIL else 2)


if __name__ == "__main__":
    sys.exit(main())
