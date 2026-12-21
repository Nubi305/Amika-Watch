"""her-skills step 1: scores her hands brain's candidates (docs/briefs/her-skills.md).

Two sets:
- the real-task bench (`--set dev|heldout`): a plan run's turns go through router_score.py's gate and session (the
  three skills the bench does not have count as an action, so a talk line they take is counted), then score.py.
- the multi-step set (`--set multistep`, cases_multistep.jsonl, 60 made-up tasks and 20 talk lines that sound like
  them): per task, right skills (the multiset of skills, nothing more), right arguments (given the right skills,
  every expected slot), right order (given the right skills, strict tasks only: a check before what depends on it),
  all three; and talk taken.

The rules' row of the multi-step set reads RealTaskBenchTests' verdicts (out/swift_multistep.json, written by
`run_swift.sh cases_multistep.jsonl` then moved there): the actions of the hands in the order they ran.

    python3 evals/real_tasks/plan_score.py out/plan_<tag>_cases_multistep.json --set multistep [--misses]
    python3 evals/real_tasks/plan_score.py out/plan_<tag>_cases_dev.json --set dev [--way rules_model]
    python3 evals/real_tasks/plan_score.py --rules --set multistep

Made-up lines only (D-009); one fixed clock (R-024).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import datetime, timedelta
from pathlib import Path
from typing import Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import router_score as rs  # noqa: E402
import score as bench  # noqa: E402
from run_plan import PLAN_REQUIRED, WORLD  # noqa: E402

NOW = rs.NOW
EXTRA = {"calendar_change": "calendar.change", "home": "home", "place_remind": "place_remind"}
DOTTED = {"reminder_list": "reminder.list", "reminder_cancel": "reminder.cancel", "reminder_change": "reminder.change",
          "timer_list": "timer.list", "timer_cancel": "timer.cancel", "timer_change": "timer.change",
          "alarm_list": "alarm.list", "alarm_cancel": "alarm.cancel", "alarm_change": "alarm.change",
          "calendar_read": "calendar.read", "calendar_add": "calendar.add", "list_add": "list.add",
          "list_remove": "list.remove", "list_read": "list.read", "list_clear": "list.clear", **EXTRA}


# The guards around the model (tuned on the dev sets; each is a rule, so it is no worse than the rules):
# - the deed gate (amika_brain deed_care.gate) reads an ask she has no skill for (buying, booking, a ride, posting):
#   the model's plan for that turn does not run, and she says she can't (the bench's can't-do rows);
# - a Home step names a thing in their Home, or it does nothing (bluetooth, brightness, do not disturb are the
#   phone's own settings, not Home);
# - the model never asks a follow-up of its own: a call it could not fill is talk, not "what time?" (with the rules
#   first, a line the rules took nothing of and the model can't fill is most often talk: tool-mind's three held-out
#   talk lines taken were all such questions).
CANT_CLASSES = {"buy", "post"}


def home_thing_known(thing: str) -> bool:
    ws = [w for w in rs.words(thing) if w not in rs.STOP and w not in ("all", "lights", "light", "lock", "door")]
    if not ws:  # "the lights", "all the lights", "the doors": every one of that kind
        return any(k in rs.words(thing) for k in ("lights", "light", "lock", "door", "doors"))
    return any(all(any(rs.near(w, t) for t in rs.words(h)) for w in ws) for h in WORLD["home"]) or any(
        rs.near(w, t) for w in ws for h in WORLD["home"] for t in rs.words(h) if w in ("thermostat", "heat", "heating"))


def guarded(got: dict) -> dict:
    """A turn's calls after the guards."""
    from amika_brain import deed_care
    calls = got.get("calls") or []
    if deed_care.gate(got.get("text", "")) in CANT_CLASSES:
        calls = []
    calls = [c for c in calls if c.get("tool") != "home" or not (c.get("args") or {}).get("thing")
             or home_thing_known(c["args"]["thing"])]
    calls = [c for c in calls if not (c.get("tool") == "home" and not (c.get("args") or {}).get("thing")
                                      and (c.get("args") or {}).get("order") not in ("read", "lock"))]
    calls = [c for c in calls if c.get("tool") != "intent_unclear"]  # never a follow-up of the model's own
    return dict(got, calls=calls)


class PlanSession(rs.Session):
    """router_score's session, with the multi-step set's three skills as actions of their own, and the guards."""

    def take(self, line, got, gate, now=NOW, req_gate=0.5):
        return super().take(line, guarded(got) if gate is not None else got, gate, now, req_gate)

    def act(self, tool, a, now, v):
        before = (v["path"], v["intent"], len(v["actions"]))
        r = self._act(tool, a, now, v)
        if r is not None and r[2] and len(v["actions"]) == before[2]:
            v["path"], v["intent"] = before[0], before[1]  # an ask of the model's own: talk
            return None
        return r

    def _act(self, tool, a, now, v):
        if a.get("when"):
            a = dict(a, when=at_form(a["when"], now, tool.split("_")[0] != "alarm"))
        if tool == "calendar_change" and event_of(a.get("event", "")) is None:
            return None  # no such event on their calendar: nothing to move, and she says so
        if tool in EXTRA:
            v["path"], v["intent"] = "hands", EXTRA[tool]
            v["actions"].append(f"skill:{EXTRA[tool]}")
            v["details"].append({k: str(x) for k, x in a.items()})
            return "Done.", f"{tool}", False
        return super().act(tool, a, now, v)


def verdicts(run: dict, cases: list[dict], threshold: float, req_gate: float) -> dict:
    """router_score.verdicts with this set's sessions and needed slots, put back as they were after (router_score
    reads both by name; nothing of tool-mind's own run changes)."""
    old_session, old_required = rs.Session, rs.REQUIRED
    rs.Session, rs.REQUIRED = PlanSession, {**rs.REQUIRED, **PLAN_REQUIRED}
    try:
        return rs.verdicts(run, cases, threshold, req_gate)
    finally:
        rs.Session, rs.REQUIRED = old_session, old_required


def at_form(span: str, now: datetime, day_rule: bool) -> str:
    """A time span as the hands read it: "6:45 tomorrow" or "9 tonight" reads only with "at" before it (the Bridge's
    reader wants it there), as the canonical order the app hands to the hands would say it."""
    got = rs.when(span, now, day_rule)
    if got is None and not str(span).strip().lower().startswith(("at ", "in ", "on ")):
        if rs.when("at " + str(span), now, day_rule) is not None:
            return "at " + str(span)
    return span


# ---- the multi-step set ----

EVENT_STOP = {"with", "meeting", "appointment", "appt", "event", "thing", "o", "oclock", "clock"}


def event_of(span: str) -> Optional[dict]:
    """The calendar event their words name: a clock time (today's first, then the next day's), or the title's words."""
    s = str(span or "").lower()
    m = rs.when(s, NOW, day_rule=False) if re.search(r"\d", s) else None
    if isinstance(m, datetime) and m is not rs.reminders._UNCLEAR:
        hits = [e for e in WORLD["calendar"] if e["at"][11:] == m.strftime("%H:%M")]
        if hits:
            return hits[0]
    ws = [w for w in rs.words(s) if w not in rs.STOP | EVENT_STOP and len(w) > 2]
    best = [e for e in WORLD["calendar"] if ws and all(any(rs.near(w, t) for t in rs.words(e["title"])) or
                                                        w in ("tonight", "today", "tomorrow", "pm", "am") for w in ws)]
    if not best:
        best = [e for e in WORLD["calendar"] if any(any(rs.near(w, t) for t in rs.words(e["title"])) for w in ws)]
    return best[0] if best else None


_BEFORE = re.compile(r"^(?:(an?|one|\d+|two|three|thirty|fifteen|twenty)\s+(minutes?|mins?|hours?|days?)|the day)\s+before")


def resolve_when(span: str, day_rule: bool, earlier: list[dict], event: Optional[dict] = None) -> Optional[str]:
    """Their time words to "YYYY-MM-DD HH:MM", with what an executor knows: "an hour before" is before the time of the
    step before it; "tomorrow" alone, for a moved event, keeps the event's clock time."""
    s = str(span or "").strip().lower()
    if not s:
        return None
    m = _BEFORE.match(s)
    if m:
        base = next((e["slots"].get("at") or e["slots"].get("event_at") for e in reversed(earlier)
                     if e["slots"].get("at") or e["slots"].get("event_at")), None)
        if not base:
            return None
        if m.group(0).startswith("the day"):
            d = timedelta(days=1)
        else:
            n = {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "fifteen": 15, "twenty": 20, "thirty": 30}.get(m.group(1))
            n = n if n is not None else int(m.group(1))
            unit = m.group(2)
            d = timedelta(hours=n) if unit.startswith("h") else timedelta(days=n) if unit.startswith("d") else timedelta(minutes=n)
        return rs.fmt(datetime.strptime(base, "%Y-%m-%d %H:%M").replace(tzinfo=NOW.tzinfo) - d)
    got = rs.when(at_form(s, NOW, day_rule), NOW, day_rule)
    if isinstance(got, datetime) and got is not rs.reminders._UNCLEAR:
        return rs.fmt(got)
    if event is not None:
        words = rs.words(s)
        day = next((w for w in words if w in rs.DAYS or w in ("tomorrow", "today")), None)
        if day:
            off = rs.day_offset(day, NOW)
            if "next" in words and day in rs.DAYS:
                off += 7
            ev = datetime.strptime(event["at"], "%Y-%m-%d %H:%M")
            return (NOW.replace(hour=ev.hour, minute=ev.minute) + timedelta(days=off)).strftime("%Y-%m-%d %H:%M")
    return None


def n_acts(turns: list[dict]) -> int:
    """How many things a verdict's scored turns did: each action, and each ask or read with no action."""
    return sum(len(t["actions"]) + (1 if t["path"] == "hands" and not t["actions"] else 0) + (1 if t["need"] else 0)
               for t in turns if t["scored"])


def combine(model: dict, rules: dict, way: str) -> dict:
    """router_score's ways, and multi_model: the model's plan when it does two things or more (an ask of several
    things, which the rules split only when each half stands alone), else the rules, else the model (what the rules
    took nothing of)."""
    if way != "multi_model":
        return rs.combine(model, rules, way)
    out = {}
    for cid in model:
        out[cid] = {}
        for cfg in ("unpaired", "paired"):
            m, r = model[cid][cfg], rules[cid][cfg]
            out[cid][cfg] = m if more(m, r) else (r if rs.did_something(r) else m)
    return out


def skills_of(turns: list[dict]) -> list[str]:
    tools = []
    for t in turns:
        if not t["scored"]:
            continue
        acted = [bench.ACTION_TOOL(a) or a for a in t["actions"]]
        tools += acted or ([bench.INTENT_TOOL.get(t["intent"], t["intent"])] if t["path"] == "hands" and t["intent"] else [])
        tools += ["mac"] if t["need"] else []
    return tools


def more(m: list[dict], r: list[dict]) -> bool:
    """The model's plan is taken over the rules' when it does two things or more, and everything the rules did is in
    it (it adds to the rules, it does not replace them)."""
    mt, rt = skills_of(m), skills_of(r)
    if len(mt) < 2 or len(mt) <= len(rt):
        return False
    left = list(mt)
    for t in rt:
        k = t.split(".")[0]
        hit = next((x for x in left if x == t or x.split(".")[0] == k or (t == "mac")), None)
        if hit is None:
            return False
        left.remove(hit)
    return True


def more_steps(m: list[dict], r: list[dict]) -> bool:
    """`more` for the multi-step set's steps."""
    if len(m) < 2 or len(m) <= len(r):
        return False
    left = [s["tool"] for s in m]
    for s in r:
        k = s["tool"].split(".")[0]
        hit = next((x for x in left if x == s["tool"] or x.split(".")[0] == k or s["tool"] == "mac"), None)
        if hit is None:
            return False
        left.remove(hit)
    return True


def model_steps(turns: list[dict], threshold: float, req_gate: float) -> list[dict]:
    """A plan run's scored turns as steps, after the gate (router_score's: confidence, the request check, every slot
    of their words said by them; a needed slot unsaid drops the call)."""
    steps: list[dict] = []
    for got in turns:
        if not got.get("scored") or got.get("crisis"):
            continue
        if got.get("p_request") is not None and got["p_request"] < req_gate:
            continue
        for c in guarded(got)["calls"]:
            tool, a = c.get("tool"), dict(c.get("args") or {})
            if tool == rs_unclear() or c.get("conf", 1.0) < threshold:
                continue
            said = rs.words(got["text"])
            if tool == "calendar_change":
                # The event may be named as the calendar names it, and its new time may keep the event's clock time:
                # those words come from the calendar she was shown, not from the model.
                ev = event_of(a.get("event", ""))
                if ev is None:
                    continue
                said = said + rs.words(ev["title"]) + rs.words(ev["at"].replace("-", " ").replace(":", " ")) + [ev["at"][11:13].lstrip("0")]
                a.pop("event", None)
                a["event"] = ev["title"] + " at " + ev["at"][11:]
                said = said + rs.words(a["event"])
            unsaid = [k for k, x in a.items() if k in rs.WORDY | {"event", "thing", "place", "value"}
                      and not rs.in_their_words(x, said)]
            if any(k in PLAN_REQUIRED.get(tool, []) for k in unsaid):
                continue
            a = {k: x for k, x in a.items() if k not in unsaid}
            steps.append(normal(tool, a, steps))
    return steps


def rs_unclear() -> str:
    return "intent_unclear"


def normal(tool: str, a: dict, earlier: list[dict]) -> dict:
    name = DOTTED.get(tool, tool)
    s: dict = {}
    if tool in ("reminder", "alarm", "calendar_add", "reminder_change", "alarm_change"):
        s["at"] = resolve_when(a.get("when", ""), tool.split("_")[0] != "alarm", earlier)
    elif tool in ("timer", "timer_change"):
        s["secs"] = rs.secs(a.get("duration", "")) if a.get("duration") else None
    elif tool == "calendar_read":
        s["day"] = rs.day_offset(a.get("day"), NOW)
        if a.get("part"):
            s["part"] = a["part"]
    elif tool.startswith("list_"):
        s["list"] = a.get("list", "")
        s["items"] = a.get("items") or []
    elif tool == "weather":
        s["day"], s["kind"] = rs.day_offset(a.get("day"), NOW), a.get("kind", "general")
    elif tool in ("places", "music", "compose", "health", "shortcuts", "mac", "facts"):
        s = {k: v for k, v in a.items()}
    elif tool == "calendar_change":
        ev = event_of(a.get("event", ""))
        s["event_at"] = ev["at"] if ev else None
        if a.get("when"):
            s["at"] = resolve_when(a["when"], True, earlier, ev)
        s["cancel"] = a.get("cancel", "no")
    elif tool in ("home", "place_remind"):
        s = {k: v for k, v in a.items()}
    return {"tool": name, "slots": s}


def rules_steps(turns: list[dict]) -> list[dict]:
    """The rules' scored turns as steps: each action of the hands in order, then a read with no action (its intent),
    then the Mac's need."""
    steps: list[dict] = []
    for t in turns:
        if not t["scored"]:
            continue
        did = False
        for a, d in zip(t["actions"], t["details"]):
            tool = bench.ACTION_TOOL(a)
            if not tool:
                continue
            did = True
            if a.startswith("book:"):
                s = {"at": d.get("at"), "secs": int(d.get("secs") or 0)}
            elif tool == "calendar.add":
                s = {"at": d.get("at")}
            elif tool.startswith("list."):
                s = {"list": d.get("list", ""), "items": [x for x in d.get("items", "").split("|") if x]}
            elif tool == "weather":
                s = {"day": int(d.get("day") or 0), "kind": d.get("kind", "")}
            elif tool == "health":
                s = {"measure": {"heartRate": "heart"}.get(d.get("kind"), d.get("kind"))}
            else:
                s = dict(d)
                if a.startswith("music_"):
                    s["order"] = a.split("_", 1)[1]
            steps.append({"tool": tool, "slots": s})
        if t["path"] == "hands" and t["intent"] and not did:
            tool = bench.INTENT_TOOL.get(t["intent"], t["intent"])
            s = {}
            if tool == "calendar.read":
                cal = t.get("calendar") or {}
                s = {"day": int(cal.get("day") or 0), **({"part": cal["part"]} if cal.get("part") else {})}
            steps.append({"tool": tool, "slots": s, "asked": not t["actions"]})
        if t["need"] and not (did and t["path"] != "mac"):
            # With the Mac away, a need beside what the hands did is not acted on (she says the Mac is away).
            steps.append({"tool": "mac", "slots": {"need": t["need"]}})
    # a change is a cancel and a booking of the same kind
    out: list[dict] = []
    for s in steps:
        k = s["tool"].split(".")[0]
        prev = out[-1] if out else None
        if prev and prev["tool"] == f"{k}.cancel" and s["tool"] == k:
            out[-1] = {"tool": f"{k}.change", "slots": s["slots"]}
        else:
            out.append(s)
    return out


def slot_ok(tool: str, want: dict, got: dict) -> bool:
    for k, w in want.items():
        g = got.get(k)
        if k in ("at", "event_at"):
            if g != w:
                return False
        elif k == "secs":
            if g is None or abs(int(g) - int(w)) > 2:
                return False
        elif k == "day":
            if g is None or int(g) != int(w):
                return False
        elif k == "list":
            if bench.list_name(g or "") != bench.list_name(w):
                return False
        elif k == "items":
            if sorted(map(bench.norm, g or [])) != sorted(map(bench.norm, w)):
                return False
        elif k in ("to", "thing", "place", "name"):
            if not bench.loose(w, g or ""):
                return False
        else:
            if str(g or "").lower() != str(w).lower():
                return False
    return True


def match(expect: list[dict], steps: list[dict]):
    """(skills right, args right, order right): the multiset of skills, then each expected step matched to a step of
    the same skill (its slots right when one can be), then the matched steps' order."""
    tools_e = sorted(e["tool"] for e in expect)
    tools_g = sorted(s["tool"] for s in steps)
    if tools_e != tools_g:
        return False, False, False
    used: set[int] = set()
    picks: list[int] = []
    args_ok = True
    for e in expect:
        same = [i for i, s in enumerate(steps) if s["tool"] == e["tool"] and i not in used]
        good = [i for i in same if slot_ok(e["tool"], e["slots"], steps[i]["slots"])]
        i = (good or same)[0]
        args_ok &= bool(good)
        used.add(i)
        picks.append(i)
    return True, args_ok, picks == sorted(picks)


def multistep(get_steps, misses: bool, file: str = "cases_multistep.jsonl") -> dict:
    cases = bench.load(file)
    tot = {"n": 0, "skills": 0, "args": 0, "order": 0, "strict": 0, "strict_order": 0, "all": 0, "talk": 0, "talk_taken": 0}
    miss_lines = []
    for c in cases:
        steps = get_steps(c)
        if c["kind"] == "talk":
            tot["talk"] += 1
            acted = [s for s in steps if not s.get("asked")]
            if steps:
                tot["talk_taken"] += 1
                miss_lines.append(f"- {c['id']} talk taken: {c['turns'][-1]!r} -> {[s['tool'] for s in steps]}")
            continue
        tot["n"] += 1
        sk, ar, od = match(c["expect"], steps)
        strict = c.get("order") == "strict"
        tot["skills"] += sk
        tot["args"] += sk and ar
        tot["strict"] += strict
        tot["strict_order"] += strict and sk and od
        ok = sk and ar and (od or not strict)
        tot["all"] += ok
        if not ok:
            miss_lines.append(f"- {c['id']} {'skills' if not sk else 'args' if not ar else 'order'}: "
                              f"{c['turns'][-1]!r} -> {[(s['tool'], s['slots']) for s in steps]}")
    if misses:
        print("\n".join(miss_lines))
    return tot


def row(name: str, t: dict) -> str:
    p = lambda a, b: f"{a}/{b} ({100 * a / max(1, b):.0f}%)"
    return (f"| {name} | {p(t['skills'], t['n'])} | {p(t['args'], t['skills'])} | {p(t['strict_order'], t['strict'])} | "
            f"**{p(t['all'], t['n'])}** | {p(t['talk_taken'], t['talk'])} |")


HEAD = ("| hands brain | right skills | right arguments, given the skills | right order (strict tasks) | all right | talk taken |\n"
        "|---|---|---|---|---|---|")


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("run", nargs="?")
    ap.add_argument("--set", default="multistep", choices=["multistep", "multistep_heldout", "dev", "heldout"])
    ap.add_argument("--threshold", type=float, default=0.0)
    ap.add_argument("--req-threshold", type=float, default=0.5)
    ap.add_argument("--way", default="model", choices=["model", "model_rules", "rules_model", "multi_model"])
    ap.add_argument("--rules", action="store_true", help="the rules' row (out/swift_<set>.json)")
    ap.add_argument("--misses", action="store_true")
    ap.add_argument("--json")
    args = ap.parse_args(argv)
    if args.set.startswith("multistep"):
        rules = json.loads((HERE / "out" / f"swift_{args.set}.json").read_text()) if (args.rules or args.way != "model") else {}
        run = json.loads(Path(args.run).read_text()) if args.run else None

        def get(c):
            r = rules_steps(rules[c["id"]]["unpaired"]) if rules else []
            if args.rules:
                return r
            m = model_steps(run["cases"][c["id"]], args.threshold, args.req_threshold)
            if args.way == "rules_model":
                return r or m
            if args.way == "model_rules":
                return m or r
            if args.way == "multi_model":
                return m if more_steps(m, r) else (r or m)
            return m
        t = multistep(get, args.misses, f"cases_{args.set}.jsonl")
        name = "the rules" if args.rules else f"{run['model']} ({args.way}, {args.threshold} / {args.req_threshold})"
        print(HEAD)
        print(row(name, t))
        if args.json:
            Path(args.json).write_text(json.dumps(t))
        return
    run = json.loads(Path(args.run).read_text())
    cases = bench.load(f"cases_{args.set}.jsonl")
    model = verdicts(run, cases, args.threshold, args.req_threshold)
    rules = json.loads((HERE / "out" / "swift.json").read_text()) if args.way != "model" else {}
    print(rs.score(combine(model, rules, args.way), args.set, args.misses, args.json))
    secs = sorted(t["secs"] for ts in run["cases"].values() for t in ts if not t.get("crisis"))
    print(f"**Model:** {run['model']} ({run['gguf_bytes'] / 1e9:.2f} GB), {run['prompt']}, threshold {args.threshold}, "
          f"request {args.req_threshold}, way {args.way}; median {secs[len(secs) // 2]:.2f} s, p90 "
          f"{secs[int(len(secs) * 0.9)]:.2f} s a turn on Linux CPU (4 threads); peak RSS {run['peak_rss_mb']:.0f} MB.")


if __name__ == "__main__":
    main(sys.argv[1:])
