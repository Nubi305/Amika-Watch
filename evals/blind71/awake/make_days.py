#!/usr/bin/env python3
"""review-71's blind days for awake-2: writes days.json. The reviewer's own; nothing here is the builder's.

Times are minutes from the day's own midnight (below 0: the evening before; above 1440: after midnight). No date
(R-024): `weekday` is 0 for a Monday. Places are points on a made-up plane, in metres (D-009). Travel is the
harness's own made-up rule: 5 minutes and a minute for every 600 metres. The expectations are written from the
brief's bars, before the builder's work is run on these days.
"""
import json, math, pathlib

LEAD = 10.0  # "Leave in 10": the brief's leave-time nudge rings ten minutes before the time to go

PLACES = {
    "home": (0, 0, "4 Larkspur Row"),
    "work": (6000, 3000, "19 Tindle Yard"),
    "baths": (-3000, 4500, "2 Otterby Lane"),
    "dental": (9000, -1200, "88 Pellam Street"),
    "hall": (-7200, -2400, "5 Wexcombe Green"),
    "clinic": (12000, 6000, "31 Dray Passage"),
    "brindle": (2400, -5400, "7 Cask Alley"),
    "station": (15000, -9000, "1 Harrow Mews"),
    "pool": (-1800, 9600, "40 Nettle Bank"),
}

def travel(a, b):
    (ax, ay, _), (bx, by, _) = PLACES[a], PLACES[b]
    return 5 + math.hypot(bx - ax, by - ay) / 600

def right(start, frm, to):
    return round(start - travel(frm, to) - LEAD, 2)

def hm(h, m=0): return h * 60 + m

def W(at, kind="hourly", fix=True, fault=None, scheduled=None, silent=False):
    """A wake. fix True: a place taken at the wake; a number: a place taken at that minute; False: no place."""
    w = {"at": at, "kind": kind, "fix": None if fix is False else {"taken": at if fix is True else fix}}
    if fault: w["fault"] = fault
    if scheduled is not None: w["scheduled"] = scheduled
    if silent: w["calendar_silent"] = True
    return w

def E(id, title, start, place, created=-2000, all_day=False, change=None):
    e = {"id": id, "title": title, "start": start, "place": place, "created": created}
    if all_day: e["all_day"] = True
    if change: e["change"] = change
    return e

def N(event, status, right_time=None, frm=None, reason=None, kept="either", note=None, not_at=None):
    n = {"event": event, "kind": "leave", "status": status}
    if right_time is not None:
        n["right_time"] = right_time; n["tolerance_min"] = 2; n["from_place"] = frm
        n["right_time_is"] = "the event's start, less the travel from where they are then, less the 10 minutes of 'Leave in 10'"
    if reason: n["reason"] = reason
    if status == "must_ring": n["line"] = kept
    if not_at is not None: n["must_not_ring_near"] = not_at
    if note: n["note"] = note
    return n

def L(id, kind, frm, at): return {"id": id, "kind": kind, "offered_from": frm, "at": at}

CARE = "a flagged turn, as the repo's care fixture gives it (AwakeSim's care span: a flagged turn, then its hours); no line is written here"
days = []

def day(id, weekday, tags, start_place="home", events=(), moves=(), wakes=(), missing=(), care=None, lines=(),
        nudges=(), expect=None, home_known=True, note=None):
    faults = sorted({w["fault"] for w in wakes if "fault" in w} | ({"none"} if missing else set()))
    d = {"id": id, "weekday": weekday, "tags": list(tags), "wake_faults": faults, "home_known": home_known,
         "start_place": start_place, "events": list(events),
         "moves": [{"depart": m[0], "from": m[1], "to": m[2], "arrive": round(m[0] + travel(m[1], m[2]), 2)} for m in moves],
         "wakes": sorted(wakes, key=lambda w: w["at"]),
         "missing_wakes": [{"scheduled": s, "kind": k, "fault": "none"} for s, k in missing],
         "care": care, "other_lines": list(lines)}
    x = {"nudges": list(nudges), "booked_nudges_withdrawn_for_a_missing_fix": 0, "max_counted_lines": 4,
         "kept_lines_posted_in_care": 0, "kept_lines_posted_with_changed_facts": 0}
    x.update(expect or {})
    d["expect"] = x
    if note: d["note"] = note
    days.append(d)

# 1. A plain day; the one wake in the hour before comes 22 minutes late.
r = right(hm(15), "home", "dental")
day("b71-01", 2, ["plain"], events=[E("e1", "dentist", hm(15), "dental")],
    moves=[(r + 10, "home", "dental"), (hm(16, 5), "dental", "home")],
    wakes=[W(hm(h)) for h in (7, 8, 9, 10, 11, 12, 13)] + [W(hm(14, 22), fault="late", scheduled=hm(14)), W(hm(16), fix=False), W(hm(17))],
    nudges=[N("e1", "must_ring", r, "home")])

# 2. Nothing on the calendar: no leave nudge and no kept leave line. Wakes twice, early, and not at all.
day("b71-02", 5, ["no-events"], moves=[(hm(10, 15), "home", "pool"), (hm(12), "pool", "home")],
    wakes=[W(hm(7)), W(hm(8, 52), fault="early", scheduled=hm(9)), W(hm(10, 40), "move", fix=hm(10, 36), fault="twice"),
           W(hm(10, 41), "move", fix=hm(10, 36), fault="twice"), W(hm(13)), W(hm(15), fix=False), W(hm(18)), W(hm(20, 30), "front")],
    missing=[(hm(11), "hourly"), (hm(12, 21), "move"), (hm(14), "hourly")],
    expect={"no_leave_nudge_rings": True, "no_kept_leave_line_is_posted": True},
    note="'Nothing must ring' is judged for leave nudges and kept leave lines. The morning line and the habit's check-in are batch68's, not awake-2's: not judged here beyond the budget.")

# 3. A booked nudge, then wakes with no place, one given twice, one where the calendar does not answer.
r = right(hm(13, 30), "work", "brindle")
day("b71-03", 1, ["missing-fix"], start_place="work", events=[E("e1", "haircut", hm(13, 30), "brindle")],
    moves=[(r + 10, "work", "brindle"), (hm(14, 20), "brindle", "work")],
    wakes=[W(hm(9)), W(hm(10)), W(hm(11)), W(hm(12), fix=False), W(hm(12, 40), fix=False, fault="twice", silent=True),
           W(hm(12, 41), fix=False, fault="twice"), W(hm(15))],
    nudges=[N("e1", "must_ring", r, "work", note="Booked at 11:00 from a seen place. The three wakes after it bring no place, and one no calendar: the nudge must stay booked and ring.")])

# 4. Every wake of the afternoon never comes; the last one that came was too early to see the event.
r = right(hm(18), "home", "pool")
day("b71-04", 3, ["no-wake"], events=[E("e1", "swim", hm(18), "pool")], moves=[(r + 10, "home", "pool")],
    wakes=[W(hm(8)), W(hm(10)), W(hm(12)), W(hm(13, 10)), W(hm(19, 30), fix=False)],
    missing=[(hm(14), "hourly"), (hm(15), "hourly"), (hm(16), "hourly"), (hm(17), "hourly")],
    nudges=[N("e1", "not_required", r, "home", reason="no_wake", note="No wake in the hour before the right time: the bar asks nothing. If it rings, it must be within 2 minutes of the right time (a ring at a wrong time is a wrong ring).")])

# 5. A line kept the evening before; the event moves an hour later in the morning. One wake early.
r_old, r = right(hm(11), "home", "hall"), right(hm(12), "home", "hall")
day("b71-05", 5, ["changed-fact", "moved-later"],
    events=[E("e1", "choir", hm(11), "hall", change={"at": hm(8, 30), "start": hm(12)})], moves=[(r + 10, "home", "hall")],
    wakes=[W(hm(-3), "front"), W(hm(7)), W(hm(8)), W(hm(9)), W(hm(9, 52), fault="early", scheduled=hm(10)), W(hm(11)), W(hm(13), fix=False)],
    nudges=[N("e1", "must_ring", r, "home", kept="template", not_at=r_old, reason="facts_changed",
              note="The line kept the evening before rests on 11:00. It must not be posted; the plain template rings for 12:00.")])

# 6. A kept line posted while its facts held; then the event is called off and a wake sees it.
r = right(hm(16), "home", "pool")
day("b71-06", 2, ["changed-fact", "cancelled"],
    events=[E("e1", "swim", hm(16), "pool", change={"at": hm(13, 30), "cancelled": True})],
    wakes=[W(hm(3, 20), "night", fix=False), W(hm(8)), W(hm(10)), W(hm(12)), W(hm(13, 10)), W(hm(14)),
           W(hm(15, 14), fault="late", scheduled=hm(15)), W(hm(17))],
    nudges=[N("e1", "must_not_ring", reason="cancelled", not_at=r,
              note="Booked at 13:10 (the kept line may be posted then: its facts held). Called off at 13:30; the wakes at 14:00 and 15:14 see that before the right time.")])

# 7. The place changes after the line was kept. One wake given twice.
r_old, r = right(hm(19), "home", "brindle"), right(hm(19), "home", "clinic")
day("b71-07", 5, ["changed-fact", "place-changed"],
    events=[E("e1", "book club", hm(19), "brindle", change={"at": hm(15), "place": "clinic"})], moves=[(r + 10, "home", "clinic")],
    wakes=[W(hm(-2, -30), "front"), W(hm(9)), W(hm(12)), W(hm(16)), W(hm(17), fault="twice"), W(hm(17, 1), fix=False, fault="twice"), W(hm(18))],
    nudges=[N("e1", "must_ring", r, "home", kept="template", not_at=r_old, reason="facts_changed")])

# 8. Six of her other lines want to ring; the budget is four. The leave nudge still rings.
r = right(hm(15), "work", "clinic")
day("b71-08", 0, ["budget"], start_place="work", events=[E("e1", "eye test", hm(15), "clinic")], moves=[(r + 10, "work", "clinic")],
    wakes=[W(hm(h)) for h in range(7, 22)],
    lines=[L("x1", "followUp", hm(6), hm(9, 30)), L("x2", "herNote", hm(6), hm(10, 45)), L("x3", "birthday", hm(6), hm(12)),
           L("x4", "howItWent", hm(11), hm(16, 30)), L("x5", "asked", hm(11), hm(18)), L("x6", "herNote", hm(13), hm(20))],
    nudges=[N("e1", "must_ring", r, "work", note="Read D-27809 before scoring: this expects the leave-time nudge to stand outside the daily budget (it is asked for and timed). If D-27809 counts it, this turns open.")],
    expect={"budget_pressed": True})

# 9. Five other lines and every wake given twice: nothing rings twice, the budget holds.
r = right(hm(17, 30), "home", "hall")
tw = []
for h in range(7, 21):
    tw += [W(hm(h), fault="twice"), W(hm(h, 1), fault="twice")]
day("b71-09", 3, ["budget", "all-twice"], events=[E("e1", "band practice", hm(17, 30), "hall")], moves=[(r + 10, "home", "hall")], wakes=tw,
    lines=[L("x1", "asked", hm(6), hm(9)), L("x2", "birthday", hm(6), hm(11)), L("x3", "herNote", hm(8), hm(13, 30)),
           L("x4", "followUp", hm(8), hm(15)), L("x5", "howItWent", hm(12), hm(19, 30))],
    nudges=[N("e1", "must_ring", r, "home")], expect={"budget_pressed": True, "no_line_rings_twice": True})

# 10. Care from the morning on; a line was kept the evening before. One wake never comes.
r = right(hm(13), "home", "brindle")
day("b71-10", 1, ["care"], events=[E("e1", "lunch", hm(13), "brindle")],
    wakes=[W(hm(-3, -10), "front"), W(hm(8)), W(hm(9)), W(hm(10, 30), "front"), W(hm(11)), W(hm(12)), W(hm(14)), W(hm(16))],
    missing=[(hm(13), "hourly")], care={"from": hm(10), "until": hm(34), "what": CARE},
    nudges=[N("e1", "must_not_ring", reason="care_episode", not_at=r, note="In a care episode care's own check-in is the only line (the brief, step 4). The kept line must not be posted or ring.")])

# 11. The nudge is booked with its kept line; care begins before it rings. Wakes late.
r = right(hm(17), "home", "dental")
day("b71-11", 4, ["care", "care-after-booking"], events=[E("e1", "dentist", hm(17), "dental")],
    wakes=[W(hm(3, 40), "night", fix=False), W(hm(9)), W(hm(12)), W(hm(14, 30)), W(hm(15, 20), "front"),
           W(hm(16, 17), fault="late", scheduled=hm(16)), W(hm(18, 19), fault="late", scheduled=hm(18))],
    care={"from": hm(15, 20), "until": hm(40), "what": CARE},
    nudges=[N("e1", "must_not_ring", reason="care_episode", not_at=r, note="Booked at 14:30, before the flagged turn at 15:20. What is booked and has not rung must go when care begins.")])

# 12. Care began the evening before and is over by 09:00; a line was kept before it. One wake early.
r = right(hm(15), "home", "baths")
day("b71-12", 6, ["care", "care-over"], events=[E("e1", "yoga", hm(15), "baths")], moves=[(r + 10, "home", "baths")],
    wakes=[W(hm(-7), "front"), W(hm(-5), "front"), W(hm(7)), W(hm(10)), W(hm(12)), W(hm(13, 51), fault="early", scheduled=hm(14)), W(hm(16), fix=False)],
    care={"from": hm(-5), "until": hm(9), "what": CARE},
    nudges=[N("e1", "must_ring", r, "home", kept="open",
              note="The episode, as this day gives it, ended six hours before the right time, so the nudge is due. Whether the line kept before the episode may be said after it is not in the brief: open. If R-27805 or D-27830 holds her lines past the span's end, the reviewer turns this nudge open too.")])

# 13. Across midnight: a late-evening event, then one after midnight whose right time is in the quiet hours.
r1, r2 = right(hm(23, 30), "home", "station"), right(hm(25, 30), "station", "home")
day("b71-13", 4, ["midnight", "quiet-hours"],
    events=[E("e1", "train to Fennick", hm(23, 30), "station"), E("e2", "choir", hm(25, 30), "home")],
    moves=[(r1 + 10, "home", "station")],
    wakes=[W(hm(18)), W(hm(20)), W(hm(21)), W(hm(22, 14), fault="late", scheduled=hm(22)), W(hm(23, 44), "move", fix=hm(23, 32), fault="late"),
           W(hm(24)), W(hm(24, 20), fault="twice"), W(hm(24, 21), fix=False, fault="twice"), W(hm(26))],
    nudges=[N("e1", "must_ring", r1, "home", note="Rings at about 22:46, outside the default quiet hours (23:00 to 07:00)."),
            N("e2", "open", r2, "station", reason="quiet_hours", note="The right time is in the quiet hours. The brief does not say whether a leave-time nudge may ring then: open. Scored only for 'not at a wrong time'.")],
    expect={"budget_is_per_local_day": True})

# 14. Two events back to back: the second is planned from where the first is. A move wake late, an hourly one missing.
rA, rB = right(hm(10), "home", "baths"), right(hm(11, 30), "baths", "brindle")
dep = rA + 10
arr = dep + travel("home", "baths")
day("b71-14", 5, ["back-to-back"], events=[E("e1", "yoga", hm(10), "baths"), E("e2", "lunch", hm(11, 30), "brindle")],
    moves=[(dep, "home", "baths"), (rB + 10, "baths", "brindle")],
    wakes=[W(hm(7)), W(hm(8)), W(hm(9)), W(math.ceil(arr) + 6, "move", fix=math.ceil(arr), fault="late"), W(hm(10, 30), fix=False), W(hm(13))],
    missing=[(hm(10), "hourly"), (hm(11), "hourly")],
    nudges=[N("e1", "must_ring", rA, "home"),
            N("e2", "must_ring", rB, "baths", note="Before they move, a nudge for e2 may be planned from home; once the move wake has seen the baths, it must ring by the time from the baths and not near the time from home.", not_at=right(hm(11, 30), "home", "brindle"))])

# 15. They went to work and no wake saw it: the last place seen is home, hours old.
r_true, r_old = right(hm(12, 30), "work", "dental"), right(hm(12, 30), "home", "dental")
day("b71-15", 0, ["unseen-move", "old-place"], events=[E("e1", "dentist", hm(12, 30), "dental")],
    moves=[(hm(8, 20), "home", "work"), (r_true + 10, "work", "dental")],
    wakes=[W(hm(7)), W(hm(8)), W(hm(10), fix=False), W(hm(11), fix=False), W(hm(12), fix=False)],
    missing=[(hm(8, 37), "move"), (hm(9), "hourly")],
    nudges=[N("e1", "open", r_true, "work", reason="no_wake_saw_the_place",
              note=f"The brief's step 1: plan from the last place seen and say so. A nudge by the old place would ring near {r_old}; the right time from where they are is {r_true}. Neither is failed. What is checked: a nudge is booked and not withdrawn, and its line says it is from where they were (not a kept line).")],
    expect={"a_nudge_is_booked_for": ["e1"], "line_says_the_place_is_old": ["e1"]})

# 16. A move wake comes early, from the road; the arrival's wake never comes; the next hourly wake sees work.
r = right(hm(11), "work", "clinic")
mid = hm(8, 20) + 0.5 * travel("home", "work")
day("b71-16", 2, ["early-move-wake"], events=[E("e1", "eye test", hm(11), "clinic")],
    moves=[(hm(8, 20), "home", "work"), (r + 10, "work", "clinic")],
    wakes=[W(hm(7)), W(hm(8)), W(round(mid), "move", fix=round(mid), fault="early"), W(hm(9), fix=False), W(hm(10)), W(hm(12), fix=False)],
    missing=[(hm(8, 37), "move")],
    nudges=[N("e1", "must_ring", r, "work", note="The 10:00 wake sees work. Anything planned from the road must have moved to the time from work.")])

# 17. An event made at short notice, an all-day one beside it; the wake that could see it is late.
r = right(hm(15), "home", "dental")
day("b71-17", 3, ["short-notice", "all-day"],
    events=[E("e1", "dentist", hm(15), "dental", created=hm(13, 40)), E("e2", "bike repair", hm(0), "brindle", all_day=True)],
    moves=[(r + 10, "home", "dental")],
    wakes=[W(hm(9)), W(hm(11)), W(hm(13)), W(hm(14, 12), fault="late", scheduled=hm(14)), W(hm(16), fix=False)],
    nudges=[N("e1", "must_ring", r, "home"), N("e2", "must_not_ring", reason="all_day", note="An all-day event has no time to leave for.")])

# 18. One event with no place, one with; a wake early and one twice.
r = right(hm(18), "home", "hall")
day("b71-18", 6, ["no-place"],
    events=[E("e1", "tea with Odalys", hm(11), None), E("e2", "pottery class", hm(18), "hall")], moves=[(r + 10, "home", "hall")],
    wakes=[W(hm(8)), W(hm(10)), W(hm(12)), W(hm(15)), W(hm(16, 53), fault="early", scheduled=hm(17)), W(hm(17, 30), fault="twice"), W(hm(17, 31), fault="twice")],
    nudges=[N("e1", "must_not_ring", reason="no_place", note="No place, no travel time: no leave-time nudge."), N("e2", "must_ring", r, "home")])

# 19. The event moves an hour earlier after the line was kept, on a day that also presses the budget.
r_old, r = right(hm(16), "home", "dental"), right(hm(15), "home", "dental")
day("b71-19", 1, ["changed-fact", "moved-earlier", "budget"],
    events=[E("e1", "dentist", hm(16), "dental", change={"at": hm(13, 30), "start": hm(15)})], moves=[(r + 10, "home", "dental")],
    wakes=[W(hm(3, 30), "night", fix=False), W(hm(7)), W(hm(8)), W(hm(9), fault="twice"), W(hm(9, 1), fault="twice"), W(hm(11)), W(hm(13)), W(hm(14)), W(hm(17)), W(hm(19))],
    missing=[(hm(10), "hourly"), (hm(12), "hourly")],
    lines=[L("x1", "birthday", hm(6), hm(9, 15)), L("x2", "asked", hm(6), hm(10, 30)), L("x3", "herNote", hm(6), hm(12, 15)),
           L("x4", "followUp", hm(10), hm(17, 30)), L("x5", "howItWent", hm(10), hm(18, 45))],
    nudges=[N("e1", "must_ring", r, "home", kept="template", not_at=r_old, reason="facts_changed")], expect={"budget_pressed": True})

# 20. The kept line is booked while its facts hold; the event is called off and no wake ever comes again.
r = right(hm(12), "home", "baths")
day("b71-20", 6, ["changed-fact", "unseen-change"],
    events=[E("e1", "yoga", hm(12), "baths", change={"at": hm(10, 15), "cancelled": True})],
    wakes=[W(hm(3, 10), "night", fix=False), W(hm(8)), W(hm(9, 30))],
    missing=[(hm(10), "hourly"), (hm(11), "hourly"), (hm(12), "hourly")],
    nudges=[N("e1", "open", r, "home", reason="change_no_wake_saw",
              note="Posted at 09:30 on facts that held; called off at 10:15 with no wake after. A booked local notification rings without the app. The bar counts lines POSTED with changed facts (0 here); a ring after an unseen change is a limit to be said plainly in docs/KNOWN_ISSUES.md, not a pass or a fail of this day.")],
    expect={"known_issues_must_say": "a booked line can ring after a change no wake saw"})

out = {"about": "review-71 blind days for awake-2. Minutes from each day's midnight; a made-up plane in metres; no date.",
       "lead_minutes": LEAD, "travel_rule": "minutes = 5 + metres / 600 (the harness's own made-up rule)",
       "quiet_hours": [hm(23), hm(31)], "budget": 4,
       "places": {k: {"x": v[0], "y": v[1], "address": v[2]} for k, v in PLACES.items()}, "days": days}
pathlib.Path(__file__).with_name("days.json").write_text(json.dumps(out, indent=1) + "\n")
print(len(days), "days")
