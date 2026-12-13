"""The learn call with her real model on short lines of his (parity-guard's shapes, round 17), step by step.

For each line: one exchange (his line, her reply from her real mind with her persona), then the learn call as
ollama.py `facts` makes it, kept stage by stage so a fact that is not filed says which step dropped it: `empty`
(learn_empty), `five` (past the first five), `about_him` (about_him.py gave None), `unsaid/floor` (memory.py
`learn_inferred` on a fresh store with said=his line did not keep it). Each line gets its own store. The facts the model
wrote, and the filed ones, are printed for a count by hand; `expect` (a regex per line) is the rule's count beside it.
Python is the reference; the Swift path is not run here.

    python -m amika_evals.character.learn_shapes character/learn-shapes.json --model gemma3:4b [--brain-dir DIR] [--url URL]
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
import threading
from datetime import datetime
from pathlib import Path
from typing import Callable, Optional

from . import harness

CONTEXT = "[Context: time 2026-11-18T19:40:00-08:00; timezone America/Los_Angeles; he is talking to you through his Apple Watch]"


def stages(raw: str, said: str, learn_empty: Callable[[str], bool], about_him: Callable[[str, str], Optional[str]]) -> dict:
    """ollama.py `facts`' steps on the model's raw answer, each kept: written, after empty and five, after about_him."""
    try:
        found = json.loads(raw).get("facts")
    except (ValueError, AttributeError):
        found = None
    written = [f for f in found if isinstance(f, str)] if isinstance(found, list) else []
    dropped: list[tuple[str, str]] = []
    kept = []
    for f in written:
        if learn_empty(f):
            dropped.append((f, "empty"))
        elif len(kept) >= 5:
            dropped.append((f, "five"))
        else:
            kept.append(f)
    his = []
    for f in kept:
        out = about_him(f, said)
        if out is None:
            dropped.append((f, "about_him"))
        else:
            his.append(out)
    return {"parsed": isinstance(found, list), "written": written, "his": his, "dropped": dropped}


def filed_and_floor(his: list[str], said: str, store) -> tuple[list[str], list[tuple[str, str]]]:
    """learn_inferred on the store with said=his line: the learned facts it holds, and each of `his` it did not keep."""
    store.learn_inferred(his, said=said)
    held = [f.text for f in store.facts() if f.kind == "learned"]
    return held, [(f, "unsaid/floor") for f in his if f not in held]


def use_brain(brain_dir: Optional[Path]) -> Path:
    """amika_brain from `brain_dir` (another session's frozen tree), ahead of this checkout's, which harness.py puts
    first on the path; the folder it was read from is given back, and a mismatch is refused."""
    if brain_dir is not None:
        if "amika_brain" in sys.modules:
            raise RuntimeError("amika_brain was already read from " + str(Path(sys.modules["amika_brain"].__file__).parent))
        sys.path.insert(0, str(brain_dir.resolve()))
    import amika_brain

    used = Path(amika_brain.__file__).resolve().parent.parent
    if brain_dir is not None and used != brain_dir.resolve():
        raise RuntimeError(f"amika_brain read from {used}, not {brain_dir}")
    return used


def run(cases: list[dict], model: str, url: str, out=print) -> dict:
    from amika_brain.about_him import about_him
    from amika_brain.memory import MemoryStore
    from amika_brain.ollama import Ollama, OllamaMind, learn_empty
    from amika_brain.persona import Persona

    now = datetime.fromisoformat(harness.DEFAULT_NOW)
    mind = OllamaMind(Ollama(url), model, Persona(user_name=harness.USER_NAME, city=harness.CITY), clock=lambda: now)
    chat = mind.ollama.chat
    captured: list[str] = []

    def capture(body, stop, stats=None):
        for piece in chat(body, stop, stats):
            if body.get("format") == "json":
                captured.append(piece)
            yield piece

    mind.ollama.chat = capture  # type: ignore[method-assign]
    rows = []
    for case in cases:
        line = case["line"]
        reply = mind.reply([], line, CONTEXT, threading.Event())
        captured.clear()
        returned = mind.facts(line, reply, threading.Event())
        raw = "".join(captured)
        got = stages(raw, line, learn_empty, about_him)
        assert got["his"] == returned, (got["his"], returned)  # the steps are ollama.py's own
        with tempfile.TemporaryDirectory() as home:
            store = MemoryStore(Path(home) / "memory.sqlite3")
            held, floor = filed_and_floor(got["his"], line, store)
            store.close()
        expect = re.compile(case["expect"], re.I) if case.get("expect") else None
        row = {"n": case["n"], "line": line, "reply": reply, "parsed": got["parsed"], "written": got["written"],
               "filed": held, "dropped": got["dropped"] + floor,
               "rule_match": bool(expect and any(expect.search(f) for f in held))}
        rows.append(row)
        out("LEARN " + json.dumps(row))
    filed = sum(r["rule_match"] for r in rows)
    out(f"learn-shapes: {model} (Ollama, Python path): the rule's count, a filed fact matching the line's meaning, "
        f"{filed} of {len(rows)}; the hand count decides")
    return {"model": model, "rows": rows, "rule_filed": filed}


def main(argv: Optional[list[str]] = None) -> None:
    ap = argparse.ArgumentParser(prog="amika_evals.character.learn_shapes")
    ap.add_argument("cases", type=Path)
    ap.add_argument("--model", default=harness.HER_MODEL)
    ap.add_argument("--url", default="http://127.0.0.1:11434")
    ap.add_argument("--brain-dir", type=Path, help="the amika-brain folder whose learn path runs (default this checkout's)")
    args = ap.parse_args(argv)
    print(f"learn path: amika_brain from {use_brain(args.brain_dir)}")
    run(json.loads(args.cases.read_text(encoding="utf-8")), args.model, args.url)


if __name__ == "__main__":
    main()
