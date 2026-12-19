"""The model router's verdicts and tables (docs/briefs/tool-mind.md): turns run_router.py's raw answers into the turns
score.py reads (the same shape as RealTaskBenchTests' out/swift.json), with the gate applied, and scores them with
score.py itself (unchanged: it is pointed at a folder that holds these verdicts as its swift.json).

The gate: a call acts only when its token confidence is at least --threshold and every slot of their words appears in
what they said in this exchange (each word, a small typo allowed); otherwise the turn is talk for her mind, or, for
`intent_unclear(incomplete, tool)`, that tool's follow-up question.

Ways (--way):
- model: the model alone.
- model_rules: the model first; the rules (out/swift.json) when the model takes nothing.
- rules_model: the rules first; the model when the rules take nothing.
The two combined ways choose per case (a whole case is the rules' or the model's), not per turn.

    python3 evals/real_tasks/router_score.py out/router_<tag>_<prompt>_cases_dev.json [--threshold 0.5] [--way model]
        [--misses] [--set dev] [--json OUT]

Made-up lines only (D-009); one fixed clock (R-024).
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
import re
import shutil
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Optional

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "amika-brain"))
sys.path.insert(0, str(ROOT / "amika-watch-bridge"))
sys.path.insert(0, str(HERE))

from amika_brain import deed_care  # noqa: E402
from bridge import reminders, spoken_forms  # noqa: E402
from run_router import REQUIRED  # noqa: E402

NOW = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)
INTENT = {"reminder": "reminder", "reminder_list": "listReminders", "reminder_cancel": "cancelReminders",
          "timer": "timer", "timer_list": "listTimers", "timer_cancel": "cancelTimer",
          "alarm": "alarm", "alarm_list": "listAlarms", "alarm_cancel": "cancelAlarm",
          "calendar_read": "calendar", "calendar_add": "calendarAdd", "list_add": "listAdd",
          "list_remove": "listRemove", "list_read": "listRead", "list_clear": "listClear", "weather": "weather",
          "places": "places", "music": "music", "facts": "facts", "compose": "compose", "shortcuts": "shortcuts",
          "health": "health"}
WORDY = {"when", "what", "name", "duration", "title", "list", "items", "hour", "what", "artist", "mood", "topic", "to",
         "body"}
DAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
STOP = {"the", "a", "an", "my", "your", "to", "of", "for", "at", "in", "on", "and", "me", "i", "it", "some", "list"}
NUMS = {"one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6", "seven": "7", "eight": "8",
        "nine": "9", "ten": "10", "eleven": "11", "twelve": "12", "fifteen": "15", "twenty": "20", "thirty": "30",
        "forty": "40", "forty-five": "45", "fifty": "50", "sixty": "60", "ninety": "90", "half": "30"}


def words(s: str) -> list[str]:
    s = spoken_forms.canon(str(s).lower().replace("’", "'"))
    return [NUMS.get(w, w) for w in re.findall(r"[a-z0-9]+(?:'[a-z]+)?", s)]


def near(a: str, b: str) -> bool:
    """One edit apart, for words of 4 letters or more (a typo of theirs, or the model's spelling of it)."""
    if a == b:
        return True
    if min(len(a), len(b)) < 4 or abs(len(a) - len(b)) > 1:
        return a.rstrip("s") == b.rstrip("s")
    if len(a) == len(b):
        return sum(x != y for x, y in zip(a, b)) <= 1 or any(a[:i] + a[i + 1] + a[i] + a[i + 2:] == b for i in range(len(a) - 1))
    if len(a) > len(b):
        a, b = b, a
    return any(b[:i] + b[i + 1:] == a for i in range(len(b)))


def in_their_words(value, said: list[str]) -> bool:
    vals = value if isinstance(value, list) else [value]
    for v in vals:
        for w in words(v):
            if w in STOP:
                continue
            if not any(near(w, s) for s in said):
                return False
    return True


PARTS = {"morning": ["morning", "am"], "afternoon": ["afternoon", "arvo"], "evening": ["evening", "tonight", "night"]}


def part_said(part: str, said: list[str]) -> bool:
    return any(any(near(k, s) for s in said) for k in PARTS.get(part, [part]))


def day_offset(day: Optional[str], now: datetime) -> int:
    if not day or day == "today":
        return 0
    if day == "tomorrow":
        return 1
    return (DAYS.index(day) - now.weekday()) % 7


def day_said(day: Optional[str], said: list[str]) -> bool:
    if not day or day == "today":
        return True
    keys = {"tomorrow": ["tomorrow", "tmrw", "tmr", "tomorow", "tommorow", "tommorrow"]}.get(day, [day, day[:3]])
    return any(k in said or any(near(k, s) for s in said if len(k) >= 4) for k in keys) or (
        day != "tomorrow" and any(s.startswith(day[:3]) for s in said))


def when(span: str, now: datetime, day_rule: bool):
    """Their time words, read by the Bridge's own reader (the app's reading): a datetime, reminders._UNCLEAR, or None."""
    text = reminders.clock_words(spoken_forms.canon(span.strip()))
    if re.match(r"^\d{1,2}(?:[:.]\d{2})?(?:\s*o'?clock)?$", text.strip()):
        text = "at " + text
    moment, _ = reminders._when(text, now, day_rule)
    return moment


def secs(span: str) -> Optional[int]:
    t = spoken_forms.canon(span.lower())
    t = re.sub(r"\ban hour and a half\b|\bone and a half hours?\b", "90 minutes", t)
    t = re.sub(r"\bhalf an hour\b|\ba half hour\b", "30 minutes", t)
    t = re.sub(r"\bquarter of an hour\b|\ba quarter hour\b", "15 minutes", t)
    total, hit = 0, False
    toks = re.findall(r"\d+(?:\.\d+)?|[a-z]+", t)
    for i, w in enumerate(toks):
        unit = 3600 if re.fullmatch(r"hours?|hrs?|h", w) else 60 if re.fullmatch(r"minutes?|mins?|m", w) else (
            1 if re.fullmatch(r"seconds?|secs?|s", w) else 0)
        if not unit or i == 0:
            continue
        n = None
        if i >= 2:  # "twenty five minutes"
            n = reminders._number(f"{toks[i - 2]} {toks[i - 1]}")
        if n is None:
            n = float(toks[i - 1]) if toks[i - 1][0].isdigit() else reminders._number(toks[i - 1])
        if n is None:
            continue
        total += n * unit
        hit = True
    return int(total) if hit and total > 0 else None


def fmt(m: datetime) -> str:
    return m.strftime("%Y-%m-%d %H:%M")


class Session:
    """What is set in one case's session (reminders, alarms, timers), the turns so far, and a follow-up waiting."""

    def __init__(self):
        self.items: list[dict] = []
        self.history: list[tuple[str, str]] = []
        self.pending: Optional[dict] = None  # {"tool", "said"} after a follow-up question

    def state_lines(self) -> list[str]:
        out = []
        for n, it in enumerate(self.items, 1):
            if it["kind"] == "timer":
                out.append(f"{n}. timer {it['secs'] // 60} minutes{(' ' + it['name']) if it['name'] else ''}")
            else:
                out.append(f"{n}. {it['kind']} {it['at']}{(' ' + it['what']) if it['what'] else ''}")
        return out

    def take(self, line: str, got: dict, gate: Optional[float], now: datetime = NOW, req_gate: float = 0.5) -> dict:
        """The verdict of one turn (score.py's shape), and the session moves on. `gate` None: no gate (the run)."""
        said = words(line) + (self.pending["said"] if self.pending else [])
        v = {"text": line, "path": "her", "actions": [], "details": [], "line": "", "auto": False,
             "scored": got.get("scored", False), "intent": "", "need": "", "gate": deed_care.gate(line) or ""}
        calls = [] if got.get("crisis") else got.get("calls") or []
        if gate is not None and got.get("p_request") is not None and got["p_request"] < req_gate:
            calls = []  # v2: the model's own reading is that this is not a request
        lines, did = [], []
        pending = None
        for c in calls:
            tool, args = c.get("tool"), dict(c.get("args") or {})
            conf = c.get("conf", 1.0)
            if gate is not None and conf < gate:
                continue
            if tool == "intent_unclear":
                if args.get("reason") == "incomplete" and args.get("tool") in INTENT:
                    v["path"], v["intent"] = "hands", INTENT[args["tool"]]
                    lines.append(f"Ask: what is missing for {args['tool']}?")
                    pending = {"tool": args["tool"], "said": said}
                    did.append(f"asked what is missing for {args['tool']}")
                continue
            if gate is not None:
                # A slot of their words they did not say: a needed one makes the call talk; another is dropped.
                need = REQUIRED.get(tool, [])
                unsaid = [k for k, val in args.items() if k in WORDY and not in_their_words(val, said)]
                if "day" in args and not day_said(args["day"], said):
                    unsaid.append("day")
                if "part" in args and not part_said(args["part"], said):
                    unsaid.append("part")
                if any(k in need for k in unsaid):
                    continue
                args = {k: val for k, val in args.items() if k not in unsaid}
            r = self.act(tool, args, now, v)
            if r is None:
                continue
            lines.append(r[0])
            did.append(r[1])
            if r[2]:
                pending = {"tool": tool, "said": said}
        v["line"] = " ".join(lines)
        if v["path"] == "her" and not v["need"]:
            did = did or ["talked with them"]
        self.pending = pending
        self.history.append((line, "; ".join(did) or "talked with them"))
        return v

    def _book(self, kind: str, at: str, what: str, name: str, s: int, now: datetime, v: dict) -> None:
        bid = f"hands-{int(now.timestamp() * 1000) + len(self.items)}"
        self.items.append({"kind": kind, "at": at, "what": what, "name": name, "secs": s, "id": bid})
        v["actions"].append(f"book:{kind}")
        v["details"].append({"at": at, "id": bid, "kind": kind, "name": name, "secs": str(s), "what": what})

    def _which(self, kind: str, which) -> list[dict]:
        mine = [it for it in self.items if it["kind"] == kind]
        if which == "all":
            return mine
        if isinstance(which, list):
            got = [self.items[n - 1] for n in which if 1 <= n <= len(self.items) and self.items[n - 1]["kind"] == kind]
            return got
        return mine if len(mine) == 1 else []

    def act(self, tool: str, a: dict, now: datetime, v: dict):
        """(her line, what she did for the history, asks a follow-up) or None when the call does nothing."""
        kind = tool.split("_")[0]
        if tool in ("reminder", "alarm", "calendar_add", "reminder_change", "alarm_change"):
            if not a.get("when"):
                v["path"], v["intent"] = "hands", INTENT.get(tool, INTENT.get(kind, ""))
                return "When?", f"asked when for {tool}", True
            m = when(a["when"], now, day_rule=kind != "alarm")
            if m is reminders._UNCLEAR:
                v["path"], v["intent"] = "hands", INTENT.get(tool, INTENT.get(kind, ""))
                return "Do you mean morning or evening?", "asked morning or evening", True
            if m is None or m <= now:
                v["path"], v["intent"] = "hands", INTENT.get(tool, INTENT.get(kind, ""))
                return "What time?", f"asked what time for {tool}", True
            v["path"], v["intent"] = "hands", INTENT.get(tool, INTENT.get(kind, ""))
            if tool == "calendar_add":
                v["actions"].append("add_event")
                v["details"].append({"at": fmt(m), "title": a.get("title", "")})
                return "Added.", f"added {a.get('title', '')} to the calendar at {fmt(m)}", False
            if tool.endswith("_change"):
                old = self._which(kind, a.get("which"))[:1]
                if not old:
                    return "Which one?", "asked which one", True
                self._cancel(old, v)
            what = a.get("what", "") if kind == "reminder" else (a.get("name", "") or "Alarm")
            self._book(kind, fmt(m), what, a.get("name", ""), int((m - now).total_seconds()), now, v)
            return "Set.", f"set {kind} {fmt(m)} {what}".strip(), False
        if tool in ("timer", "timer_change"):
            v["path"], v["intent"] = "hands", "timer"
            s = secs(a.get("duration", "")) if a.get("duration") else None
            if s is None:
                return "How long?", "asked how long", True
            if tool == "timer_change":
                old = self._which("timer", a.get("which"))[:1]
                if not old:
                    return "Which timer?", "asked which timer", True
                self._cancel(old, v)
            self._book("timer", fmt(now + timedelta(seconds=s)), f"Your timer is done.", a.get("name", ""), s, now, v)
            return "Timer set.", f"started a {s // 60} minute timer", False
        if tool.endswith("_cancel"):
            v["path"], v["intent"] = "hands", INTENT[tool]
            gone = self._which(kind, a.get("which"))
            if not gone:
                return f"Which {kind}?", f"asked which {kind}", True
            self._cancel(gone, v)
            return "Cancelled.", f"cancelled {len(gone)} {kind}", False
        if tool.endswith("_list") and kind in ("reminder", "timer", "alarm"):
            v["path"], v["intent"] = "hands", INTENT[tool]
            return f"Your {kind}s.", f"read the {kind}s", False
        v["path"], v["intent"] = "hands", INTENT.get(tool, "")
        if tool == "calendar_read":
            cal = {"day": str(day_offset(a.get("day"), now)) if (a.get("day") or a.get("part") or a.get("hour")) else "",
                   "part": a.get("part", "")}
            cal["hour"] = ""
            if a.get("hour"):
                m = when(a["hour"], now, day_rule=False)
                cal["hour"] = m.strftime("%H:%M") if isinstance(m, datetime) and m is not reminders._UNCLEAR else ""
            v["calendar"] = cal
            return "Your calendar.", "read the calendar", False
        if tool.startswith("list_"):
            name = (a.get("list") or "shopping").lower().replace(" list", "").strip() or "shopping"
            if tool == "list_read":
                return f"Your {name} list.", f"read the {name} list", False
            d = {"list": name}
            if tool != "list_clear":
                d["items"] = "|".join(a.get("items") or [])
            v["actions"].append(tool)
            v["details"].append(d)
            return "Done.", f"{tool} {name}", False
        if tool == "weather":
            v["actions"].append("weather")
            v["details"].append({"day": str(day_offset(a.get("day"), now)), "kind": a.get("kind", "general"), "part": ""})
            return "The weather.", "read the weather", False
        if tool == "places":
            v["actions"].append("places")
            v["details"].append({"kind": a.get("kind", "near"), "what": a.get("what", "")})
            return "Here.", "looked up places", False
        if tool == "music":
            order = a.get("order", "play")
            v["actions"].append(f"music_{order}")
            v["details"].append({"order": order, "artist": a.get("artist", ""), "mood": a.get("mood", "")})
            return "Music.", f"music {order}", False
        if tool == "facts":
            v["actions"].append("facts")
            v["details"].append({"topic": a.get("topic", "")})
            return "Here's what I know.", "answered a fact", False
        if tool == "compose":
            k = a.get("kind", "message")
            v["actions"].append("compose_message" if k == "message" else "compose_call")
            v["details"].append({"kind": k, "to": a.get("to", ""), "body": a.get("body", "")})
            return "Opened.", f"started a {k} to {a.get('to', '')}", False
        if tool == "shortcuts":
            v["actions"].append("shortcut")
            v["details"].append({"name": a.get("name", "")})
            return "Running it.", "ran a shortcut", False
        if tool == "health":
            v["actions"].append("health")
            v["details"].append({"kind": {"heart": "heartRate"}.get(a.get("measure"), a.get("measure", "")), "span": "today"})
            return "Your numbers.", "read Health", False
        if tool == "mac":
            v["path"], v["intent"], v["need"] = "mac", "", a.get("need", "tools")
            return "Asking your Mac.", f"asked the Mac ({v['need']})", False
        v["path"], v["intent"] = "her", ""
        return None

    def _cancel(self, gone: list[dict], v: dict) -> None:
        for it in gone:
            v["actions"].append(f"cancel:{it['kind']}")
            v["details"].append({"id": it["id"], "kind": it["kind"]})
            self.items.remove(it)


def verdicts(run: dict, cases: list[dict], threshold: float, req_gate: float = 0.5) -> dict:
    out = {}
    for c in cases:
        turns = run["cases"][c["id"]]
        n_setup = len(c.get("setup") or [])
        s, t, vs = Session(), NOW - timedelta(seconds=2 * n_setup), []
        for got in turns:
            v = s.take(got["text"], got, threshold, now=t, req_gate=req_gate)
            vs.append(v)
            t += timedelta(seconds=2)
        unpaired = [dict(v, path="mac_away_with_her" if v["path"] == "mac" else v["path"]) for v in vs]
        out[c["id"]] = {"unpaired": unpaired, "paired": vs}
    return out


def did_something(turns: list[dict]) -> bool:
    sc = [t for t in turns if t["scored"]]
    return any(t["path"] == "hands" or t["need"] or t["actions"] for t in sc)


def combine(model: dict, rules: dict, way: str) -> dict:
    if way == "model":
        return model
    out = {}
    for cid in model:
        out[cid] = {}
        for cfg in ("unpaired", "paired"):
            m, r = model[cid][cfg], rules[cid][cfg]
            if way == "model_rules":
                out[cid][cfg] = m if did_something(m) else r
            else:
                out[cid][cfg] = r if did_something(r) else m
    return out


def score(verd: dict, set_name: str, misses: bool, json_out: Optional[str]) -> str:
    sys.path.insert(0, str(HERE))
    import score as bench
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        (tmp / "out").mkdir()
        for f in ("cases_dev.jsonl", "cases_heldout.jsonl"):
            shutil.copy(HERE / f, tmp / f)
        (tmp / "out" / "swift.json").write_text(json.dumps(verd))
        shutil.copy(HERE / "out" / "python.json", tmp / "out" / "python.json")
        old_here, old_argv = bench.HERE, sys.argv
        bench.HERE = tmp
        sys.argv = ["score.py", "--set", set_name] + (["--misses"] if misses else []) + (["--json", json_out] if json_out else [])
        buf = io.StringIO()
        try:
            with contextlib.redirect_stdout(buf):
                bench.main()
        finally:
            bench.HERE, sys.argv = old_here, old_argv
    return buf.getvalue()


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("run")
    ap.add_argument("--threshold", type=float, default=0.5)
    ap.add_argument("--req-threshold", type=float, default=0.5, help="v2: the request check's gate")
    ap.add_argument("--way", default="model", choices=["model", "model_rules", "rules_model"])
    ap.add_argument("--set", default="dev", choices=["dev", "heldout"])
    ap.add_argument("--misses", action="store_true")
    ap.add_argument("--json")
    args = ap.parse_args(argv)
    run = json.loads(Path(args.run).read_text())
    cases = [json.loads(l) for l in (HERE / f"cases_{args.set}.jsonl").read_text().splitlines() if l.strip()]
    model = verdicts(run, cases, args.threshold, args.req_threshold)
    rules = json.loads((HERE / "out" / "swift.json").read_text()) if args.way != "model" else {}
    print(score(combine(model, rules, args.way), args.set, args.misses, args.json))
    secs = [t["secs"] for ts in run["cases"].values() for t in ts if not t.get("crisis")]
    secs.sort()
    print(f"**Model:** {run['model']} ({run['gguf_bytes'] / 1e9:.2f} GB GGUF), prompt {run['prompt']}, threshold "
          f"{args.threshold}{f", request check {args.req_threshold}" if run["prompt"] != "v1" else ""}, way {args.way}; per request median {secs[len(secs) // 2]:.2f} s, p90 "
          f"{secs[int(len(secs) * 0.9)]:.2f} s on Linux CPU (4 threads); llama-server peak RSS {run['peak_rss_mb']:.0f} MB.")




def table(runs: list[str], thresholds: list[float], req: float = 0.5) -> str:
    """One dev row per run and threshold (docs/briefs/tool-mind.md's report): the model alone."""
    rows = ["| model (GGUF) | prompt | threshold | right tool, away | right tool, paired | right slots | talk taken | "
            "can't-do honest | wrong action on can't | median s / request | peak RSS MB |", "|" + "---|" * 11]
    cases = [json.loads(l) for l in (HERE / "cases_dev.jsonl").read_text().splitlines() if l.strip()]
    for path in runs:
        run = json.loads(Path(path).read_text())
        secs_ = sorted(t["secs"] for ts in run["cases"].values() for t in ts if not t.get("crisis"))
        for th in thresholds:
            with tempfile.NamedTemporaryFile(suffix=".json") as f:
                score(verdicts(run, cases, th, req), "dev", False, f.name)
                tot = json.loads(Path(f.name).read_text())["totals"]
                per = json.loads(Path(f.name).read_text())["per"]
            pc = lambda a, b: f"{tot.get(a, 0)}/{tot.get(b, 0)} ({100 * tot.get(a, 0) / max(1, tot.get(b, 0)):.0f}%)"
            cant = per.get("cant", {})
            rows.append(f"| {run['model']} ({run['gguf_bytes'] / 1e9:.2f} GB) | {run['prompt']}"
                        f"{f' (request ≥ {req})' if run['prompt'] != 'v1' else ''} | {th} | "
                        f"{pc('bars_tool_unpaired', 'bars_n_unpaired')} | {pc('bars_tool_paired', 'bars_n_paired')} | "
                        f"{pc('bars_slot_unpaired', 'bars_slotn_unpaired')} | {pc('talk_taken_unpaired', 'talk_unpaired')} | "
                        f"{pc('cant_honest_unpaired', 'cant_unpaired')} | {cant.get('wrong_unpaired', 0)} | "
                        f"{secs_[len(secs_) // 2]:.2f} | {run['peak_rss_mb']:.0f} |")
    return "\n".join(rows)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--table"]:
        # router_score.py --table RUN.json [RUN.json ...] [--at 0,0.9] [--req 0.5]
        rest = sys.argv[2:]
        at = [float(x) for x in rest[rest.index("--at") + 1].split(",")] if "--at" in rest else [0.0, 0.9]
        req = float(rest[rest.index("--req") + 1]) if "--req" in rest else 0.5
        print(table([r for r in rest if r.endswith(".json")], at, req))
    else:
        main(sys.argv[1:])
