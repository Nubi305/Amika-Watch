#!/usr/bin/env python3
"""crash-storm: the crisis check's control, a patched copy of the app in the run's own checkout, never committed.

    storm_late_card.py [ROOT]

care-after M5 raises the crisis card the moment a turn is flagged (PhoneModel.raise). This puts one more condition in
the checkout's PhoneModel.swift: launched with -StormKeepEarlyCardDown, the app raises no early card, so the card waits for her
line as build 51's did, and the bar's crisis check must refuse it (StormBarUITests.testTheCrisisCheckFailsWithTheEarlyCardOff).
Without the argument the app is as it was. (The argument is over 15 characters on purpose: Swift keeps a shorter literal
inside its code, where the job's grep for it in the built app would not find it.) storm_late_build.sh builds the patched copy
beside the bar's own app, which is never patched.
Prints one line; exit 0 also when the app has no early card to turn off (the bar then says the control did not run).
"""
from __future__ import annotations

import sys
from pathlib import Path

FILE = "AmikaPhone/Models/PhoneModel.swift"
GUARD = "guard settings.crisisCard, !hasCard(id), cards.raise(id, care, at: Date()) else { return }"
PATCHED = 'guard !ProcessInfo.processInfo.arguments.contains("-StormKeepEarlyCardDown"), ' + GUARD.removeprefix("guard ")


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    path = Path(args[0] if args else ".") / FILE
    text = path.read_text(encoding="utf-8")
    if text.count(GUARD) != 1:
        print(f"STORM-LATE-CARD none: PhoneModel.raise's guard found {text.count(GUARD)} time(s), so the control does not run")
        return 0
    path.write_text(text.replace(GUARD, PATCHED), encoding="utf-8")
    print("STORM-LATE-CARD patched: this run's copy waits with the card when launched with -StormKeepEarlyCardDown")
    return 0


if __name__ == "__main__":
    sys.exit(main())
