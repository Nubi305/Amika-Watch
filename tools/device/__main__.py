"""Run the device check on the paired iPhone from the Mac (docs/PHONE_EYES.md). The lead runs this, after the person
has agreed to iphone-cli being installed; nothing here installs anything.

    python3 -m tools.device [--app Amika] [--store ~/Library/Application\\ Support/AmikaDeviceCheck]
                            [--iph /path/to/iph] [--device-day] [--keep-runs 5] [--keep-days 7] [--plan]

Exit 0: every step passed. 1: a step failed. 2: nothing failed, but something was not measured. 3: not set up.
"""
from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

from .checks import FAIL, PASS
from .driver import IphDriver
from .report import render
from .walk import KEEP_DAYS, KEEP_RUNS, MANUAL, ShotStore, Walk

STORE = Path("~/Library/Application Support/AmikaDeviceCheck")
INSTALLED = Path("~/Amika-Private/iphone-cli/bin/iph")  # tools/device/install_iphone_cli.sh
STEPS = ("launch", "home", "settings", "watch", "typed_turn", "lite")


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(prog="python3 -m tools.device", description=__doc__.split("\n\n")[0])
    ap.add_argument("--app", default="Amika", help="the app to launch: its name or bundle id")
    ap.add_argument("--store", default=str(STORE), help="where screenshots and reports go (outside the repository)")
    ap.add_argument("--iph", default=None,
                    help="the iph command (default: ~/Amika-Private/iphone-cli/bin/iph, else iph on PATH)")
    ap.add_argument("--device-day", action="store_true", help="also run Device day's 10 scripted turns (minutes)")
    ap.add_argument("--keep-runs", type=int, default=KEEP_RUNS)
    ap.add_argument("--keep-days", type=int, default=KEEP_DAYS)
    ap.add_argument("--plan", action="store_true", help="print the steps and touch nothing")
    args = ap.parse_args(argv)
    if args.plan:
        print("Steps:", ", ".join(STEPS + (("device_day",) if args.device_day else ())))
        print("By hand:")
        for line in MANUAL:
            print(" -", line)
        return 0
    installed = INSTALLED.expanduser()
    binary = args.iph or (str(installed) if installed.is_file() else None) or shutil.which("iph")
    if not binary:
        print("iph is not on this Mac. docs/PHONE_EYES.md says what it is; the person decides before it is installed.",
              file=sys.stderr)
        return 3
    try:
        store = ShotStore(Path(args.store), keep_runs=max(1, args.keep_runs), keep_days=max(1, args.keep_days))
    except ValueError as e:
        print(e, file=sys.stderr)
        return 3
    run = Walk(IphDriver(binary), store, app=args.app).run(device_day=args.device_day)
    text = render(run)
    (run.folder / "report.md").write_text(text, encoding="utf-8")
    print(text)
    return 0 if run.verdict == PASS else (1 if run.verdict == FAIL else 2)


if __name__ == "__main__":
    sys.exit(main())
