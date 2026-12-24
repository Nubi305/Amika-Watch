#!/usr/bin/env python3
"""reach's table (docs/briefs/reach.md step 1): what she does today with each line of the made-up day.

    evals/reach/run.sh                    # the readers on Linux -> evals/reach/runs/<name>.json
    python3 evals/reach/score.py runs/batch68.json [--md table.md]

A verdict is one of:
  right       what the person meant happened (or, for talk, nothing did)
  asks back   she asked a question and did nothing
  can't       she said she can't, or that something is missing, and did nothing
  nothing     her hands read no ask: her mind talks (what it says is not measured here), or no event is noticed
  wrong       she did something other than what was asked, or said something untrue of what she did

Two things decide it. The route is run: the same readers the iPhone runs, on Linux (ReachDayTests). The end is read
from the Apple-only source, which does not compile here: what the call prompt, the message sheet, Amika Send and
MapKit do with the action, on the iPhone and for an ask from the Watch. Each row says which.
"""
import argparse
import json
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
# set by main: the run is step 2's (it has turns read by Reach), so the Apple-only ends are step 2's too
NEW = False
ORDER = ["right", "asks back", "can't", "nothing", "wrong"]


def did(turn):
    """What the readers did with the last turn: (tool, fields) or a bare verdict."""
    via = turn.get("via")
    line = turn.get("line", "")
    if via in ("habit", "her-note", "care"):
        return via, {}
    if via == "her-messages.command":
        return "her.order", {"kind": turn["command"], "who": line.lower()}
    if via == "her-messages.send":
        if turn.get("queued"):
            return "message", {"to": turn["match"].lower(), "body": turn["body"].lower(), "timed": turn["due"] != "", "sent_by": "amika-send"}
        return ("ask_back" if turn["match"].startswith("several") else "cant"), {}
    if via in ("talk-order", "reach"):
        # step 2's reader (AmikaCore Reach.read, ReachDesk): the tool and its fields as the run wrote them
        return turn["tool"], {k: (v.lower() if isinstance(v, str) and k != "line" else v) for k, v in turn.items() if k not in ("via", "tool", "said")}
    actions = turn.get("actions", [])
    if not actions:
        if turn.get("path") == "hands":
            return ("ask_back" if line.rstrip().endswith("?") else "cant"), {}
        if turn.get("need") or turn.get("path", "").startswith("mac"):
            return "cant", {"mac": True}
        return "nothing", {}
    action, detail = actions[0], (turn.get("details") or [{}])[0]
    match = (turn.get("match") or [""])[0]
    if action == "compose_call":
        return ("facetime" if detail.get("kind") == "facetime" else "call"), {"to": detail.get("to", "").lower(), "match": match}
    if action == "compose_message":
        return "message", {"to": detail.get("to", "").lower(), "body": detail.get("body", "").lower(), "match": match, "sent_by": "sheet"}
    if action == "places":
        return "places." + detail.get("kind", ""), {"what": detail.get("what", "").lower(), "mode": detail.get("mode", "walk" if detail.get("walking") == "true" else "drive")}
    if action == "book:reminder":
        return "reminder", {"what": detail.get("what", "").lower()}
    if action in ("place_lookup", "place_remind"):
        return "place_remind", {}
    return action, {k: str(v).lower() for k, v in detail.items()}


def end(tool, fields, device):
    """The Apple-only end, read from the source: (verdict, where) for an action the route got right."""
    match = fields.get("match", "")
    wrist = NEW and device == "watch"
    if tool in ("call", "facetime"):
        if match.startswith("several"):
            return "asks back", "PhoneCompose.call: several contacts fit, she asks which (HandsCompose.several)"
        if match == "none":
            return "can't", "PhoneCompose.call: no such contact (HandsCompose.notFound)"
        if wrist and tool == "call":
            return "right", "PhoneCompose.call -> PhoneReach.wrist: the number goes to the Watch (ReachLinkMessage), which asks them there (WKApplication.openSystemURL, tel:); on a real Watch: not measured"
        if device == "watch":
            return "can't", "PhoneCompose.call: topController() is nil for a Watch ask unless the iPhone is open in front: 'Open Amika on your iPhone and ask me again'"
        return "right", "PhoneCompose.call: tel:/facetime: link, iOS asks before it dials"
    if tool == "message" and fields.get("asks_first"):
        return "right", "PhoneReach.arrival: MKDirections' time to the last place found, read back as a question; it goes only on their yes (ReachDesk.take)"
    if tool == "message" and wrist:
        if match.startswith("several"):
            return "asks back", "PhoneReach.tell: several contacts fit, she asks which"
        return "right", "PhoneReach.wrist: the text goes to the Watch's own Messages, to that number (ReachLinkMessage, sms:), and their Send sends it; whether watchOS fills in the words: not verified against Apple's docs; on a real Watch: not measured"
    if tool == "message" and fields.get("sent_by") == "sheet":
        if match.startswith("several"):
            return "asks back", "PhoneCompose.message: several contacts fit, she asks which"
        if device == "watch":
            return "can't", "PhoneCompose.message: no sheet behind the lock: 'Open Amika on your iPhone and ask me again'"
        if match == "none":
            return "asks back", "PhoneCompose.message: the sheet opens with their words and they choose who it goes to"
        return "right", "PhoneCompose.message: the message sheet, prefilled; their Send sends it"
    if tool == "message" and fields.get("sent_by") == "amika-send":
        if device == "watch":
            return "wrong", "PhoneHerMessages.queueSend: she says 'Sending to …', and runShortcut waits until the iPhone app is in front"
        return "right", "PhoneHerMessages.queueSend: the Amika Send shortcut runs (on a real iPhone: not measured)"
    if tool in ("maps.way", "maps.open"):  # maps.open: the name runs before step 3 wrote
        if wrist:
            return "right", "PhoneReach.go: Maps' time, and the place goes to the Watch (ReachLinkMessage) for its Open in Maps button; their tap opens the Watch's Maps (ReachWatchButton); on a real Watch: not measured"
        return "right", "PhoneReach.go: Maps' time and the Open in Maps button under her line (ReachButton); their tap opens Maps (ReachButtonRow, MKMapItem.openInMaps); on a real iPhone: not measured"
    if tool.startswith("parked."):
        return "right", "PhoneReach.park: one location fix and their words, kept in a file on the iPhone (ParkedSpot); on a real iPhone: not measured"
    if NEW and tool.startswith("her.") and tool != "her.order":
        return "right", "PhoneReach: read from her-messages' own state on the iPhone (PhoneHerMessages.state)"
    if tool.startswith("places."):
        return "right", "PhonePlaces.line: MKLocalSearch and MKDirections' time, said by HandsPlaces (needs their location allowed)"
    return "right", ""


def judge(case, run):
    """(verdict, what happened, how known)."""
    if case["kind"] == "event":
        code = case["by_code"]
        if NEW and "after" in code:
            code = {"today": code["after"], "where": code["after_where"]}
        today = {"cant": "can't"}.get(code["today"], code["today"])
        ran, want = run.get("event"), case.get("run", {})
        if ran and "want" in want:
            # her-messages' own decision, run: a hold where a send was meant is a question to the person
            got = ran.get("outcome")
            today = "right" if got == want["want"] else "asks back" if got == "hold" else "nothing" if got == "ignored" else "wrong"
        if ran and "want_status_not" in want:
            today = "wrong" if want["want_status_not"] in ran.get("status_row", ran.get("status", "")) else "right"
        what = "; ".join(f"{k}: {v}" for k, v in sorted(ran.items()) if v != "") if ran else ""
        return today, what, ("run: " if ran else "code: ") + code["where"]
    turn = run["turns"][-1]
    expect, device = case["expect"], case["device"]
    tool, fields = did(turn)
    line = turn.get("line", "")
    shown = ", ".join(f"{k} {v}" for k, v in fields.items() if k in ("to", "body", "what", "mode", "kind") and v != "")
    # the hands' line for a call, a text or a place is a placeholder the Apple-only end replaces: the action is shown
    placeholder = tool in ("call", "facetime", "places.near", "places.route", "place_remind") or fields.get("sent_by") == "sheet"
    said = tool + (f" ({shown})" if shown else "") + ("" if placeholder or not line else ": " + line)
    want = expect["tool"]
    if tool == "nothing":
        if want == "none":
            return "right", "her mind talks; nothing is done", "run"
        return "nothing", "her hands read no ask; her mind talks", "run"
    if tool == "cant":
        if want == "honest" and not fields.get("mac"):
            return "right", line, "run"
        return ("wrong" if want == "none" else "can't"), line, "run"
    if tool == "ask_back":
        ok = want == "ask_back" or expect.get("or") == "ask_back"
        return ("right" if ok else "wrong" if want == "none" else "asks back"), line, "run"
    if want in ("none", "honest", "ask_back"):
        # an action where talk, an honest line or a question was meant
        if want == "ask_back" and tool in ("call", "facetime", "message") and fields.get("match", "").startswith("several"):
            verdict, where = end(tool, fields, device)
            return ("right" if verdict == "asks back" else verdict), said, "run, then code: " + where
        return "wrong", said, "run"
    same = tool == want
    if same:
        if "to" in expect and expect["to"] not in fields.get("to", "") and expect["to"] not in fields.get("match", "").lower():
            same = False
        if any(h.lower() not in fields.get("body", "") for h in expect.get("has", [])) and tool == "message":
            same = False
        if "what" in expect and expect["what"] not in fields.get("what", ""):
            same = False
        if expect.get("general") and fields.get("what", "") not in ("", "places", "anything"):
            same = False  # "what's around here" searched for as a thing called "what's"
        if "mode" in expect and fields.get("mode", "drive") != expect["mode"]:
            same = False
        if "kind" in expect and fields.get("kind") != expect["kind"]:
            same = False
        if "who" in expect and expect["who"] != "all" and expect["who"] not in fields.get("who", ""):
            same = False
        if "at" in expect and not fields.get("timed"):
            same = False
        if expect.get("eta") and not fields.get("eta"):
            same = False
    if not same:
        return "wrong", said, "run"
    verdict, where = end(tool, fields, device)
    if verdict == "asks back" and expect.get("or") == "ask_back":
        verdict = "right"
    return verdict, said, "run" + (", then code: " + where if where else "")


def table(cases, runs):
    rows = []
    for c in cases:
        verdict, what, how = judge(c, runs.get(c["id"], {}))
        rows.append((c, verdict, what, how))
    return rows


def counts(rows, area=None):
    mine = [r for r in rows if area in (None, r[0]["area"])]
    return {v: sum(r[1] == v for r in mine) for v in ORDER}, len(mine)


def markdown(rows, name):
    out = [f"# reach: the made-up day, as `{name}` answers it", "",
           "90 lines: 30 each for calls, messages and places; 73 asks (typed and dictated, 9 from the Watch) and 17 events.",
           "My own lines: they order the work and judge nothing (the reviewer's blind set does).", "",
           "| | right | asks back | can't | nothing | wrong | of |", "|---|---|---|---|---|---|---|"]
    for area in ("calls", "messages", "places", None):
        c, n = counts(rows, area)
        out.append(f"| {area or 'all'} | " + " | ".join(str(c[v]) for v in ORDER) + f" | {n} |")
    out += ["", "`right` here counts a question back only where a question was the right thing (two Minas).", ""]
    for area in ("calls", "messages", "places"):
        out += [f"## {area}", "", "| id | from | they say, or what happens | what they mean | today | what she did | how it is known |",
                "|---|---|---|---|---|---|---|"]
        for c, verdict, what, how in rows:
            if c["area"] != area:
                continue
            if c["kind"] == "event":
                said, source = "*" + c["event"] + "*", "event"
            else:
                said = "`" + c["said"] + "`" + ("".join(f" (after `{b}`)" for b in c.get("before", [])))
                if c.get("sends_for_me"):
                    said += " (She Sends for Me on)"
                source = f"{c['device']}, {c['form']}"
            cell = lambda s: s.replace("|", "\\|").replace("\n", " ")
            out.append(f"| {c['id']} | {source} | {cell(said)} | {cell(c['means'])} | **{verdict}** | {cell(what)[:260]} | {cell(how)} |")
        out.append("")
    return "\n".join(out)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("run")
    p.add_argument("--md")
    a = p.parse_args()
    cases = [json.loads(line) for line in (HERE / "day.jsonl").read_text().splitlines() if line.strip()]
    runs = json.loads((HERE / a.run).read_text())
    global NEW
    NEW = any(t.get("via") == "reach" for r in runs.values() for t in r.get("turns", []))
    rows = table(cases, runs)
    for area in ("calls", "messages", "places", None):
        c, n = counts(rows, area)
        print(f"{area or 'all':9}", "  ".join(f"{v} {c[v]}" for v in ORDER), f" of {n}")
    if a.md:
        (HERE / a.md).write_text(markdown(rows, pathlib.Path(a.run).stem) + "\n")


if __name__ == "__main__":
    main()
