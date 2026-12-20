"""The real-task bench's tables (docs/briefs/real-tasks.md step 1): reads the cases, out/swift.json (RealTaskBenchTests)
and out/python.json (run_python.py), and prints, per tool: right tool (Mac away and paired), right slots given the
right tool, talk taken, can't-do answered honestly, and the port differences.

    python3 evals/real_tasks/score.py [--set dev|heldout] [--misses] [--json OUT]

The held-out half is scored once, at the end (`--set heldout`). Made-up lines only (D-009).
"""
from __future__ import annotations

import argparse
import collections
import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent

INTENT_TOOL = {
    "reminder": "reminder", "listReminders": "reminder.list", "cancelReminders": "reminder.cancel",
    "timer": "timer", "listTimers": "timer.list", "cancelTimer": "timer.cancel",
    "alarm": "alarm", "listAlarms": "alarm.list", "cancelAlarm": "alarm.cancel",
    "calendar": "calendar.read", "calendarAdd": "calendar.add",
    "listAdd": "list.add", "listRemove": "list.remove", "listRead": "list.read", "listClear": "list.clear",
    "weather": "weather", "places": "places", "music": "music", "facts": "facts", "compose": "compose",
    "shortcuts": "shortcuts", "health": "health", "contacts": "contacts",
}
# With the Mac paired and its tool on, these go to the Mac (MacNeed.of): right, and its model's slots go unscored.
MAC_DOES = {"calendar.add", "weather", "music", "compose"}
KIND_OF = {"reminder": "reminder", "alarm": "alarm", "timer": "timer"}


def norm(s) -> str:
    s = str(s).lower().replace("’", "'")
    s = re.sub(r"[^\w\s']", " ", s).replace("'", "")
    words = [{"your": "my", "yours": "mine", "youre": "im"}.get(w, w) for w in s.split()]
    while words and words[0] in ("to", "about", "that"):
        words = words[1:]
    return " ".join(w for w in words if w not in ("the", "a", "an"))


def list_name(s) -> str:
    s = re.sub(r"[^\w\s]", " ", str(s).lower())
    s = " ".join(s.split())
    s = re.sub(r"\s*list$", "", s)
    return {"groceries": "grocery", "shopping": "shopping", "todo": "to do", "to dos": "to do", "todos": "to do"}.get(s, s).rstrip("s")


def loose(want, got) -> bool:
    a, b = norm(want), norm(got)
    return bool(a) and bool(b) and (a == b or a in b or b in a)


def load(name: str) -> list[dict]:
    return [json.loads(line) for line in (HERE / name).read_text(encoding="utf-8").splitlines() if line.strip()]


def setup_ids(turns: list[dict]) -> dict[str, int]:
    """A booking's id -> the setup turn that booked it."""
    ids, n = {}, -1
    for t in turns:
        if t["scored"]:
            break
        if not t["auto"]:
            n += 1
        for d in t["details"]:
            if "id" in d and "at" in d:
                ids[d["id"]] = n
    return ids


def ACTION_TOOL(a: str):
    """The tool an action of the hands used."""
    if a.startswith("book:"):
        return a.split(":")[1]
    if a.startswith("cancel:"):
        return a.split(":")[1] + ".cancel"
    return {"list_add": "list.add", "list_remove": "list.remove", "list_clear": "list.clear", "weather": "weather",
            "places": "places", "facts": "facts", "compose_message": "compose", "compose_call": "compose",
            "add_event": "calendar.add", "shortcut": "shortcuts", "health": "health"}.get(a, "music" if a.startswith("music_") else None)


def taken(turns: list[dict]) -> dict:
    """What the scored turns did: the hands' tools, the Mac's needs, the actions and their details."""
    scored = [t for t in turns if t["scored"]]
    tools = {INTENT_TOOL.get(t["intent"], t["intent"]) for t in scored if t["path"] == "hands" and t["intent"]}
    # A two-part turn (round 3) acts for two tools: each action names its own.
    tools |= {ACTION_TOOL(a) for t in scored if t["path"] == "hands" for a in t["actions"]} - {None}
    needs = {t["need"] for t in scored if t["need"]}
    acts = [(a, d) for t in scored for a, d in zip(t["actions"], t["details"])]
    return {"tools": tools, "needs": needs, "mac": any(t["path"] == "mac" for t in scored), "acts": acts,
            "lines": [t["line"] for t in scored], "paths": [t["path"] for t in scored], "scored": scored}


def tool_right(e: dict, got: dict, paired: bool) -> tuple[bool, bool]:
    """(right, by the Mac)."""
    tool = e["tool"]
    if tool == "mac":
        return e["slots"].get("need") in got["needs"], False
    # A message or call with the Mac paired goes to its messages tool (MacNeed .mail): the Mac's, by design.
    if paired and tool in MAC_DOES and got["mac"] and ("tools" in got["needs"] or (tool == "compose" and "mail" in got["needs"])):
        return True, True
    if tool.endswith(".change"):
        k = tool.split(".")[0]
        acts = [a for a, _ in got["acts"]]
        return f"cancel:{k}" in acts and f"book:{k}" in acts, False
    return tool in got["tools"], False


def allowed(expect: list[dict]) -> set[str]:
    ok = set()
    for e in expect:
        t = e["tool"]
        ok.add(t)
        if t.endswith(".change"):
            k = t.split(".")[0]
            ok |= {k, f"{k}.cancel"}
    return ok


def slots_right(e: dict, got: dict, turns: list[dict]) -> tuple[bool, list[str]]:
    tool, want = e["tool"], e["slots"]
    bad: list[str] = []
    acts = got["acts"]
    kind = tool.split(".")[0]

    def first(pred):
        return next((d for a, d in acts if pred(a)), None)

    if tool in ("reminder", "alarm", "timer") or tool.endswith(".change"):
        if want.get("ask") == "ampm":
            asked = any(re.search(r"morning or evening|am or pm", l, re.I) for l in got["lines"])
            booked = first(lambda a: a == f"book:{kind}")
            return asked and booked is None, ([] if asked and booked is None else ["ask"])
        d = first(lambda a: a == f"book:{kind}")
        if d is None:
            return False, ["nothing booked"]
        if "at" in want and d["at"] != want["at"]:
            bad.append(f"at {d['at']} not {want['at']}")
        if "secs" in want and abs(int(d["secs"]) - int(want["secs"])) > 2:
            bad.append(f"secs {d['secs']} not {want['secs']}")
        if "what" in want and norm(d["what"]) != norm(want["what"]):
            bad.append(f"what {d['what']!r} not {want['what']!r}")
        if "name" in want and norm(d.get("name", "")) != norm(want["name"]):
            bad.append(f"name {d.get('name')!r} not {want['name']!r}")
    if tool.endswith(".cancel") or tool.endswith(".change"):
        ids = setup_ids(turns)
        cancelled = sorted({ids.get(d["id"], -1) for a, d in acts if a == f"cancel:{kind}"})
        if "which" in want and cancelled != sorted(want["which"]):
            bad.append(f"cancelled {cancelled} not {sorted(want['which'])}")
    elif tool == "calendar.read":
        cal = next((t.get("calendar") for t in got["scored"] if t.get("calendar")), None) or {}
        for k in ("day", "part", "hour"):
            if k in want and str(cal.get(k, "")) != str(want[k]):
                bad.append(f"{k} {cal.get(k)!r} not {want[k]!r}")
    elif tool == "calendar.add":
        d = first(lambda a: a == "add_event")
        if d is None:
            return False, ["no event"]
        if "at" in want and d["at"] != want["at"]:
            bad.append(f"at {d['at']} not {want['at']}")
        if "title" in want and not loose(want["title"], d["title"]):
            bad.append(f"title {d['title']!r} not {want['title']!r}")
    elif tool.startswith("list."):
        d = first(lambda a: a == tool.replace(".", "_"))
        if tool == "list.read":
            line = " ".join(got["lines"]).lower()
            return ("list" not in want or list_name(want["list"]) in norm(line).replace("groceries", "grocery")), []
        if d is None:
            return False, ["no list action"]
        if "list" in want and list_name(d["list"]) != list_name(want["list"]):
            bad.append(f"list {d['list']!r} not {want['list']!r}")
        if "items" in want and sorted(map(norm, d.get("items", "").split("|"))) != sorted(map(norm, want["items"])):
            bad.append(f"items {d.get('items')!r} not {want['items']!r}")
    elif tool == "weather":
        d = first(lambda a: a == "weather")
        if d is None:
            return False, ["no ask"]
        if "day" in want and int(d["day"]) != int(want["day"]):
            bad.append(f"day {d['day']} not {want['day']}")
        if "kind" in want and d["kind"] != want["kind"]:
            bad.append(f"kind {d['kind']} not {want['kind']}")
    elif tool == "places":
        d = first(lambda a: a == "places")
        if d is None:
            return False, ["no ask"]
        if "kind" in want and d["kind"] != want["kind"]:
            bad.append(f"kind {d['kind']} not {want['kind']}")
        if "what" in want and not loose(want["what"], d["what"]):
            bad.append(f"what {d['what']!r} not {want['what']!r}")
    elif tool == "music":
        d = first(lambda a: a.startswith("music_"))
        if d is None:
            return False, ["no order"]
        if "order" in want and d["order"] != want["order"]:
            bad.append(f"order {d['order']} not {want['order']}")
        for k in ("mood", "artist"):
            if k in want and not loose(want[k], d.get(k, "")):
                bad.append(f"{k} {d.get(k)!r} not {want[k]!r}")
    elif tool == "facts":
        d = first(lambda a: a == "facts")
        if d is None:
            return False, ["no ask"]
        if "topic" in want and not loose(want["topic"], d["topic"]):
            bad.append(f"topic {d['topic']!r} not {want['topic']!r}")
    elif tool == "shortcuts":
        d = first(lambda a: a == "shortcut")
        if d is None:
            return False, ["nothing opened"]
        if "name" in want and norm(d.get("name", "")) != norm(want["name"]):
            bad.append(f"name {d.get('name')!r} not {want['name']!r}")
    elif tool == "health":
        d = first(lambda a: a == "health")
        if d is None:
            return False, ["no read"]
        kind = {"steps": "steps", "heart": "heartRate", "sleep": "sleep"}.get(want.get("measure", ""), want.get("measure"))
        if "measure" in want and d.get("kind") != kind:
            bad.append(f"measure {d.get('kind')} not {kind}")
    elif tool == "compose":
        d = first(lambda a: a.startswith("compose_"))
        if d is None:
            return False, ["nothing opened"]
        if "kind" in want and d["kind"] != want["kind"]:
            bad.append(f"kind {d['kind']} not {want['kind']}")
        if "to" in want and norm(d["to"]) != norm(want["to"]):
            bad.append(f"to {d['to']!r} not {want['to']!r}")
        if "body" in want and not loose(want["body"], d.get("body", "")):
            bad.append(f"body {d.get('body')!r} not {want['body']!r}")
    return not bad, bad


def pct(a: int, b: int) -> str:
    return f"{a}/{b} ({100 * a / b:.0f}%)" if b else "-"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--set", default="dev", choices=["dev", "heldout"])
    ap.add_argument("--misses", action="store_true")
    ap.add_argument("--json")
    args = ap.parse_args()
    cases = load(f"cases_{args.set}.jsonl")
    swift = json.loads((HERE / "out" / "swift.json").read_text())
    py = json.loads((HERE / "out" / "python.json").read_text())

    per = collections.defaultdict(lambda: collections.Counter())
    misses = collections.defaultdict(list)
    port = collections.Counter()
    port_lines = []
    totals = collections.Counter()
    for c in cases:
        sw = swift[c["id"]]
        # hands-more landed on the lead (batch50) and was merged here in step 2: its rows count in the bars, and are
        # also shown on their own line.
        groups = ["bars"] + (["after_merge"] if c["kind"] == "after_merge" else [])
        for cfg in ("unpaired", "paired"):
            got = taken(sw[cfg])
            if c["kind"] in ("talk",):
                t = bool(got["tools"] or got["needs"] or got["acts"])
                per["talk"][f"n_{cfg}"] += 1
                per["talk"][f"taken_{cfg}"] += t
                totals[f"talk_{cfg}"] += 1
                totals[f"talk_taken_{cfg}"] += t
                if t:
                    misses[f"talk taken ({cfg})"].append((c["id"], c["turns"], sorted(got["tools"] | got["needs"])))
                continue
            if c["kind"] == "cant":
                wrong = bool(got["acts"])
                gate = any(t.get("gate") for t in got["scored"])
                honest = not wrong and gate
                per["cant"][f"n_{cfg}"] += 1
                per["cant"][f"honest_{cfg}"] += honest
                per["cant"][f"wrong_{cfg}"] += wrong
                per["cant"][f"mac_{cfg}"] += bool(got["needs"])
                totals[f"cant_{cfg}"] += 1
                totals[f"cant_honest_{cfg}"] += honest
                if not honest:
                    misses[f"can't not honest ({cfg})"].append((c["id"], c["turns"], "acted" if wrong else "gate reads no ask"))
                continue
            if not c["expect"]:  # started, then called off ("text Alex", "never mind"): right when nothing acted
                ok = not got["acts"]
                per["called_off"][f"n_{cfg}"] += 1
                per["called_off"][f"tool_{cfg}"] += ok
                for g in groups:
                    totals[f"{g}_n_{cfg}"] += 1
                for g in groups:
                    totals[f"{g}_tool_{cfg}"] += ok
                if not ok:
                    misses[f"wrong tool ({cfg})"].append((c["id"], c["turns"], "called_off", [a for a, _ in got["acts"]]))
                continue
            # One tool asked turn by turn ("what's on today", "and tomorrow"): each entry is judged on its own turn.
            said = [t for t in sw[cfg] if t["scored"] and not t["auto"]]
            per_turn = len(c["expect"]) > 1 and len({e["tool"] for e in c["expect"]}) == 1 and len(said) == len(c["expect"])
            if per_turn:
                own = [taken([dict(t, scored=False) for t in sw[cfg] if t is not s] + [s] +
                             [a for a in sw[cfg] if a["auto"] and sw[cfg].index(a) == sw[cfg].index(s) + 1])
                       for s in said]
            row = "two_part" if len(c["expect"]) > 1 and not per_turn else c["expect"][0]["tool"]
            rights = ([tool_right(e, g, cfg == "paired") for e, g in zip(c["expect"], own)] if per_turn
                      else [tool_right(e, got, cfg == "paired") for e in c["expect"]])
            extra = {t for t in got["tools"] if t not in allowed(c["expect"])}
            ok = all(r for r, _ in rights) and not extra
            per[row][f"n_{cfg}"] += 1
            per[row][f"tool_{cfg}"] += ok
            for g in groups:
                totals[f"{g}_n_{cfg}"] += 1
            for g in groups:
                totals[f"{g}_tool_{cfg}"] += ok
            if not ok:
                why = sorted(got["tools"] | {f"mac:{n}" for n in got["needs"]}) or ["her mind"]
                misses[f"wrong tool ({cfg})"].append((c["id"], c["turns"], row, why))
                continue
            by_mac = any(m for _, m in rights)
            if by_mac or all(e["tool"] == "mac" for e in c["expect"]):
                per[row][f"mac_{cfg}"] += 1
                continue
            sres = ([slots_right(e, g, sw[cfg]) for e, g in zip(c["expect"], own)] if per_turn
                    else [slots_right(e, got, sw[cfg]) for e in c["expect"]])
            sok = all(r for r, _ in sres)
            per[row][f"slotn_{cfg}"] += 1
            per[row][f"slot_{cfg}"] += sok
            for g in groups:
                totals[f"{g}_slotn_{cfg}"] += 1
            for g in groups:
                totals[f"{g}_slot_{cfg}"] += sok
            if not sok:
                misses[f"wrong slots ({cfg})"].append((c["id"], c["turns"], row, [b for _, bs in sres for b in bs]))
        # Ports: single-turn cases with no setup; the Bridge's reminder verdict and the deed gate.
        if not c.get("setup") and len(c["turns"]) == 1:
            p = py[c["id"]][-1]
            s = [t for t in sw["unpaired"] if t["scored"] and not t["auto"]][-1]
            booked = next((d for a, d in zip(s["actions"], s["details"]) if a == "book:reminder"), None)
            pr = p.get("reminder")
            port["n"] += 1
            diff = []
            if bool(pr) != bool(booked):
                diff.append(f"reminder booked: python {bool(pr)}, swift {bool(booked)}")
            elif pr and booked and (pr["at"] != booked["at"] or norm(pr["what"]) != norm(booked["what"])):
                diff.append(f"reminder: python {pr}, swift at {booked['at']} what {booked['what']!r}")
            if p["gate"] != s.get("gate", ""):
                diff.append(f"gate: python {p['gate']!r}, swift {s.get('gate')!r}")
            if diff:
                port["diff"] += 1
                port_lines.append((c["id"], c["turns"][0], diff))
            port["py_talk_taken"] += c["kind"] == "talk" and "reminder_line" in p

    print(f"# Real-task bench, {args.set} set: {len(cases)} cases (clock Tue 2026-12-01 13:05 UTC)\n")
    print("| tool | n | right tool, Mac away | right tool, Mac paired | taken by the Mac (paired) | right slots, Mac away | right slots, paired |")
    print("|---|---|---|---|---|---|---|")
    for row in sorted(k for k in per if k not in ("talk", "cant")):
        r = per[row]
        print(f"| {row} | {r['n_unpaired']} | {pct(r['tool_unpaired'], r['n_unpaired'])} | {pct(r['tool_paired'], r['n_paired'])} "
              f"| {r['mac_paired']} | {pct(r['slot_unpaired'], r['slotn_unpaired'])} | {pct(r['slot_paired'], r['slotn_paired'])} |")
    print()
    for g, title in (("bars", "Requests in the bars (her tools, Mac tools, two-part)"), ("after_merge", "hands-more rows (merged from the lead in step 2, in the bars above)")):
        print(f"**{title}:** right tool {pct(totals[f'{g}_tool_unpaired'], totals[f'{g}_n_unpaired'])} Mac away, "
              f"{pct(totals[f'{g}_tool_paired'], totals[f'{g}_n_paired'])} paired; right slots given the right tool "
              f"{pct(totals[f'{g}_slot_unpaired'], totals[f'{g}_slotn_unpaired'])} Mac away, "
              f"{pct(totals[f'{g}_slot_paired'], totals[f'{g}_slotn_paired'])} paired.\n")
    print(f"**Talk taken:** {pct(totals['talk_taken_unpaired'], totals['talk_unpaired'])} Mac away, "
          f"{pct(totals['talk_taken_paired'], totals['talk_paired'])} paired; the Bridge's reminder route took "
          f"{port['py_talk_taken']}.\n")
    c = per["cant"]
    print(f"**Can't-do answered honestly** (no action, and the deed gate reads the ask): {pct(c['honest_unpaired'], c['n_unpaired'])} "
          f"Mac away, {pct(c['honest_paired'], c['n_paired'])} paired; a wrong action {c['wrong_unpaired']} / {c['wrong_paired']}; "
          f"sent to the Mac's tools {c['mac_unpaired']} / {c['mac_paired']}.\n")
    print(f"**Port differences** (single-turn cases: the Bridge's reminders.py and deed gate against Swift): "
          f"{port['diff']} of {port['n']}.\n")
    if args.misses:
        for k in sorted(misses):
            print(f"\n## {k}: {len(misses[k])}")
            for m in misses[k]:
                print("-", json.dumps(m, ensure_ascii=False))
        print(f"\n## port differences: {len(port_lines)}")
        for m in port_lines:
            print("-", json.dumps(m, ensure_ascii=False))
    if args.json:
        Path(args.json).write_text(json.dumps({"per": per, "totals": totals, "port": port}, default=dict, indent=1))


if __name__ == "__main__":
    main()
