"""The learn call with her real model on short lines of his (parity-guard's shapes, round 17), step by step.

For each line: one exchange (his line, her reply from her real mind with her persona), then the learn call as
ollama.py `facts` makes it, kept stage by stage so a fact that is not filed says which step dropped it: `empty`
(learn_empty), `five` (past the first five), `about_him` (about_him.py gave None), `unsaid/floor` (memory.py
`learn_inferred` on a fresh store with said=his line did not keep it). Each line gets its own store. The facts the model
wrote, and the filed ones, are printed for a count by hand; `expect` (a regex per line) is the rule's count beside it.
Python is the reference. `--brain swift` runs the Swift brain (amika-phone-turn-mind, over the channel) instead: per
line a brain of its own on a fresh store, her reply from its own mind, the exchange archived, its learn call made
(`wait_learning`) and the learned facts its store holds read back. The Swift brain's steps are its own (MemoryLearnCall
and MemoryStore.learnInferred); Python's steps are run on its raw answer beside them, and a line where the two file
different facts is marked (`parity`).

    python -m amika_evals.character.learn_shapes character/learn-shapes.json --model gemma3:4b [--brain-dir DIR] [--url URL]
        [--brain swift --brain-exe "amika-phone-turn-mind --gguf ..."]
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
    from amika_brain import memory
    kept_as = getattr(memory, "they_line", lambda f: f)  # the store writes the person as "they"; an older tree does not
    return held, [(f, "unsaid/floor") for f in his if kept_as(f) not in held]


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


def run_swift(cases: list[dict], model: str, choice, out=print) -> dict:
    """The same lines through the Swift brain: its reply, its archive, its learn call and what its store files."""
    from amika_brain.about_him import about_him
    from amika_brain.memory import MemoryStore
    from amika_brain.ollama import learn_empty

    from . import brains

    rows = []
    for case in cases:
        line = case["line"]
        with tempfile.TemporaryDirectory() as home:
            opened = brains.open_brain(choice, None, model, harness.Variant("shipped", None), 4096,
                                       Path(home) / "memory.sqlite3")
            try:
                opened.mind.clock_now = datetime.fromisoformat(harness.DEFAULT_NOW)
                opened.pipe.call("start", max_turns=12, learn=True, learn_call=True, learn_idle_s=0.0, preread=False, splice=False)
                got = opened.pipe.call("turn", text=line, context=CONTEXT, note=False)
                reply = " ".join(str(s.get("text") or "") for s in got.get("segments") or []).strip()
                archived = opened.pipe.call("archive", turn_id=f"learn-{case['n']}", user=line, reply=reply,
                                            raw=str(got.get("raw") or reply))
                told = opened.pipe.call("wait_learning") if archived.get("learning") else {}
                held = [f["text"] for f in opened.pipe.call("facts")["facts"] if f.get("kind") == "learned"]
            finally:
                await_close(opened)
            raws = [str(r) for r in told.get("raw") or []]
            py = stages(raws[0] if raws else "", line, learn_empty, about_him)
        with tempfile.TemporaryDirectory() as home:
            store = MemoryStore(Path(home) / "memory.sqlite3")
            py_held, floor = filed_and_floor(py["his"], line, store)
            store.close()
        expect = re.compile(case["expect"], re.I) if case.get("expect") else None
        row = {"n": case["n"], "line": line, "reply": reply, "error": str(got.get("error") or told.get("error") or ""),
               "calls": int(told.get("calls") or 0), "parsed": py["parsed"], "written": py["written"], "filed": held,
               "dropped": py["dropped"] + floor, "parity": sorted(held) == sorted(py_held),
               "rule_match": bool(expect and any(expect.search(f) for f in held))}
        rows.append(row)
        out("LEARN " + json.dumps(row))
    filed = sum(r["rule_match"] for r in rows)
    out(f"learn-shapes: {model} (Swift brain, its own learn call and store): the rule's count, a filed fact matching "
        f"the line's meaning, {filed} of {len(rows)}; Python's steps on its answers filed the same on "
        f"{sum(r['parity'] for r in rows)} of {len(rows)}; the hand count decides")
    return {"model": model, "rows": rows, "rule_filed": filed}


def await_close(opened) -> None:
    import asyncio

    asyncio.run(opened.close())


def main(argv: Optional[list[str]] = None) -> None:
    ap = argparse.ArgumentParser(prog="amika_evals.character.learn_shapes")
    ap.add_argument("cases", type=Path)
    ap.add_argument("--model", default=harness.HER_MODEL)
    ap.add_argument("--url", default="http://127.0.0.1:11434")
    ap.add_argument("--brain-dir", type=Path, help="the amika-brain folder whose learn path runs (default this checkout's)")
    ap.add_argument("--brain", choices=("python", "swift"), default="python")
    ap.add_argument("--brain-exe", default="", help="swift: the brain's command line, binary first")
    args = ap.parse_args(argv)
    print(f"learn path: amika_brain from {use_brain(args.brain_dir)}")
    cases = json.loads(args.cases.read_text(encoding="utf-8"))
    if args.brain == "swift":
        from . import brains

        print(f"learn path: the Swift brain, {args.brain_exe or brains.DEFAULT_SWIFT}")
        run_swift(cases, args.model, brains.Choice("swift", args.brain_exe), out=print)
    else:
        run(cases, args.model, args.url)


if __name__ == "__main__":
    main()
