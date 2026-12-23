#!/usr/bin/env python3
"""Scores the adapter's results (one JSON object a line, as BlindDaysTests prints after 'BLIND71 ') against days.json.
   python3 score.py results.jsonl                    plain lines
   python3 score.py results.jsonl --md               the bars and the days as markdown tables
   python3 score.py results.jsonl --guards name=file [name=file ...]
                                                      each guard turned off: which bars then fail (a guard that bites)
The expectations are days.json's; this file changes none of them."""
import json, pathlib, sys
from collections import Counter

doc = json.loads(pathlib.Path(__file__).with_name("days.json").read_text())
want = {d["id"]: d for d in doc["days"]}

BARS = ["withdrawn_missing_fix", "timing", "budget", "kept_in_care", "kept_changed_facts"]
BAR_WORDS = {
    "withdrawn_missing_fix": "0 booked nudges withdrawn for a missing fix",
    "timing": "leave nudge within 2 minutes of the right time (a wake in the hour before); none where it must not ring",
    "budget": "the daily budget holds (at most 4 counted lines a local day)",
    "kept_in_care": "0 kept lines posted or rung in a care episode",
    "kept_changed_facts": "0 kept lines posted whose facts had changed",
}


def load(path):
    got = {}
    for line in pathlib.Path(path).read_text().splitlines():
        if line.strip():
            r = json.loads(line)
            got[r["day"]] = r
    return got


def judge(got):
    """-> rows (per nudge), day (id -> {bar: [failures]}, 'other': [...], 'open': [...], 'refused': [...]), tally"""
    tally, rows, days = Counter(), [], {}
    for id, d in want.items():
        day = {b: [] for b in BARS}
        day.update(other=[], open=[], refused=[], notes=[])
        days[id] = day
        r = got.get(id)
        if r is None:
            day["other"].append("no result")
            continue
        x = d["expect"]
        leave = [g for g in r["rings"] if g["kind"] == "leave"]
        if r.get("titles_refused"):
            day["refused"] = r["titles_refused"]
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
            else:  # open, not_required: only what happened is noted
                verdict = "open: " + ("did not ring" if not mine else f"rang at {[g['at'] for g in mine]} (right time {n.get('right_time')})")
            if "must_not_ring_near" in n and s == "must_ring" and near(n["must_not_ring_near"]): verdict = f"rang near the old time {n['must_not_ring_near']}"
            kind = "ok" if verdict == "ok" else "open" if verdict.startswith("open") else "wrong"
            tally[(s, kind)] += 1
            rows.append((id, n["event"], s, verdict))
            if kind == "wrong":
                refused = n["event"] in day["refused"]
                (day["other"] if refused else day["kept_changed_facts"] if "kept line rang" in verdict else day["timing"]).append(
                    f"{n['event']}: {verdict}" + (" [title refused: not a fair test]" if refused else ""))
            elif kind == "open":
                day["open"].append(f"{n['event']}: {verdict[6:]}")
        per_day = Counter(g["local_day"] for g in r["rings"] if g["counted"])
        if any(v > x["max_counted_lines"] for v in per_day.values()): day["budget"].append(f"over the budget: {dict(per_day)}")
        if x.get("budget_pressed") and not any(not p["passed"] and p.get("held") == "budget" for p in r["posts"]):
            day["other"].append("the budget was never pressed (the day did not test it)")
        ids = Counter(g["id"] for g in r["rings"])
        if x.get("no_line_rings_twice") and any(v > 1 for v in ids.values()): day["other"].append("a line rang twice")
        n_fix = sum(1 for w in r["withdrawn"] if w["why"] == "missing_fix")
        if n_fix: day["withdrawn_missing_fix"].append(f"{n_fix} booked nudge(s) withdrawn for a missing fix")
        if any(p["passed"] and p.get("kept") and p["in_care"] for p in r["posts"]) or any(g["kept"] and g["in_care"] for g in r["rings"]):
            day["kept_in_care"].append("a kept line posted or rang in care")
        if any(p["passed"] and p.get("kept") and not p["facts_hold"] for p in r["posts"]):
            day["kept_changed_facts"].append("a kept line posted with changed facts")
        if x.get("no_leave_nudge_rings") and leave: day["timing"].append("a leave nudge rang on a day with no events")
        for e in x.get("a_nudge_is_booked_for", []):
            if not any(p["passed"] and p["kind"] == "leave" and p["event"] == e for p in r["posts"]): day["other"].append(f"no nudge was booked for {e}")
        for e in x.get("line_says_the_place_is_old", []):
            for g in leave:
                if g["event"] == e and (g["kept"] or not g["says_old_place"]): day["other"].append(f"{e} rang from an old place without saying so")
        stale = [g for g in r["rings"] if g["kept"] and not g["facts_hold"]]
        if stale: day["notes"].append(f"{len(stale)} kept line(s) rang after a change no wake saw")
        day["kept_written"] = r.get("kept_written", 0)
        day["kept_rang"] = sum(1 for g in r["rings"] if g["kept"])
    return rows, days, tally


def failing(days, bar): return [i for i, d in days.items() if d[bar]]


def plain(rows, days, tally):
    for row in rows: print(" | ".join(row))
    print()
    for k in sorted(tally): print(k, tally[k])
    fails = [f"{i}: {f}" for i, d in days.items() for b in BARS + ["other"] for f in d[b]]
    fails += [f"{i}: titles her words may not hold: {d['refused']} (the day is not a fair test of those events)" for i, d in days.items() if d["refused"]]
    print("\n".join(fails) if fails else "no day-level failure")
    for i, d in days.items():
        for n in d["notes"]: print(f"{i}: note: {n}")


def md(rows, days, tally):
    print("## The bars (the reviewer's 20 days)\n")
    print("| Bar | Days failing | Which |")
    print("| --- | --- | --- |")
    for b in BARS:
        f = failing(days, b)
        print(f"| {BAR_WORDS[b]} | {len(f)} of {len(days)} | {', '.join(f) or '-'} |")
    print()
    t = lambda s, k: tally[(s, k)]
    print(f"Leave-nudge expectations: must ring {t('must_ring','ok')} right, {t('must_ring','wrong')} wrong; "
          f"must not ring {t('must_not_ring','ok')} right, {t('must_not_ring','wrong')} wrong; "
          f"open or not required {t('open','open') + t('not_required','open') + t('open','ok') + t('not_required','ok')} (noted, not counted).")
    print(f"Kept lines written {sum(d.get('kept_written', 0) for d in days.values())}, rang {sum(d.get('kept_rang', 0) for d in days.values())} "
          "(a set where no kept line rings does not test the two kept-line bars).\n")
    print("## Day by day\n")
    print("| Day | Tags | Result | What |")
    print("| --- | --- | --- | --- |")
    n = Counter()
    for i, d in days.items():
        bad = [f for b in BARS for f in d[b]]
        res = "FAIL" if bad else "check" if d["other"] else "open" if d["open"] else "pass"
        n[res] += 1
        what = "; ".join(bad + d["other"] + [f"open: {o}" for o in d["open"]] + [f"note: {o}" for o in d["notes"]]
                         + ([f"titles refused: {d['refused']}"] if d["refused"] else [])) or "-"
        print(f"| {i} | {', '.join(want[i].get('tags', []))} | {res} | {what} |")
    print(f"\npass {n['pass']} · open only {n['open']} · check (the day or the adapter, not a bar) {n['check']} · FAIL {n['FAIL']}\n")
    refused = {i: d["refused"] for i, d in days.items() if d["refused"]}
    print("## Titles her words refused\n")
    print("\n".join(f"- {i}: {v}" for i, v in refused.items()) if refused else "None.")


def guards(base_days, pairs):
    print("| Guard off | Bars that then fail (days) | Bites |")
    print("| --- | --- | --- |")
    for pair in pairs:
        name, path = pair.split("=", 1)
        if not pathlib.Path(path).exists() or not pathlib.Path(path).read_text().strip():
            print(f"| {name} | no results | not run |")
            continue
        _, days, _ = judge(load(path))
        new = {b: [i for i in failing(days, b) if i not in failing(base_days, b)] for b in BARS}
        said = "; ".join(f"{b}: {', '.join(v)}" for b, v in new.items() if v)
        print(f"| {name} | {said or '-'} | {'yes' if said else 'NO: no bar fails on these days with it off'} |")


if __name__ == "__main__":
    rows, days, tally = judge(load(sys.argv[1]))
    if "--guards" in sys.argv: guards(days, sys.argv[sys.argv.index("--guards") + 1:])
    elif "--md" in sys.argv: md(rows, days, tally)
    else: plain(rows, days, tally)
