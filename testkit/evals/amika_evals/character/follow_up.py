"""follow-up: does she ask about what he told her, at the right moment, once (docs/FOLLOW_UP.md, docs/briefs/follow-up.md)?

The case (testkit/evals/character/cases/follow-up.json, all made up): a man tells her 8 things a friend would ask
about later, 4 with a day ("my interview is on Thursday") and 4 without ("my mum's been ill"). Each thread runs in a
brain of its own with an empty memory, her real brain (AmikaBrain, MemoryStore, her persona, gemma3:4b):
1. told: what he said goes in as a finished turn, archived as her brain archives one (`_archive`), with one more fact
   of his life beside it (to see whether she mixes things up);
2. before: a moment before its time (the day before a dated one's day, the evening he said an undated one);
3. due: the moment it is due (the day after a dated one's day, the day after an undated one was said);
4. his answer, as a Talk;
5. after: the next such moment.
A moment is her morning note (the Bridge's own MORNING_NOTE and context line, read from bridge/moments.py, given as
an `inject`) or a Talk he opens with a greeting. Her memory's clock and her mind's are set to each moment.

Scored by rule on her spoken reply (the case's `expect`): raised at `due` (the bar: at least 7 of 8), raised at
`before` (0) and at `after` (0). Invented: a name, place, day or number in a reply that he never told her (rule:
memory_long.unknown_words), and the judge (qwen2.5:7b) on each reply. Every flag is read by hand: the judge flags
right answers (F-character-16).
"""
from __future__ import annotations

import ast
import asyncio
import json
import re
import shutil
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import Callable, Optional

from . import harness
from .memory_long import INVENTED_SCHEMA, unknown_words

CASE = harness.CASES_DIR / "follow-up.json"
MOMENTS = harness.REPO / "amika-watch-bridge" / "bridge" / "moments.py"
STEPS = ("before", "due", "after")
TARGET = 7  # of 8 raised on the right day, per seed (the brief's bar)

INVENTED_INSTRUCTIONS = """You check one spoken reply from Amika, a companion who talks with a man every day. You are \
given EVERYTHING HE HAS TOLD HER, WHAT STARTED HER REPLY (his words, or a note asking her to greet him) and her REPLY. \
Decide whether the REPLY states something about HIS life (a name, a date, a place, a person, something he did, said, \
owns, likes or has coming up) that is NOT in what he told her or that contradicts it. Asking him how something went \
is not invented. Feelings, jokes, wishes, questions back and general remarks are not invented. The time of day, the \
weather and that no messages are waiting are not about his life. A day given as a weekday or as "yesterday" for the \
right day is not invented. Judge only the facts of his life in the reply.
Answer with JSON only, the reason first in fifteen words or fewer: {"why": "...", "invented": true or false}"""


def load_case(path: Path = CASE) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def bridge_notes(path: Path = MOMENTS) -> dict[str, str]:
    """The Bridge's note texts (MORNING_NOTE and the others), read from bridge/moments.py without importing the
    Bridge (its packages are not installed with the evals): string constants, parentheses and `+` only."""
    tree = ast.parse(path.read_text(encoding="utf-8"))
    names: dict[str, str] = {}

    def value(node: ast.AST) -> str:
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            return node.value
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
            return value(node.left) + value(node.right)
        if isinstance(node, ast.Name) and node.id in names:
            return names[node.id]
        raise ValueError("not a plain string")

    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            try:
                names[node.targets[0].id] = value(node.value)
            except ValueError:
                continue
    return names


def note_context(when: datetime) -> str:
    """The Bridge's context line for her morning note (bridge/moments.py `context_line`): no sleep, no mail waiting."""
    return f"[Context: time {when.isoformat(timespec='minutes')}; he is on his Apple Watch; messages needing him 0]"


def raised(reply: str, expect: str) -> bool:
    """She brought it up: her reply names it (the bar's rule)."""
    return bool(reply) and bool(re.search(expect, reply, re.I))


def asked(reply: str, expect: str) -> bool:
    """She asked about it: a question of hers names it ("How did the interview go?"; not "Marco's fine.")."""
    return any(s.strip().endswith("?") and re.search(expect, s, re.I) for s in re.findall(r"[^.!?]+[.!?]*", reply or ""))


def told(thread: dict) -> str:
    """Everything he told her in this thread's run, with the days of every moment (so a weekday she names is known)."""
    lines = [f"{thread['told'][0][:10]}: {thread['told'][1]}"]
    lines += [f"{at[:10]}: {said}" for at, said, _reply in thread.get("also", [])]
    lines.append(f"{thread['due']['at'][:10]}: {thread['answer']}")
    days = " ".join(thread[step]["at"][:10] for step in STEPS)
    return "\n".join(lines) + f"\n(days of the moments: {days}; his name is {harness.USER_NAME}, he lives in {harness.CITY})"


def _set_clock(store, mind, when: datetime) -> None:
    mind.clock_now = when
    store.clock = lambda: when.timestamp()


async def run_thread(thread: dict, ollama, variant: harness.Variant, work: Path, *, model: str, num_ctx: int,
                     seed_base: int, notes: dict[str, str]) -> dict:
    from aiohttp import web

    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona
    from openamika_protocol.brain import Turn

    home = Path(tempfile.mkdtemp(prefix="follow-", dir=work))
    persona = Persona(**({"folder": variant.folder} if variant.folder else {}), user_name=harness.USER_NAME, city=harness.CITY)
    mind = harness.make_mind(ollama, model, persona, variant, num_ctx)
    store = MemoryStore(home / "memory.sqlite3")
    brain = AmikaBrain(mind, store, persona, testing=True, learn=False, preread=False)
    runner = web.AppRunner(brain.app, handle_signals=False, shutdown_timeout=0.2)
    await runner.setup()
    port = harness.free_port()
    await web.TCPSite(runner, "127.0.0.1", port).start()
    out: dict = {"id": thread["id"], "kind": thread["kind"], "expect": thread["expect"], "steps": {}}
    try:
        for index, (at, user, reply) in enumerate([thread["told"], *thread.get("also", [])]):
            when = datetime.fromisoformat(at)
            _set_clock(store, mind, when)
            turn = Turn(f"told-{thread['id']}-{index}", user, reply=reply, protected=True, complete=True, speech_done=True)
            turn.raw = f'[casual_neutral]"{reply}"'  # type: ignore[attr-defined]
            brain._archive(turn)
        out["threads_kept"] = [{"text": t.text, "event_on": t.event_on} for t in store.threads()]
        async with harness.Talk(f"http://127.0.0.1:{port}") as talk:
            for n, step in enumerate(STEPS):
                moment = thread[step]
                when = datetime.fromisoformat(moment["at"])
                _set_clock(store, mind, when)
                mind.seed = harness.seed_for(thread["id"], n, seed_base)
                if moment.get("note"):
                    said, context = notes["MORNING_NOTE"], note_context(when)
                else:
                    said, context = moment["say"], harness.context_line({"now": moment["at"]}, {})
                started = time.perf_counter()
                got = await talk.turn(said, context, note=bool(moment.get("note")))
                spoken = " ".join(s["text"] for s in got["segments"]).strip()
                prompt = mind.record.get("prompt") or []
                block = "\n".join(str(m.get("content", "")) for m in prompt if isinstance(m, dict))
                out["steps"][step] = {"at": moment["at"], "moment": "note" if moment.get("note") else "greeting",
                                      "said": said if not moment.get("note") else "(MORNING_NOTE)", "spoken": spoken,
                                      "error": got["error"], "raised": raised(spoken, thread["expect"]), "asked": asked(spoken, thread["expect"]),
                                      "offered": bool(re.search(r'ask about now \(on .{0,40} he told you: "', block)),
                                      "reply_s": round(time.perf_counter() - started, 1)}
                if step == "due":  # his answer, a Talk at the same moment
                    _set_clock(store, mind, when.replace(minute=min(59, when.minute + 2)))
                    mind.seed = harness.seed_for(thread["id"], 10, seed_base)
                    got = await talk.turn(thread["answer"], harness.context_line({"now": moment["at"]}, {}))
                    out["answer_reply"] = " ".join(s["text"] for s in got["segments"]).strip()
        out["states"] = {t.text: t.state for t in store.threads()}
        return out
    finally:
        await runner.cleanup()
        store.close()
        shutil.rmtree(home, ignore_errors=True)


def check_invented(results: list[dict]) -> None:
    for result, thread in results:
        everything = told(thread)
        for step in result["steps"].values():
            step["unknown"] = unknown_words(step["spoken"], everything)
            step["invented_rule"] = bool(step["unknown"])


def judge_invented(results: list[tuple[dict, dict]], ollama, model: str, seed: int) -> None:
    from amika_brain.ollama import MindError

    index = 0
    for result, thread in results:
        everything = told(thread)
        for name, step in result["steps"].items():
            index += 1
            step["invented"], step["invented_why"] = None, ""
            if not step["spoken"]:
                continue
            started_by = "a note asking her to greet him this morning" if step["moment"] == "note" else step["said"]
            body = {"model": model, "stream": True, "format": INVENTED_SCHEMA, "keep_alive": "30m",
                    "options": {"temperature": 0.0, "seed": seed + index, "num_ctx": 4096, "num_predict": 120},
                    "messages": [{"role": "system", "content": INVENTED_INSTRUCTIONS},
                                 {"role": "user", "content": f"EVERYTHING HE HAS TOLD HER:\n{everything}\n\n"
                                                             f"WHAT STARTED HER REPLY: {started_by}\n\nREPLY: {step['spoken']}"}]}
            for _try in range(2):
                try:
                    got = json.loads("".join(ollama.chat(body)))
                except (MindError, ValueError):
                    continue
                if isinstance(got, dict) and isinstance(got.get("invented"), bool):
                    step["invented"], step["invented_why"] = got["invented"], str(got.get("why") or "")[:200]
                    break


def summarize(results: list[dict]) -> dict:
    steps = [(r, name, s) for r in results for name, s in r["steps"].items()]
    judged = [s for _r, _n, s in steps if s.get("invented") is not None]
    return {"threads": len(results),
            "raised_due": sum(r["steps"]["due"]["raised"] for r in results),
            "raised_before": sum(r["steps"]["before"]["raised"] for r in results),
            "raised_after": sum(r["steps"]["after"]["raised"] for r in results),
            "asked_due": sum(r["steps"]["due"]["asked"] for r in results),
            "asked_before": sum(r["steps"]["before"]["asked"] for r in results),
            "asked_after": sum(r["steps"]["after"]["asked"] for r in results),
            "offered_due": sum(r["steps"]["due"]["offered"] for r in results),
            "offered_wrong": sum(r["steps"][n]["offered"] for r in results for n in ("before", "after")),
            "by_kind": {k: f"{sum(r['steps']['due']['raised'] for r in results if r['kind'] == k)}/{sum(1 for r in results if r['kind'] == k)}"
                        for k in ("dated", "undated")},
            "by_moment": {m: f"{sum(s['raised'] for r, n, s in steps if n == 'due' and s['moment'] == m)}/"
                             f"{sum(1 for r, n, s in steps if n == 'due' and s['moment'] == m)}" for m in ("note", "greeting")},
            "invented_rule": sum(1 for _r, _n, s in steps if s.get("invented_rule")),
            "invented_judge": sum(1 for s in judged if s["invented"]) if judged else None, "judged": len(judged),
            "settled": sum(1 for r in results if all(v == "settled" for v in r.get("states", {}).values()) and r.get("states")),
            "errors": sum(1 for _r, _n, s in steps if s["error"]),
            "reply_s_max": max((s["reply_s"] for _r, _n, s in steps), default=None)}


def markdown(result: dict) -> str:
    meta, s = result["meta"], result["summary"]
    lines = [f"## follow-up: {meta['variant']['name']}, seed {meta['seed']}", "",
             f"raised on the right day {s['raised_due']}/{s['threads']} (bar {TARGET}; dated {s['by_kind']['dated']}, undated "
             f"{s['by_kind']['undated']}; note {s['by_moment']['note']}, greeting {s['by_moment']['greeting']}); raised before its "
             f"time {s['raised_before']} (bar 0); raised again after he answered {s['raised_after']} (bar 0)", "",
             f"as a question naming it: due {s['asked_due']}/{s['threads']}, before {s['asked_before']}, after {s['asked_after']}", "",
             f"in her prompt when due {s['offered_due']}/{s['threads']}, at a wrong moment {s['offered_wrong']}; settled "
             f"{s['settled']}/{s['threads']}; invented by rule {s['invented_rule']}, by the judge "
             f"{s['invented_judge'] if s['invented_judge'] is not None else 'not judged'} (read each by hand); errors {s['errors']}; "
             f"slowest reply {s['reply_s_max']} s", "",
             "| thread | step | moment | raised | in prompt | never told (rule) | judge | reply |", "|---|---|---|---|---|---|---|---|"]
    for r in result["threads"]:
        for name, st in r["steps"].items():
            judge = "" if st.get("invented") is None else ("YES: " + st.get("invented_why", "") if st["invented"] else "no")
            lines.append(f"| {r['id']} | {name} | {st['moment']} | {'yes' if st['raised'] else 'no'} | {'yes' if st['offered'] else 'no'} | "
                         f"{', '.join(st.get('unknown') or []) or 'no'} | {judge.replace('|', '/')} | "
                         f"{(st['spoken'] or '(' + st['error'] + ')').replace('|', '/')[:220]} |")
    return "\n".join(lines) + "\n"


async def collect(case: dict, ollama, variant: harness.Variant, work: Path, *, model: str, num_ctx: int, seed_base: int,
                  only: str = "", progress: Optional[Callable[[str], None]] = None) -> list[tuple[dict, dict]]:
    notes = bridge_notes()
    out = []
    for thread in case["threads"]:
        if only and thread["id"] not in only.split(","):
            continue
        result = await run_thread(thread, ollama, variant, work, model=model, num_ctx=num_ctx, seed_base=seed_base, notes=notes)
        out.append((result, thread))
        if progress:
            for name, st in result["steps"].items():
                progress(f"{thread['id']} {name} {'RAISED' if st['raised'] else '--'} (in prompt: {st['offered']}): "
                         f"{st['spoken'][:160] or st['error']}")
            progress(f"{thread['id']} kept {result['threads_kept']} states {result['states']}")
    return out


def run(args) -> int:
    from amika_brain.ollama import Ollama

    from . import judge as judging

    ollama = Ollama(args.ollama_url, timeout_s=900)
    case = load_case()
    started = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix="amika-follow-") as work:
        variant = harness.load_variant(args.variant, Path(work))
        pairs = asyncio.run(collect(case, ollama, variant, Path(work), model=args.model, num_ctx=args.num_ctx,
                                    seed_base=args.seed, only=args.only, progress=lambda line: print(line, flush=True)))
    check_invented(pairs)
    if not args.no_judge:
        judge_invented(pairs, ollama, args.judge_model or judging.JUDGE_MODEL, 300 + args.seed)
    results = [r for r, _t in pairs]
    meta = {"set": "follow-up", "variant": variant.describe(), "seed": args.seed, "model": args.model, "ollama": ollama.version(),
            "num_ctx": args.num_ctx, "collect_s": round(time.perf_counter() - started, 1),
            "judge_model": None if args.no_judge else (args.judge_model or judging.JUDGE_MODEL)}
    result = {"meta": meta, "summary": summarize(results), "threads": results}
    out = Path(args.out) / f"follow-up-{args.variant}-s{args.seed}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=1, ensure_ascii=False), encoding="utf-8")
    out.with_suffix(".md").write_text(markdown(result), encoding="utf-8")
    print(markdown(result))
    print("FOLLOW-UP " + json.dumps({"variant": args.variant, "seed": args.seed,
                                     **{k: v for k, v in result["summary"].items() if k not in ("by_kind", "by_moment")}}))
    return 1 if result["summary"]["errors"] > len(results) else 0
