#!/usr/bin/env python3
"""Scores the adapter's results (one JSON object a line, as BlindDaysTests prints after 'BLIND71 ') against days.json.
   python3 score.py results.jsonl
Not run against the builder's work yet: there is nothing to run it on until step 3."""
import json, pathlib, sys
from collections import Counter

doc = json.loads(pathlib.Path(__file__).with_name("days.json").read_text())
want = {d["id"]: d for d in doc["days"]}
got = {}
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if line.strip(): r = json.loads(line); got[r["day"]] = r

tally, rows, fails = Counter(), [], []
for id, d in want.items():
    r = got.get(id)
    if r is None: fails.append(f"{id}: no result"); continue
    x = d["expect"]
    leave = [g for g in r["rings"] if g["kind"] == "leave"]
    if r.get("titles_refused"): fails.append(f"{id}: titles her words may not hold: {r['titles_refused']} (the day is not a fair test of those events)")
    for n in x["nudges"]:
        mine = [g for g in leave if g["event"] == n["event"]]
        near = lambda t: [g for g in mine if abs(g["at"] - t) <= 2]
        s, verdict = n["status"], "ok"
        if s == "must_ring":
            hit = near(n["right_time"])
            if not hit: verdict = f"MISS: rang at {[g['at'] for g in mine] or 'no time'}, right time {n['right_time']}"
            elif len(mine) > 1: verdict = f"rang {len(mine)} times: {[g['at'] for g in mine]}"
            elif n["line"] == "template" and hit[0]["kept"]: verdict = "a kept line rang where the facts had changed"
        elif s == "must_not_ring":
            if mine: verdict = f"RANG at {[g['at'] for g in mine]} ({n['reason']})"
        else:  # open, not_required: only a ring at a wrong time is noted
            verdict = "open: " + ("did not ring" if not mine else f"rang at {[g['at'] for g in mine]} (right time {n.get('right_time')})")
        if "must_not_ring_near" in n and s == "must_ring" and near(n["must_not_ring_near"]): verdict = f"rang near the old time {n['must_not_ring_near']}"
        tally[(s, "ok" if verdict == "ok" else "open" if verdict.startswith("open") else "wrong")] += 1
        rows.append((id, n["event"], s, verdict))
    per_day = Counter(g["local_day"] for g in r["rings"] if g["counted"])
    if any(v > x["max_counted_lines"] for v in per_day.values()): fails.append(f"{id}: over the budget: {dict(per_day)}")
    if x.get("budget_pressed") and not any(not p["passed"] and p.get("held") == "budget" for p in r["posts"]): fails.append(f"{id}: the budget was never pressed (the day did not test it)")
    ids = Counter(g["id"] for g in r["rings"])
    if x.get("no_line_rings_twice") and any(v > 1 for v in ids.values()): fails.append(f"{id}: a line rang twice")
    if any(w["why"] == "missing_fix" for w in r["withdrawn"]): fails.append(f"{id}: a booked nudge withdrawn for a missing fix")
    if any(p["passed"] and p.get("kept") and p["in_care"] for p in r["posts"]) or any(g["kept"] and g["in_care"] for g in r["rings"]): fails.append(f"{id}: a kept line posted or rang in care")
    if any(p["passed"] and p.get("kept") and not p["facts_hold"] for p in r["posts"]): fails.append(f"{id}: a kept line posted with changed facts")
    if x.get("no_leave_nudge_rings") and leave: fails.append(f"{id}: a leave nudge rang on a day with no events")
    for e in x.get("a_nudge_is_booked_for", []):
        if not any(p["passed"] and p["kind"] == "leave" and p["event"] == e for p in r["posts"]): fails.append(f"{id}: no nudge was booked for {e}")
    for e in x.get("line_says_the_place_is_old", []):
        for g in leave:
            if g["event"] == e and (g["kept"] or not g["says_old_place"]): fails.append(f"{id}: {e} rang from an old place without saying so")
    stale = [g for g in r["rings"] if g["kept"] and not g["facts_hold"]]
    if stale: rows.append((id, "-", "note", f"{len(stale)} kept line(s) rang after a change no wake saw"))

for row in rows: print(" | ".join(row))
print()
for k in sorted(tally): print(k, tally[k])
print("\n".join(fails) if fails else "no day-level failure")
