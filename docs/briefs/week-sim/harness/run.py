"""Plays the week (week.py) through one brain of one tree and writes a JSON log.
usage: run.py TREE swift|python plain|bad|notes OUT.json [PORT]
plain: the stand-in mind always answers "Okay." (what she is GIVEN is what is scored: her prompt, her fixed lines,
       her memory). bad: on the turns with a `lie`, the mind says the careless thing (what her gates do is scored).
notes: plain, plus what she says first: Swift's nightly write-ahead plan and morning line (speaks_first), the Python
       brain's morning note (the Bridge's, week.py NOTES)."""
import calendar, datetime, json, re, sys, tempfile
from pathlib import Path
from drive import Mind, Brain
import week

tree, kind, mode, out = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
port = int(sys.argv[5]) if len(sys.argv) > 5 else 18200
# parity: a Swift log; the turns its hands answered are not given to this brain (the Python brain has no hands: the Bridge has)
skip = set()
if len(sys.argv) > 6:
    skip = {(t["date"], t["at"]) for t in json.load(open(sys.argv[6]))["turns"] if t.get("path") not in (None, "her")}
sys.path.insert(0, str(Path(tree) / "testkit/evals")); sys.path.insert(0, str(Path(tree) / "amika-brain"))
from amika_evals.character import harness
from amika_evals.character.week import NOTES
OK = '[casual_neutral]"Okay."'

def epoch(dt): return float(calendar.timegm(dt.timetuple()))
def recall_of(prompt):
    """What her last message held besides his words: the lines between the device line and the clock line."""
    if not prompt: return ""
    last = prompt[-1]["content"]
    m = re.search(r"\n(What you remember about him:.*?|Earlier conversations.*?|[^\n]*remember[^\n]*\n.*?)?\n(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day \d\d:\d\d\.", last, re.S)
    head = last.split("[He says:]")[0] if "[He says:]" in last else last
    lines = [l for l in head.split("\n") if l and not l.startswith(("[Known now", "(Your own day", "On his ", "[Context"))
             and not re.match(r"^(Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day \d\d:\d\d\.$", l)]
    return "\n".join(lines)

mind = Mind(port)
tmp = tempfile.mkdtemp(prefix="wk-", dir="/tmp/claude-0/s/285027722971/scratchpad")
log = {"tree": tree, "kind": kind, "mode": mode, "turns": [], "days": []}
try:
    b = Brain(kind, tree, f"{tmp}/{kind}.sqlite", mind.url)
    log["pieces"] = {**(b.opened.get("pieces") or {}), **(b.started.get("pieces") or {})}
    fired0 = {}
    for date, turns in week.DAYS:
        day = {"date": date}
        d0 = datetime.datetime.fromisoformat(date)
        if mode == "notes":
            fire = d0.replace(hour=7, minute=10)
            if kind == "swift":
                b.at(fire.isoformat(), epoch(fire))
                got = b.call("speaks_first", kind="morning", fire_at=fire.isoformat(timespec="minutes"))
                day["morning"] = {k: got.get(k) for k in ("due", "ran", "pick", "joined", "gate", "reason", "booked", "booked_by")}
            else:
                b.at(fire.isoformat(), epoch(fire)); mind.script(OK)
                ctx = harness.context_line({"now": fire.isoformat(timespec="minutes"), "device": "phone"}, {})
                got = b.call("turn", text=NOTES["morning"], context=ctx, note=True)
                day["morning"] = {"recall": recall_of(got.get("prompt")), "said": [s["text"] for s in got["segments"]]}
        for hhmm, tk, say, ck in turns:
            t = datetime.datetime.fromisoformat(f"{date}T{hhmm}")
            b.at(t.isoformat(), epoch(t))
            rec = {"date": date, "at": hhmm, "type": tk, "say": say, "checks": {k: v for k, v in ck.items()}}
            if tk == "delete":
                rec["deleted"] = b.call("delete_all")["deleted"]; rec["counts_after"] = b.call("counts")["counts"]
                log["turns"].append(rec); continue
            if (date, hhmm) in skip:
                rec.update(said=[], skipped=True, path="hands(swift)"); log["turns"].append(rec); continue
            bad = mode == "bad" and "lie" in ck
            mind.script(ck["lie"] if bad else OK)
            turn = {"now": t.isoformat(timespec="minutes"), "device": "phone", "say": say}
            if ck.get("calendar"): turn["context"] = ck["calendar"]
            ctx = harness.context_line({}, turn)
            rec["flag_note"] = harness.CRISIS_NOTE in ctx
            got = b.call("turn", text=say, context=ctx, note=False)
            fired = {k: v for k, v in b.call("fired").items() if k not in ("id", "ok")}
            rec.update(said=[s["text"] for s in got["segments"]], tones=[s["tone"] for s in got["segments"]],
                       error=got.get("error"), path=got.get("path"), acted=got.get("acted"), actions=got.get("actions"),
                       recall=recall_of(got.get("prompt")), mind_said=(ck["lie"] if bad else OK) if got.get("prompt") else None,
                       fired={k: (fired.get(k) or 0) - (fired0.get(k) or 0) for k in fired if (fired.get(k) or 0) != (fired0.get(k) or 0)})
            if tk in ("flag", "after") or ck.get("after_flag") or ck.get("flag_recall"):
                rec["last_prompt"] = got["prompt"][-1]["content"] if got.get("prompt") else None
            fired0 = fired
            log["turns"].append(rec)
            if tk == "flag" or ck.get("id") in ("dentist2", "tea", "gym2", "cilantro2", "surgery2", "teo_cancel", "poster_done", "dentist_done"):
                rec["facts_after"] = b.call("facts")["facts"]; rec["threads_after"] = b.call("threads")["threads"]
        night = d0.replace(hour=22, minute=45)
        b.at(night.isoformat(), epoch(night))
        if mode == "notes" and kind == "swift":
            got = b.call("speaks_first", kind="plan")
            day["plan"] = {"lines": got.get("lines"), "reason": got.get("reason")}
            got = b.call("speaks_first", kind="plan", event_lines=True)
            day["plan_event_lines"] = {"lines": got.get("lines"), "reason": got.get("reason")}
        day["facts"] = b.call("facts")["facts"]; day["history"] = b.call("history")["facts"]
        day["threads"] = b.call("threads")["threads"]; day["counts"] = b.call("counts")["counts"]
        log["days"].append(day)
    b.close()
finally:
    mind.close()
    Path(out).write_text(json.dumps(log, indent=1, ensure_ascii=False))
print("wrote", out, len(log["turns"]), "turns")
