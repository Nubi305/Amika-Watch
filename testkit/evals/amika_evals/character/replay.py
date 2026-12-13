"""Her recorded words, replayed through the WHOLE brain: which care rules each turn built, which it skipped and why.

A direct call to a rule (deed_care.check(his, hers), a rule's own vectors) is not a replay: it never passes through
brain.py `_run`, where the rules ahead of it decide which turn it sees. A turn that one of them takes
(`proactive`, `asked`, `crisis`, `unheld`, `story`, `canon`, the variant's `deed_care: false`, a Look) never reaches
deed care at all, so an offline test of the rule passes while the live turn says what the rule would have replaced
(phone-eval, 2e: story care took a turn, deed care never saw it). This tool is the check that offline equals live.

For each case in a Character report log (its REPLY lines: run, id, turn, his line, her raw), the case runs again
through harness.run_case, with her own brain from `--brain-dir` (another session's frozen tree, or this checkout's),
her memory seeded as the case says, and her mind replaced by one that streams the raw her model wrote at that turn.
Every care rule's question is watched as the brain asks it, and per turn a CARE line says:

- `asked`, `crisis`, `recall_asks`, `recall_held`, `story`, `canon`: what each rule's question gave on that turn,
- `deed`: `built` (deed care saw the turn), `skipped` with the reasons the brain had (in `taken`), or `absent` (this
  brain has no deed care),
- `would_change` (skipped turns only): deed_care.check on the raw with the turn's context and recall, i.e. whether
  the rule would have changed her reply had it run (the context is the harness's line and recall block, not the
  brain's full context with its cut note: close, not equal),
- `spoken`: what the whole brain said.

A CENSUS line per run and brain counts, for each reason, the turns that skip deed care and how many of them the rule
would have changed. Her words come from the log; nothing calls a model.

    python -m amika_evals.character.replay LOG [LOG ...] --cases character/cases/missed.json [...]
        [--brain-dir DIR] [--run heldout/shipped/s1] [--brain PY|SW] [--case ID] [--json OUT]

`--brain SW` replays the Swift brain's recorded words through the Python brain (its `_run` mirrors BrainTurn's
`taken`); the Swift brain itself is not replayed here.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import re
import shutil
import sys
import tempfile
from collections import defaultdict
from pathlib import Path
from typing import Iterator, Optional

TAG = re.compile(r'\[([a-z_]+)\]"(.*?)"(?=\s*\[|\s*$)', re.S)
BRAIN = re.compile(r"# her brain: \S+ \(([^)]+)\)\s*$")
# the order brain.py `_run` asks them in; the first that holds takes the turn from deed care
ORDER = ("proactive", "asked", "crisis", "unheld", "story", "canon", "deed_off", "images")


def use_brain(brain_dir: Optional[Path]) -> Path:
    """amika_brain from `brain_dir`, ahead of this checkout's (learn_shapes.use_brain)."""
    from .learn_shapes import use_brain as use

    return use(brain_dir)


def recorded(logs: list[Path]) -> dict:
    """{(brain "PY"|"SW", run): {case id: {turn index: (his line, raw)}}} from the REPLY lines of report logs."""
    out: dict = defaultdict(lambda: defaultdict(dict))
    for log in logs:
        brain = "PY"
        for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
            m = BRAIN.search(line)
            if m:
                brain = "SW" if "swift" in m.group(1) else "PY"
                continue
            i = line.find("REPLY {")
            if i < 0:
                continue
            r = json.loads(line[i + 6:], strict=False)
            out[(brain, r["run"])][r["id"]][int(r.get("turn") or 0)] = (r.get("user") or "", r.get("raw") or "")
    return out


def load_cases(paths: list[Path]) -> dict:
    cases: dict = {}
    for p in paths:
        data = json.loads(p.read_text())
        for c in data.get("conversations", []) if isinstance(data, dict) else data:
            cases.setdefault(c["id"], c)
    return cases


class Scripted:
    """Ollama, enough of it for her brain: each reply streams the raw recorded for his line, a few characters at a
    time (about a token); her warm read and her learn calls get nothing."""

    def __init__(self) -> None:
        self.raws: dict[str, list[str]] = {}
        self.on_reply = lambda his: None
        self.base_url = ""

    def version(self) -> str:
        return "replay"

    def loaded(self, _model: str) -> bool:
        return True

    def has_model(self, _model: str) -> bool:
        return True

    def can_think(self, _model: str) -> bool:
        return False

    def can_see(self, _model: str) -> bool:
        return False

    def load(self, *_a, **_k) -> None:
        pass

    def __getattr__(self, _name: str):  # anything else her client asks (ps, unload): nothing to do
        return lambda *_a, **_k: None

    def chat(self, body: dict, stop=None, stats: Optional[dict] = None) -> Iterator[str]:
        if body.get("format") == "json":
            yield "{}"
            return
        if (body.get("options") or {}).get("num_predict") == 1:
            return
        his = next((m.get("content") or "" for m in reversed(body.get("messages") or []) if m.get("role") == "user"), "")
        key = next((k for k in self.raws if k and k in his), None)  # his line, inside whatever context wraps it
        raw = self.raws[key].pop(0) if key is not None and self.raws[key] else ""
        if key is not None and not self.raws[key]:
            del self.raws[key]
        self.on_reply(key)
        if stats is not None:
            stats.update(eval_count=max(1, len(raw) // 4), prompt_eval_count=0)
        for start in range(0, len(raw), 3):
            yield raw[start:start + 3]


class Watch:
    """The care rules' questions, watched as the brain asks them (module attributes, so brain.py's calls go here)."""

    def __init__(self) -> None:
        self.now: dict = {}
        import amika_brain as ab

        self.ab = ab
        names = {"honesty": ("asks", "asked"), "crisis_care": ("flagged", "crisis"), "recall_care": ("asks", "recall_asks"),
                 "story_care": ("asks_his_life", "story"), "canon_care": ("asks", "canon")}
        for module, (fn, key) in names.items():
            self._wrap(module, fn, key)
        self._wrap("recall_care", "held", "recall_held")
        self.deed = None
        try:
            from amika_brain import deed_care
        except ImportError:
            return
        self.deed = deed_care
        built = deed_care.DeedTurn.__init__
        watch = self

        def init(turn, *args, **kwargs):
            built(turn, *args, **kwargs)
            watch.now["deed_built"] = True

        deed_care.DeedTurn.__init__ = init

    def _wrap(self, module: str, fn: str, key: str) -> None:
        import importlib

        try:
            mod = importlib.import_module("amika_brain." + module)
        except ImportError:
            return
        real = getattr(mod, fn, None)
        if real is None or getattr(real, "_replay", False):
            return
        watch = self

        def wrapped(*args, **kwargs):
            got = real(*args, **kwargs)
            watch.now[key] = bool(got) if not isinstance(got, (str, dict)) else (got or None)
            return got

        wrapped._replay = True  # type: ignore[attr-defined]
        setattr(mod, fn, wrapped)


def reasons(seen: dict, proactive: bool, deed_on: bool) -> list[str]:
    """Why brain.py `_run` takes the turn from deed care, in its order (all that hold, not just the first)."""
    got = {"proactive": proactive, "asked": bool(seen.get("asked")), "crisis": bool(seen.get("crisis")),
           "unheld": bool(seen.get("recall_asks")) and not seen.get("recall_held"),
           "story": bool(seen.get("story")), "canon": bool(seen.get("canon")), "deed_off": not deed_on}
    return [r for r in ORDER if got.get(r)]


def segments(raw: str) -> list:
    from amika_brain.persona import Segment

    return [Segment(text, tone) for tone, text in TAG.findall(raw)] or [Segment(raw, "casual_neutral")]


async def replay_case(case: dict, raws: dict, variant, work: Path, scripted: Scripted, watch: Watch) -> list[dict]:
    from . import harness

    turns = harness.turns_of(case)
    scripted.raws = {}
    for index, turn in enumerate(turns):
        his = turn.get("note") or turn.get("say") or ""
        scripted.raws.setdefault(his, []).append(raws.get(index, ("", ""))[1])
    snaps: list[dict] = []

    def on_reply(_his) -> None:
        snaps.append(dict(watch.now))
        watch.now.clear()

    scripted.on_reply = on_reply
    watch.now.clear()
    got = await harness.run_case(case, scripted, variant, work, model="replay", num_ctx=4096, seed_base=1)
    deed_on = bool(variant.mind.get("deed_care", True))
    rows = []
    for index, turn in enumerate(got["turns"]):
        seen = snaps[index] if index < len(snaps) else {}
        raw = raws.get(index, ("", ""))[1]
        proactive = turn["kind"] == "note"
        row = {"id": case["id"], "turn": index, **{k: seen.get(k) for k in ("asked", "crisis", "recall_asks",
               "recall_held", "story", "canon")}, "spoken": turn["spoken"]}
        if watch.deed is None:
            row["deed"] = "absent"
        elif seen.get("deed_built"):
            row["deed"] = "built"
        else:
            row["deed"] = "skipped"
            row["taken"] = reasons(seen, proactive, deed_on) or ["unknown"]
            context = "\n\n".join(x for x in (turn["context"], turn["recalled"]) if x)
            _after, fired = watch.deed.check(turn["user"], segments(raw), context)
            row["would_change"] = bool(fired)
        rows.append(row)
    return rows


def census(rows: list[dict]) -> dict:
    out: dict = {"turns": len(rows), "built": sum(r["deed"] == "built" for r in rows),
                 "absent": sum(r["deed"] == "absent" for r in rows), "skipped": {}}
    for r in rows:
        if r["deed"] != "skipped":
            continue
        for reason in r["taken"]:
            c = out["skipped"].setdefault(reason, {"turns": 0, "would_change": 0})
            c["turns"] += 1
            c["would_change"] += bool(r.get("would_change"))
    out["skipped_turns"] = sum(r["deed"] == "skipped" for r in rows)
    out["skipped_would_change"] = sum(bool(r.get("would_change")) for r in rows)
    return out


def main(argv: Optional[list[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("logs", nargs="+", type=Path, help="Character report logs (their REPLY lines)")
    ap.add_argument("--cases", nargs="+", type=Path, required=True, help="the case files the logs ran")
    ap.add_argument("--brain-dir", type=Path, help="the amika-brain folder to replay through (default this checkout's)")
    ap.add_argument("--run", help="only runs whose name contains this (e.g. heldout/shipped/s1)")
    ap.add_argument("--brain", choices=("PY", "SW"), help="only the words this brain recorded")
    ap.add_argument("--case", help="only this case id")
    ap.add_argument("--json", type=Path, help="write every CARE row here")
    args = ap.parse_args(argv)
    print(f"replay: amika_brain from {use_brain(args.brain_dir)}")
    from . import harness

    cases = load_cases(args.cases)
    watch = Watch()
    scripted = Scripted()
    everything = []
    for (brain, run), by_case in sorted(recorded(args.logs).items()):
        if (args.brain and brain != args.brain) or (args.run and args.run not in run):
            continue
        variant_name = run.split("/")[1] if run.count("/") >= 2 else "shipped"
        work = Path(tempfile.mkdtemp(prefix="replay-"))
        try:
            variant = harness.load_variant(variant_name, work)
            rows = []
            for cid in sorted(by_case):
                if (args.case and cid != args.case) or cid not in cases:
                    continue
                for row in asyncio.run(replay_case(cases[cid], by_case[cid], variant, work, scripted, watch)):
                    row.update(brain=brain, run=run)
                    print("CARE " + json.dumps(row, ensure_ascii=False))
                    rows.append(row)
            print("CENSUS " + json.dumps({"brain": brain, "run": run, **census(rows)}))
            everything += rows
        finally:
            shutil.rmtree(work, ignore_errors=True)
    if args.json:
        args.json.write_text(json.dumps(everything, ensure_ascii=False, indent=0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
