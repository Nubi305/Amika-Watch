#!/usr/bin/env python3
"""Judges one pause and resume of her mind's download from the app's own events (ModelFetchEvent, os_log category
"models") and the card's row, not from the test's word for it (bar-fix: run 50983076882's test passed while the app
kept no count, and fetched the whole file twice).

    download_judge.py <file with the app's log lines and the test's STORM-BAR lines>

Exit 1 when any rule fails: bytes kept > 0, exactly one start, exactly one resume, from within 2 % of what was kept, the
transfer really carrying on there, exactly one ready, nothing started over, and the row never falling.
"""
import re
import sys

EVENT = re.compile(r"\b(started|resumed|carriedOn|startedOver|interrupted|checksumMismatch|ready|failed)\((model: .*)\)\s*$")
ROW = re.compile(r'status="Downloading her mind: (\d+)% of ([^"]*)"')
REASON = re.compile(r"starting over|percentage went back")


def number(fields, name):
    found = re.search(rf"\b{name}: (\d+)", fields)
    return int(found.group(1)) if found else None


def judge(text):
    events = [(m.group(1), m.group(2)) for m in (EVENT.search(line) for line in text.splitlines()) if m]
    of = lambda kind: [fields for name, fields in events if name == kind]
    problems = []
    if len(of("started")) != 1:
        problems.append(f"{len(of('started'))} starts, not 1")
    size = number(of("started")[0], "bytes") if of("started") else 0
    near = (size or 0) // 50
    kept = number(of("interrupted")[0], "bytes") if of("interrupted") else None
    if len(of("interrupted")) != 1:
        problems.append(f"{len(of('interrupted'))} interruptions, not 1")
    if not kept:
        problems.append(f"bytes kept at the pause: {kept}")
    if len(of("resumed")) != 1:
        problems.append(f"{len(of('resumed'))} resumes, not 1")
    came = number(of("resumed")[0], "from") if of("resumed") else None
    if not came or abs(came - (kept or 0)) > near:
        problems.append(f"resumed from {came}, kept {kept}")
    on = number(of("carriedOn")[0], "at") if of("carriedOn") else None
    if on is None or abs(on - (kept or 0)) > near:
        problems.append(f"carried on at {on}, kept {kept}")
    if len(of("ready")) != 1:
        problems.append(f"{len(of('ready'))} readies, not 1")
    for kind in ("startedOver", "checksumMismatch", "failed"):
        problems += [f"{kind}({fields})" for fields in of(kind)]
    rows = [(int(m.group(1)), bool(REASON.search(m.group(2)))) for m in ROW.finditer(text)]
    if not rows:
        problems.append("no row was read")
    for (before, _), (after, said) in zip(rows, rows[1:]):
        if after < before and not said:
            problems.append(f"the row fell from {before}% to {after}% without saying why")
    return events, rows, problems


def main(argv):
    with open(argv[1], encoding="utf-8", errors="replace") as f:
        events, rows, problems = judge(f.read())
    print("DOWNLOAD-JUDGE events " + "; ".join(f"{k}({v})" for k, v in events))
    print("DOWNLOAD-JUDGE row " + " ".join(f"{p}%" for p, _ in rows))
    for problem in problems:
        print(f"DOWNLOAD-JUDGE FAIL {problem}")
    print("DOWNLOAD-JUDGE " + ("FAIL" if problems else "PASS"))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
