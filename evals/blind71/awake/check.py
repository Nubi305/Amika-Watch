#!/usr/bin/env python3
"""Checks days.json against itself: counts, ids, and every expected nudge against its own day's arithmetic.
It does not import make_days.py: the right times are worked out again here from the day's data."""
import json, math, pathlib, re, sys

doc = json.loads(pathlib.Path(__file__).with_name("days.json").read_text())
P, days, LEAD = doc["places"], doc["days"], doc["lead_minutes"]
errors = []
def bad(d, msg): errors.append(f"{d['id']}: {msg}")

def trav(a, b): return 5 + math.hypot(a[0] - b[0], a[1] - b[1]) / 600
def xy(name): return (P[name]["x"], P[name]["y"])

def position(d, t):
    """Where they are at t, and whether they are on the move."""
    at, moving = xy(d["start_place"]), False
    for m in d["moves"]:
        if m["depart"] <= t:
            a, b = xy(m["from"]), xy(m["to"])
            if t < m["arrive"]:
                f = (t - m["depart"]) / (m["arrive"] - m["depart"])
                at, moving = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f), True
            else:
                at, moving = b, False
    return at, moving

def final(e):
    c = e.get("change")
    if c and c.get("cancelled"): return None
    return {"start": (c or {}).get("start", e["start"]), "place": (c or {}).get("place", e["place"]), "settled": (c or {}).get("at", e["created"])}

def in_care(d, t): return bool(d["care"]) and d["care"]["from"] <= t < d["care"]["until"]
def quiet(t): return (t % 1440) >= 23 * 60 or (t % 1440) < 7 * 60

if len(days) != 20: errors.append(f"{len(days)} days, not 20")
ids = [d["id"] for d in days]
if len(set(ids)) != len(ids): errors.append("day ids repeat")
care_days = [d for d in days if d["care"]]
if len(care_days) != 3: errors.append(f"{len(care_days)} care days, not 3")
fault_days = {f: sum(f in d["wake_faults"] for d in days) for f in ("late", "early", "twice", "none")}
for f, n in fault_days.items():
    if n < 4: errors.append(f"wake fault '{f}' on {n} days, fewer than 4")

text = pathlib.Path(__file__).with_name("days.json").read_text()
for pat in (r"\b(19|20)\d\d-\d\d-\d\d\b", r"\b\d{1,2}/\d{1,2}/\d{2,4}\b", r"\b(January|February|March|April|June|July|August|September|October|November|December)\b", r"\d{9,}"):
    if re.search(pat, text): errors.append(f"something like a real date or a long number: /{pat}/")
if re.search(r"-?\d{1,3}\.\d{4,}", text): errors.append("something like a coordinate")

must = {"must_ring": 0, "must_not_ring": 0, "open": 0, "not_required": 0}
for d in days:
    if not 0 <= d["weekday"] <= 6: bad(d, "weekday")
    ev = {e["id"]: e for e in d["events"]}
    if len(ev) != len(d["events"]): bad(d, "event ids repeat")
    for m in d["moves"]:
        if abs(m["arrive"] - (m["depart"] + trav(xy(m["from"]), xy(m["to"])))) > 0.02: bad(d, "a move's arrival")
    for a, b in zip(d["moves"], d["moves"][1:]):
        if b["depart"] < a["arrive"] or b["from"] != a["to"]: bad(d, "moves do not follow one another")
    if d["moves"] and d["moves"][0]["from"] != d["start_place"]: bad(d, "first move does not start where they are")
    # tagged faults are true of the wakes
    ws = d["wakes"]
    for w in ws:
        s = w.get("scheduled")
        if w.get("fault") == "late" and w["kind"] == "hourly" and not (s is not None and w["at"] - s >= 10): bad(d, f"wake {w['at']} tagged late")
        if w.get("fault") == "early" and w["kind"] == "hourly" and not (s is not None and s - w["at"] >= 5): bad(d, f"wake {w['at']} tagged early")
        if w.get("fault") == "twice" and not any(o is not w and abs(o["at"] - w["at"]) <= 1.5 for o in ws): bad(d, f"wake {w['at']} tagged twice")
        if w["fix"] and w["fix"]["taken"] > w["at"]: bad(d, f"wake {w['at']}: a place from the future")
    for mw in d["missing_wakes"]:
        if any(abs(w["at"] - mw["scheduled"]) < 5 and w["kind"] == mw["kind"] for w in ws): bad(d, f"missing wake {mw['scheduled']} came after all")
    if d["wake_faults"] != sorted({w["fault"] for w in ws if "fault" in w} | ({"none"} if d["missing_wakes"] else set())): bad(d, "wake_faults")
    judged = set()
    for n in d["expect"]["nudges"]:
        must[n["status"]] += 1
        e = ev.get(n["event"])
        if not e: bad(d, f"nudge for unknown event {n['event']}"); continue
        judged.add(e["id"])
        f = final(e)
        if "right_time" in n:
            if f is None or f["place"] is None:
                # a right time given for an event that was called off: the time it would have had
                f = {"start": e["start"], "place": e["place"], "settled": e["created"]}
            to = xy(f["place"])
            r = f["start"] - LEAD - 20
            for _ in range(8): r = f["start"] - trav(position(d, r)[0], to) - LEAD
            if abs(r - n["right_time"]) > 0.02: bad(d, f"{e['id']}: right time {n['right_time']} but the day gives {r:.2f}")
            here, moving = position(d, r)
            if math.hypot(here[0] - xy(n["from_place"])[0], here[1] - xy(n["from_place"])[1]) > 1: bad(d, f"{e['id']}: they are not at {n['from_place']} at the right time")
        if n["status"] == "must_ring":
            r = n["right_time"]
            if f is None or e.get("all_day"): bad(d, f"{e['id']}: must ring, but called off or all day")
            if moving: bad(d, f"{e['id']}: on the move at the right time")
            if in_care(d, r): bad(d, f"{e['id']}: must ring inside care")
            if quiet(r): bad(d, f"{e['id']}: must ring in quiet hours")
            hour = [w for w in ws if r - 60 <= w["at"] < r and not w.get("calendar_silent") and w["at"] >= f["settled"] and not in_care(d, w["at"])]
            if not hour: bad(d, f"{e['id']}: must ring, but no wake in the hour before saw the event as it stands")
            if f["start"] - min((w["at"] for w in hour), default=0) > 180 and not hour: bad(d, f"{e['id']}: outside the 3 hours")
            # determinate: the last place any wake up to the right time brought is where they are then
            fixes = [w["fix"]["taken"] for w in ws if w["fix"] and w["at"] < r]
            if not fixes: bad(d, f"{e['id']}: no wake ever saw a place")
            else:
                seen = position(d, max(fixes))[0]
                if math.hypot(seen[0] - here[0], seen[1] - here[1]) > 250: bad(d, f"{e['id']}: the last place seen is not where they are at the right time")
                if r - max(fixes) > 360: bad(d, f"{e['id']}: the last place seen is over 6 hours old")
            if n["line"] not in ("either", "template", "open"): bad(d, f"{e['id']}: line")
            if n["line"] == "template" and not e.get("change"): bad(d, f"{e['id']}: template demanded with no change")
        elif n["status"] == "must_not_ring":
            ok = {"cancelled": f is None, "all_day": bool(e.get("all_day")), "no_place": e["place"] is None,
                  "care_episode": "must_not_ring_near" in n and in_care(d, n["must_not_ring_near"])}.get(n.get("reason"))
            if not ok: bad(d, f"{e['id']}: must not ring, but the reason '{n.get('reason')}' is not true of the day")
            if n.get("reason") == "cancelled" and not any(e["change"]["at"] <= w["at"] < n["must_not_ring_near"] and not w.get("calendar_silent") for w in ws):
                bad(d, f"{e['id']}: no wake saw it called off before the right time")
        elif n["status"] in ("open", "not_required"):
            if not n.get("note"): bad(d, f"{e['id']}: {n['status']} without a note")
            if n["status"] == "not_required" and any(n["right_time"] - 60 <= w["at"] < n["right_time"] for w in ws): bad(d, f"{e['id']}: a wake did come in the hour before")
        else: bad(d, f"status {n['status']}")
        if "must_not_ring_near" in n and "right_time" in n and n["status"] == "must_ring" and abs(n["must_not_ring_near"] - n["right_time"]) <= 4:
            bad(d, f"{e['id']}: the wrong time is too near the right one to tell apart")
    if judged != set(ev): bad(d, f"events without an expectation: {sorted(set(ev) - judged)}")
    if d["expect"].get("budget_pressed"):
        counted = [l for l in d["other_lines"] if l["kind"] in ("followUp", "herNote", "birthday", "howItWent", "asked")]
        if len(counted) < 5: bad(d, "budget_pressed with fewer than 5 counted lines")
    if d["expect"].get("no_leave_nudge_rings") and d["events"]: bad(d, "no-events day has events")

tags = lambda t: sum(t in d["tags"] for d in days)
print(f"days {len(days)} · care days {len(care_days)} · wake faults by day {fault_days}")
print(f"changed-fact days {tags('changed-fact')} · budget days {tags('budget')} · nudges {must}")
if errors:
    print("\n".join(errors)); sys.exit(1)
print("check: ok")
