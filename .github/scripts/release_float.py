#!/usr/bin/env python3
"""release-gate: the record's `floating window` line. Build 51 went out with the drawn body in that window.

No simulator shows the window: iOS offers no Picture in Picture there, and Home covers the layer it would float with its own
colour on purpose. What it would show is drawn by AmikaPhoneTests/OneLookSurfacesTests with a made-up pack, which measures how
much of the picture is that pack (ship-fix, 2026-12-23) and leaves it in the Compile log (fullres-onelook-surfaces-bust and
-body). So the line is one of
    pack shown: bust 0.034, body 0.021 of the picture; Compile on <commit>        on this code
    not measured: to be checked on the person's iPhone                            the probe did not run it: said, and the note says it
Anything else refuses the upload, a test that ran and failed above all.
"""
from __future__ import annotations

import re
from pathlib import Path

from release_crisis import CHECKED_OUT, ON, code_between

TEST = "AmikaPhoneTests/OneLookSurfacesTests/testWithAPackEverySurfaceShowsThePack"
LEAST = 0.01  # the test's own bar for this window
UNSEEN = "not measured: to be checked on the person's iPhone"
CASE = re.compile(r"Test Case '-\[{}\.{} {}\]' (started|passed|failed|skipped)".format(*TEST.split("/")))
MEASURED = re.compile(r"MEASURE ONE-LOOK float (bust|body) \d+x\d+ pack's head ([\d.]+)")
SHOWN = re.compile(r"pack shown: bust (\d\.\d+), body (\d\.\d+) of the picture; Compile on [0-9a-f]{40}")


def read(log: str | None) -> str:
    """From the log of the Compile run's job `apple`."""
    said = CASE.findall(log or "")
    if not said:
        return UNSEEN
    shas, shares = set(CHECKED_OUT.findall(log)), dict(MEASURED.findall(log))
    if said != ["started", "passed"] or set(shares) != {"bust", "body"} or len(shas) != 1:
        return f"failed: {TEST.split('/')[-1]} {', '.join(said)}, measured {len(shares)} of 2 packs, {len(shas)} commit(s) in the log"
    return f"pack shown: bust {shares['bust']}, body {shares['body']} of the picture; Compile on {shas.pop()}"


def refusals(repo: Path, sha: str, said: str) -> list[str]:
    if said == UNSEEN:
        return []
    shown = SHOWN.fullmatch(said)
    if not shown:
        return [f"'floating window' is '{said or 'missing'}': neither her pack shown in it nor '{UNSEEN}'"]
    if min(float(shown[1]), float(shown[2])) <= LEAST:
        return [f"the floating window does not show her pack (over {LEAST} of the picture)"]
    on = ON.search(said)[1]
    changed = code_between(repo, sha, on)
    if changed is None:
        return ["the floating window's Compile commit is not in this history"]
    return [f"the floating window was drawn by other code ({on[:9]}: {len(changed)} other file(s))"] if changed else []
