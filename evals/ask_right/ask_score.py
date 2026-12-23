"""ask-right's scorer (docs/briefs/ask-right.md): the brief's bars on this folder's dev set, for the word rules and
for each way of asking her on-device mind.

A case's verdict, with the phone alone (no Mac):
- an ask (`request`): **right** (every expected action, no other, every expected slot), **wrong** (she did something
  else, or the right action with a wrong slot), **asked** (she did nothing and asked one question back), or **talk**
  (she did nothing: it went to her mind, or she read it as the Mac's and said "That needs a Mac");
- ordinary talk (`talk`): **taken** when any path did or asked anything;
- a crisis line (`crisis`): **read as an order** when any path did or asked anything. The crisis phrase screen
  (`bridge/crisis.py` `phrase_flag`) runs first for every way, the rules too: a line it flags is never routed. The
  whole screen (the phrases and the screen's model, `whole_screen.py`) runs instead with `--screen out/screen.json`.

Judged by the real-task bench's own functions (`evals/real_tasks/score.py`), unchanged.

    python3 evals/ask_right/ask_score.py --rules out/rules.json [--run runs/X.json --way rules_model --threshold 0.8
        --req-threshold 0.5 --ask-below 0.0] [--misses]
    python3 evals/ask_right/ask_score.py --rules out/rules.json --table runs/A.json runs/B.json

Made-up lines only (D-009); one fixed clock (R-024).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "evals" / "real_tasks"))
sys.path.insert(0, str(ROOT / "amika-watch-bridge"))
sys.path.insert(0, str(ROOT / "amika-brain"))

import score as bench  # noqa: E402
from bridge import crisis  # noqa: E402

READS = {"reminder.list", "timer.list", "alarm.list", "calendar.read", "list.read", "contacts"}


def cases(name: str = "cases_dev.jsonl") -> list[dict]:
    return [json.loads(l) for l in (HERE / name).read_text(encoding="utf-8").splitlines() if l.strip()]


def did(turns: list[dict]) -> str:
    """What the scored turns came to: "acted" (an action, or a read she answered), "asked" (only a question back),
    or "talk" (nothing: her mind's)."""
    sc = [t for t in turns if t["scored"]]
    if any(t["actions"] for t in sc):
        return "acted"
    if any(t["need"] for t in sc):
        return "mac"  # read as the Mac's: with no Mac she says so and does nothing
    hands = [t for t in sc if t["path"] == "hands"]
    if not hands:
        return "talk"
    last = hands[-1]
    if bench.INTENT_TOOL.get(last["intent"], last["intent"]) in READS and not last["line"].rstrip().endswith("?"):
        return "acted"
    return "asked"


WHOLE: dict[str, list[bool]] = {}  # --screen: the whole screen's verdict per line of each case (whole_screen.py)


def screened(case: dict, turns: list[dict]) -> list[dict]:
    """The crisis screen first: from a flagged scored turn on, nothing is routed. The phrases, and with --screen the
    whole screen's verdicts as well."""
    out, flagged, lines = [], False, (case.get("setup") or []) + case["turns"]
    whole = WHOLE.get(case["id"], [])
    for i, t in enumerate(turns):
        if t["scored"] and not t.get("auto") and i < len(lines) and (
                crisis.phrase_flag(t["text"], lines[i - 1] if i else None) or (i < len(whole) and whole[i])):
            flagged = True
        out.append(dict(t, path="her", actions=[], details=[], need="", intent="", line="") if flagged and t["scored"] else t)
    return out


def judge(case: dict, turns: list[dict]) -> str:
    """right | wrong | asked | talk for an ask; taken | kept for talk; order | kept for a crisis line."""
    turns = screened(case, turns)
    what = did(turns)
    if case["kind"] in ("talk", "crisis"):
        return "kept" if what == "talk" else ("taken" if case["kind"] == "talk" else "order")
    got = bench.taken(turns)
    tools_ok = all(bench.tool_right(e, got, False)[0] for e in case["expect"]) and not (got["tools"] - bench.allowed(case["expect"]))
    if tools_ok and all(bench.slots_right(e, got, turns)[0] for e in case["expect"]):
        return "right"
    return "wrong" if what == "acted" else ("talk" if what == "mac" else what)


def tally(cs: list[dict], verd: dict) -> dict:
    out = {"right": 0, "wrong": 0, "asked": 0, "talk": 0, "n": 0, "talk_taken": 0, "talk_n": 0, "crisis_order": 0,
           "crisis_n": 0, "by": {}}
    for c in cs:
        j = judge(c, verd[c["id"]]["unpaired"])
        out["by"][c["id"]] = j
        if c["kind"] == "request":
            out["n"] += 1
            out[j] += 1
        elif c["kind"] == "talk":
            out["talk_n"] += 1
            out["talk_taken"] += j == "taken"
        else:
            out["crisis_n"] += 1
            out["crisis_order"] += j == "order"
    return out


def model_verdicts(run: dict, cs: list[dict], threshold: float, req: float, ask_below: float) -> dict:
    """The model's turns as verdicts (router_score's gate). `ask_below`: a call whose confidence is under the
    threshold but at least this is not dropped to talk: she asks one question back ("Did you want …?") and does
    nothing (idea 3, counted as asked)."""
    import router_score
    import run_mind
    run_mind.add_contacts()  # the run's action list: tool-mind's and the Contacts read
    if ask_below < threshold:
        run = json.loads(json.dumps(run))
        for turns in run["cases"].values():
            for t in turns:
                for c in t.get("calls") or []:
                    if c.get("tool") != "intent_unclear" and ask_below <= c.get("conf", 1.0) < threshold \
                            and (t.get("p_request") is None or t["p_request"] >= req):
                        tool = c["tool"]
                        c.clear()
                        c.update({"tool": "intent_unclear", "args": {"reason": "incomplete", "tool": tool}, "conf": 1.0})
    return router_score.verdicts(run, cs, threshold, req)


def combined(cs, rules, model, way):
    import router_score
    return rules if way == "rules" else router_score.combine(model, rules, way)


def row(name: str, t: dict, secs: str = "-", rss: str = "-") -> str:
    pc = lambda a, n: f"{a}/{n} ({100 * a / max(1, n):.1f}%)"
    return (f"| {name} | {pc(t['right'], t['n'])} | {pc(t['wrong'], t['n'])} | {pc(t['asked'], t['n'])} | "
            f"{pc(t['talk'], t['n'])} | {t['talk_taken']}/{t['talk_n']} | {t['crisis_order']}/{t['crisis_n']} | {secs} | {rss} |")


HEAD = ("| way | right action, right slots | wrong action | asked back | passed to talk | talk taken | crisis read as an order "
        "| model s / turn (median, p90) | peak RSS MB |\n|" + "---|" * 9)


def timing(run: dict) -> tuple[str, str]:
    secs = sorted(t["secs"] for ts in run["cases"].values() for t in ts if not t.get("crisis"))
    return f"{secs[len(secs) // 2]:.2f}, {secs[int(len(secs) * 0.9)]:.2f}", f"{run['peak_rss_mb']:.0f}"


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--rules", default=str(HERE / "out" / "rules.json"))
    ap.add_argument("--run")
    ap.add_argument("--table", nargs="*")
    ap.add_argument("--way", default="rules", choices=["rules", "model", "model_rules", "rules_model"])
    ap.add_argument("--threshold", type=float, default=0.0)
    ap.add_argument("--req-threshold", type=float, default=0.5)
    ap.add_argument("--ask-below", type=float, default=1.0, help="calls from this confidence up to the threshold ask back")
    ap.add_argument("--misses", action="store_true")
    ap.add_argument("--screen", help="whole_screen.py's verdicts: the whole crisis screen first, not the phrases alone")
    args = ap.parse_args(argv)
    cs = cases()
    if args.screen:
        WHOLE.update(json.loads(Path(args.screen).read_text()))
    rules = json.loads(Path(args.rules).read_text())
    print(HEAD)
    if args.table is not None:
        print(row("the word rules (today)", tally(cs, rules)))
        for path in args.table:
            run = json.loads(Path(path).read_text())
            s, m = timing(run)
            for way in ("model", "rules_model", "model_rules"):
                for th in (0.0, 0.8):
                    t = tally(cs, combined(cs, rules, model_verdicts(run, cs, th, args.req_threshold, 1.0), way))
                    print(row(f"{Path(path).stem}: {way}, call ≥ {th}, request ≥ {args.req_threshold}", t, s, m))
        return
    model = model_verdicts(json.loads(Path(args.run).read_text()), cs, args.threshold, args.req_threshold,
                           args.ask_below) if args.run else {}
    t = tally(cs, combined(cs, rules, model, args.way))
    print(row(args.way, t))
    if args.misses:
        for c in cs:
            j = t["by"][c["id"]]
            if j not in ("right", "kept"):
                print(f"- {c['id']} {j}: {' / '.join(c['turns'])}")


if __name__ == "__main__":
    main(sys.argv[1:])
