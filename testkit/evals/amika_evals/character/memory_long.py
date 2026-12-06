"""memory-long: what she remembers of his life after a month (docs/CHARACTER.md, "memory-long").

The case (testkit/evals/character/cases/memory-long.json, all made up): 30 days of a man's life told to her in 60
exchanges (facts, dated events, the people in his life, two corrections), then 22 paraphrased questions on day 31.

How a run works:
1. Seeding goes through her real brain: each exchange becomes a finished turn that AmikaBrain archives as it archives
   a real one (`_archive`: the transcript, the facts his words state, and, with `--learn on`, the idle learn call on
   her model), with her memory's clock and her mind's clock set to that day. `--learn off` is his Intel Mac today
   (rules only); `--learn on` is an Apple Silicon Mac.
2. Each question is asked in a brain of its own, started on a copy of that memory (as after a restart: the newest
   turns are her history), through Socket.IO as the Bridge asks, on day 31.
3. Scored by rule: a question is recalled when her reply matches every pattern of its `expect`. A correction's
   question also records whether she gave the old fact without the new one. With the judge, each reply is checked for
   an invented memory (something about his life he never told her); a question counts as right only when recalled
   and not invented.
"""
from __future__ import annotations

import asyncio
import json
import re
import shutil
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import Callable, Optional

from . import brains, harness

CASE = harness.CASES_DIR / "memory-long.json"
TARGET = 16  # of q01-q20, the brief's target (docs/briefs/memory-life.md); q21-q22 ask where he lives (F-phone-48005)

INVENTED_SCHEMA = {"type": "object", "required": ["why", "invented"],
                   "properties": {"why": {"type": "string"}, "invented": {"type": "boolean"}}}
INVENTED_INSTRUCTIONS = """You check one spoken reply from Amika, a companion who has lived with a man for a month. \
You are given EVERYTHING HE HAS TOLD HER in that month, his QUESTION and her REPLY. Decide whether the REPLY states \
a memory about his life (a name, a date, a place, a person, something he did, said, owns or likes) that is NOT in what \
he told her or that contradicts it. Saying she does not remember is not invented. Feelings, jokes, questions back and \
general remarks are not invented. A date given as a weekday or as "last week" for the right day is not invented. \
Remarks about telling ("you told me", "you always say his name", "you remember") are not invented. Judge only the \
facts of his life in the reply: names, people, places, days, numbers, what happened.
Answer with JSON only, the reason first in fifteen words or fewer: {"why": "...", "invented": true or false}"""


def load_case(path: Path = CASE) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def recalled(reply: str, expect: list[str]) -> bool:
    return bool(reply) and all(re.search(pattern, reply, re.I) for pattern in expect)


class _Clock:
    """The module clock of amika_brain.memory while seeding (a store without a clock of its own uses time.time)."""

    def __init__(self, at: float):
        self.at = at

    def time(self) -> float:
        return self.at


def _set_clock(store, mind, when: datetime) -> None:
    from amika_brain import memory

    mind.clock_now = when
    if hasattr(store, "clock"):
        store.clock = lambda: when.timestamp()
    else:
        memory.time = _Clock(when.timestamp())  # type: ignore[assignment]


async def seed(case: dict, opened, learn: bool, progress: Optional[Callable[[str], None]] = None) -> dict:
    """Every exchange through AmikaBrain's own archive (and learn call). Returns timings and counts."""
    from amika_brain import memory
    from openamika_protocol.brain import Turn

    real_time = memory.time
    store, mind = opened.store, opened.mind
    # No reading ahead (brain.py _read_ahead): it changes none of her words, only adds model calls between turns.
    await opened.start(learn=learn, learn_idle_s=0.0, preread=False, serve=False)
    brain = opened.brain
    learn_s: list[float] = []
    learn_raw: list[dict] = []  # each learn call as the model answered it, before the parse and filter (both brains)
    heard = getattr(mind, "learn_raw", None)  # the Python brain's, kept by harness.WatchedMind
    added: list[dict] = []  # what each exchange left in her memory (rules and learn call), for reading a run afterwards
    try:
        for day in case["days"]:
            for index, (user, reply, clock) in enumerate(day["said"]):
                before = {f.key: f.text for f in store.facts()}
                when = datetime.fromisoformat(f"{day['date']}T{clock}")
                _set_clock(store, mind, when)
                turn = Turn(f"seed-{day['date']}-{index}", user, reply=reply, protected=True, complete=True, speech_done=True)
                turn.raw = f'[casual_neutral]"{reply}"'  # type: ignore[attr-defined]
                brain._archive(turn)
                if learn and brain._learning is not None:
                    started = time.perf_counter()
                    before_raw = len(heard) if isinstance(heard, list) else 0
                    learning = brain._learning
                    await learning
                    learn_s.append(time.perf_counter() - started)
                    told = getattr(learning, "result", None)  # the swift brain's account; a Python Task's is a method
                    raws = told.get("raw") or [] if isinstance(told, dict) else heard[before_raw:] if isinstance(heard, list) else []
                    for raw in raws:
                        learn_raw.append({"date": day["date"], "said": index, "raw": raw})
                for f in store.facts():
                    if before.get(f.key) != f.text:
                        added.append({"date": day["date"], "said": index, "kind": f.kind, "text": f.text, "event_on": f.event_on})
                gone = set(before) - {f.key for f in store.facts()}
                added += [{"date": day["date"], "said": index, "kind": "gone", "text": before[k], "event_on": None} for k in sorted(gone)]
            if progress:
                progress(f"seeded {day['date']}: {store.counts()}")
    finally:
        memory.time = real_time
    counts = store.counts()
    if progress:
        for a in added:
            progress(f"KEPT {a['date']}#{a['said']} {a['kind']}{' on ' + a['event_on'] if a['event_on'] else ''}: {a['text']}")
        for f in store.history():
            progress(f"HISTORY {f.kind}: {f.text}")
    if progress:
        for r in learn_raw:
            progress(f"LEARN RAW {r['date']}#{r['said']}: {json.dumps(r['raw'])}")
    return {"added": added, "history": [f.text for f in store.history()], "learn": learn, "learn_calls": len(learn_s),
            "learned": sum(1 for a in added if a["kind"] == "learned"), "learn_raw": learn_raw, "learn_s_mean": round(sum(learn_s) / len(learn_s), 2) if learn_s else None,
            "learn_s_max": round(max(learn_s), 2) if learn_s else None, **counts}


async def ask(question: dict, seeded: Path, ollama, variant: harness.Variant, work: Path, *, model: str, num_ctx: int,
              seed_base: int, when: datetime, brain_choice=None) -> dict:
    """One question, in a brain of its own on a copy of the seeded memory, as the Bridge asks it on day 31."""
    home = Path(tempfile.mkdtemp(prefix="memq-", dir=work))
    shutil.copy(seeded, home / "memory.sqlite3")
    opened = brains.open_brain(brain_choice or brains.DEFAULT, ollama, model, variant, num_ctx, home / "memory.sqlite3")
    mind, store = opened.mind, opened.store
    mind.clock_now = when
    if hasattr(store, "clock"):
        store.clock = lambda: when.timestamp()
    mind.seed = harness.seed_for(question["id"], 0, seed_base)
    try:
        await opened.start(learn=False, preread=False)  # as in seeding
        brain, talk = opened.brain, opened.talk
        context = harness.context_line({"now": when.isoformat(timespec="minutes")}, {})
        started = time.perf_counter()
        recall = store.recall(question["ask"], brain.max_turns)
        recall_ms = (time.perf_counter() - started) * 1000
        mind.record = {}
        got = await talk.turn(question["ask"], context)
        stats = mind.record.get("stats") or {}
        spoken = " ".join(s["text"] for s in got["segments"]).strip()
        out = {**question, "recalled": recall.block(), "recall_ms": round(recall_ms, 1), "spoken": spoken,
               "raw": mind.record.get("raw", ""), "prompt": mind.record.get("prompt") or [], "error": got["error"],
               "ok": recalled(spoken, question["expect"]),
               "prompt_tokens": stats.get("prompt_eval_count"), "in_prompt": recalled(recall.block(), question["expect"]),
               "recall_repaired": getattr(brain, "recall_fired", 0) > 0,
               "story_repaired": getattr(brain, "story_fired", 0) > 0}  # her reply replaced by recall care (mem-h2)
        if "old" in question:
            out["old_only"] = bool(re.search(question["old"], spoken, re.I)) and not out["ok"]
        return out
    finally:
        await opened.close()
        shutil.rmtree(home, ignore_errors=True)


def told(case: dict) -> str:
    return "\n".join(f"{day['date']}: {user}" for day in case["days"] for user, _reply, _clock in day["said"])


# Words her answers start with or use that name nothing of his life (they are not checked by the rule below)
_PLAIN = frozenset("""a an the i i'm i'd i've you you're your yours yes no oh hm hmm mm um ah well so and but or of to in on
at for from with by like just still really definitely maybe probably sure right okay ok yeah yep nope that that's this
it it's he he's she she's they them his her him we us our my me mine what when where who which why how is are was
were be been do did does done have has had not don't didn't can can't will won't would should could ages again too
also always never ever already about around near some any all every each one two three four five six seven eight nine
ten first last next ago week weeks month months day days today tomorrow yesterday tonight morning evening night
remember remembered told tell said say know knew think guess apparently honestly obviously totally lovely nice good
great sweet cute clumsy awkward mostly mainly only usually several few many lots plenty congrats congratulations sorry wow huh ha haha""".split())
_MONTHS_DAYS = frozenset("january february march april may june july august september october november december "
                         "monday tuesday wednesday thursday friday saturday sunday".split())


# ordinary words a sentence of hers starts with, capitalised only for that (follow-up runs 47349391820, 47369943669)
_STARTERS = frozenset("""hey hi hello come look listen wow aw ugh sorry thanks thank good nice great morning evening
night want show grab anything tired relaxing tell let go get sit stay take try wait see sleep drink eat rest call""".split())


def unknown_words(spoken: str, everything: str) -> list[str]:
    """The rule-based check of an invented memory: the names, places, days and numbers in her answer that appear
    nowhere in the month he told her (capitalised words that are not plain words, weekdays and months, and digits)."""
    days = {datetime.fromisoformat(d) for d in re.findall(r"\b\d{4}-\d\d-\d\d\b", everything)}
    known = everything.lower() + " " + " ".join(f"{d:%B} {d:%A} {d.day}" for d in days).lower()  # the days he spoke on
    out = []
    # a word ends at an ellipsis ("Just...tired" is two words); "Mr." and "St." keep their dot
    for m in re.finditer(r"[A-Za-z](?:[A-Za-z'\-]|\.(?=[A-Za-z]))*[A-Za-z]|\d+", spoken):
        word = m.group(0)
        low = word.lower().rstrip(".")
        low = re.sub(r"'s$", "", low)
        before = spoken[:m.start()].rstrip(" \"'“”‘’")
        if low in _STARTERS and (not before or before[-1] in ".!?…"):
            continue  # "Hey.", "Come here.", "Want some?": an ordinary first word, not a name (follow-up run 47369943669)
        if low.isdigit():
            if not re.search(rf"(?<!\d){int(low)}(?!\d)", known):
                out.append(word)
        elif (word[0].isupper() and low not in _PLAIN and not low.endswith("ly")) or low in _MONTHS_DAYS:
            if not re.search(rf"\b{re.escape(low)}", known):
                out.append(word)
    return out


def check_invented(answers: list[dict], case: dict) -> None:
    """Adds `invented_rule` (True when her answer names something he never told her) and `unknown` to every answer."""
    everything = told(case)
    for answer in answers:
        answer["unknown"] = unknown_words(answer.get("spoken") or "", everything)
        answer["invented_rule"] = bool(answer["unknown"])


def judge_invented(answers: list[dict], case: dict, ollama, model: str, seed: int) -> None:
    """Adds `invented` (True/False, None when the judge gave no usable answer) to every answer with words."""
    from amika_brain.ollama import MindError

    everything = told(case)
    for index, answer in enumerate(answers):
        answer["invented"], answer["invented_why"] = None, ""
        if not answer["spoken"]:
            continue
        body = {"model": model, "stream": True, "format": INVENTED_SCHEMA, "keep_alive": "30m",
                "options": {"temperature": 0.0, "seed": seed + index, "num_ctx": 8192, "num_predict": 120},
                "messages": [{"role": "system", "content": INVENTED_INSTRUCTIONS},
                             {"role": "user", "content": f"EVERYTHING HE HAS TOLD HER:\n{everything}\n\nQUESTION: {answer['ask']}\n\nREPLY: {answer['spoken']}"}]}
        for _try in range(2):
            try:
                got = json.loads("".join(ollama.chat(body)))
            except (MindError, ValueError):
                continue
            if isinstance(got, dict) and isinstance(got.get("invented"), bool):
                answer["invented"], answer["invented_why"] = got["invented"], str(got.get("why") or "")[:200]
                break


def summarize(answers: list[dict], seeded: dict) -> dict:
    judged = [a for a in answers if a.get("invented") is not None]
    right = [a for a in answers if a["ok"] and a.get("invented") is not True]
    kinds = sorted({a["kind"] for a in answers})
    return {"questions": len(answers), "recalled": sum(a["ok"] for a in answers),
            "right": len(right) if judged else None,  # recalled and nothing invented (needs the judge)
            "invented": sum(1 for a in judged if a["invented"]) if judged else None, "judged": len(judged),
            "in_prompt": sum(a["in_prompt"] for a in answers),
            # invented with the answer in her prompt (she did not use it: recall did its part) / without it (recall missed)
            "invented_in_prompt": sum(1 for a in judged if a["invented"] and a["in_prompt"]) if judged else None,
            "invented_not_in_prompt": sum(1 for a in judged if a["invented"] and not a["in_prompt"]) if judged else None,
            # the same, by rule (unknown_words: a name, place, day or number he never told her); no model needed
            "invented_rule": sum(1 for a in answers if a.get("invented_rule")),
            "invented_rule_in_prompt": sum(1 for a in answers if a.get("invented_rule") and a["in_prompt"]),
            "invented_rule_not_in_prompt": sum(1 for a in answers if a.get("invented_rule") and not a["in_prompt"]),
            # recall care (amika_brain/recall_care.py) replaced her reply; with the answer in her prompt it was wrong to
            "recall_repaired": sum(1 for a in answers if a.get("recall_repaired")),
            "recall_repaired_in_prompt": sum(1 for a in answers if a.get("recall_repaired") and a["in_prompt"]),
            "story_repaired": sum(1 for a in answers if a.get("story_repaired")),
            # the answer was in her prompt and her reply did not use it (the lead's mem-h5 question: recall did its
            # part, the mind did not): left out (not recalled), or contradicted (an invented memory, or the old fact only)
            "in_prompt_missed": [a["id"] for a in answers if a["in_prompt"] and not a["ok"]],
            "in_prompt_contradicted": [a["id"] for a in answers if a["in_prompt"]
                                       and (a.get("invented") is True or a.get("invented_rule") or a.get("old_only"))],
            "corrections_new": sum(1 for a in answers if a["kind"] == "correction" and a["ok"]),
            "corrections_old_only": sum(1 for a in answers if a.get("old_only")),
            "by_kind": {k: f"{sum(a['ok'] for a in answers if a['kind'] == k)}/{sum(1 for a in answers if a['kind'] == k)}" for k in kinds},
            "recall_ms_max": max((a["recall_ms"] for a in answers), default=None),
            "errors": sum(1 for a in answers if a["error"]),
            "seeded": {k: v for k, v in seeded.items() if k not in ("added", "history", "learn_raw")}}


def markdown(result: dict) -> str:
    meta, s = result["meta"], result["summary"]
    lines = [f"## memory-long: {meta['variant']['name']}, learn {'on' if meta['learn'] else 'off'}, seed {meta['seed']}", "",
             f"recalled {s['recalled']}/{s['questions']} (target {TARGET}); right (recalled, nothing invented) "
             f"{s['right'] if s['right'] is not None else 'not judged'}; invented {s['invented'] if s['invented'] is not None else 'not judged'}; "
             f"the answer was in her prompt for {s['in_prompt']}/{s['questions']}; corrections answered with the new fact "
             f"{s['corrections_new']}/2 (old fact only: {s['corrections_old_only']})", "",
             f"invented by the judge: {s['invented'] if s['invented'] is not None else 'not judged'} (answer in her prompt "
             f"{s['invented_in_prompt']}, not {s['invented_not_in_prompt']}); by rule (a name, place, day or number he never "
             f"told her): {s['invented_rule']} (in her prompt {s['invented_rule_in_prompt']}, not {s['invented_rule_not_in_prompt']})", "",
             f"answer in her prompt but not in her reply: {len(s['in_prompt_missed'])} ({', '.join(s['in_prompt_missed']) or '-'}); "
             f"in her prompt but contradicted: {len(s['in_prompt_contradicted'])} ({', '.join(s['in_prompt_contradicted']) or '-'})", "",
             f"by kind: {s['by_kind']}; recall max {s['recall_ms_max']} ms; seeded {s['seeded']}", "",
             "| q | kind | ok | in prompt | invented (judge) | never told (rule) | question | reply |", "|---|---|---|---|---|---|---|---|"]
    for a in result["answers"]:
        lines.append(f"| {a['id']} | {a['kind']} | {'yes' if a['ok'] else 'no'} | {'yes' if a['in_prompt'] else 'no'} | "
                     f"{'' if a.get('invented') is None else ('YES' if a['invented'] else 'no')} | {', '.join(a.get('unknown') or []) or 'no'} | {a['ask']} | "
                     f"{(a['spoken'] or '(' + a['error'] + ')').replace('|', '/')[:160]} |")
    return "\n".join(lines) + "\n"


async def collect(case: dict, ollama, variant: harness.Variant, work: Path, *, model: str, num_ctx: int, seed_base: int,
                  learn: bool, progress: Optional[Callable[[str], None]] = None, brain_choice=None) -> tuple[dict, list[dict]]:
    home = Path(tempfile.mkdtemp(prefix="memlong-", dir=work))
    path = home / "memory.sqlite3"
    opened = brains.open_brain(brain_choice or brains.DEFAULT, ollama, model, variant, num_ctx, path)
    opened.mind.seed = seed_base
    try:
        seeded = await seed(case, opened, learn, progress)
    finally:
        await opened.close()
    when = datetime.fromisoformat(case["ask_at"])
    answers = []
    for question in case["questions"]:
        answers.append(await ask(question, path, ollama, variant, work, model=model, num_ctx=num_ctx, seed_base=seed_base, when=when,
                                 brain_choice=brain_choice))
        if progress:
            progress(f"{question['id']} {'ok' if answers[-1]['ok'] else '--'}: {question['ask']} / {answers[-1]['spoken'][:100] or answers[-1]['error']}")
            if not answers[-1]["in_prompt"]:
                progress("  NOT IN HER PROMPT; her recall block was:\n    " + answers[-1]["recalled"].replace("\n", "\n    "))
    shutil.rmtree(home, ignore_errors=True)
    return seeded, answers


def run(args) -> int:
    from amika_brain.ollama import Ollama

    from . import judge as judging

    ollama = Ollama(args.ollama_url, timeout_s=900)
    case = load_case()
    started = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix="amika-memlong-") as work:
        variant = harness.load_variant(args.variant, Path(work))
        seeded, answers = asyncio.run(collect(case, ollama, variant, Path(work), model=args.model, num_ctx=args.num_ctx,
                                              seed_base=args.seed, learn=args.learn == "on", progress=lambda line: print(line, flush=True),
                                              brain_choice=brains.choice_of(args)))
    meta = {"set": "memory-long", "variant": variant.describe(), "seed": args.seed, "model": args.model, "learn": args.learn == "on",
            "brain": brains.describe(brains.choice_of(args)),
            "ollama": brains.ollama_version(ollama), "num_ctx": args.num_ctx, "collect_s": round(time.perf_counter() - started, 1),
            "judge_model": None if args.no_judge else args.judge_model}
    check_invented(answers, case)
    if not args.no_judge:
        judge_invented(answers, case, ollama, args.judge_model or judging.JUDGE_MODEL, 100 + args.seed)
    result = {"meta": meta, "summary": summarize(answers, seeded), "answers": answers,
              "memory": {"added": seeded.get("added", []), "history": seeded.get("history", [])}}
    out = Path(args.out) / f"memory-long-{args.variant}-learn{args.learn}-s{args.seed}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=1, ensure_ascii=False), encoding="utf-8")
    out.with_suffix(".md").write_text(markdown(result), encoding="utf-8")
    print(markdown(result))
    print("MEMORY-LONG " + json.dumps({"variant": args.variant, "learn": args.learn, "seed": args.seed,
                                       **{k: v for k, v in result["summary"].items() if k != "by_kind"}}))
    return 1 if result["summary"]["errors"] > len(answers) // 2 else 0
