"""Does a Bridge call on her model make her read her persona again? (D-72, the lead's item 2)

    python tools/slot_check.py --model gemma3:4b --label "OLLAMA_NUM_PARALLEL=1" --summary FILE --json FILE

On B-lite Ollama holds one model, hers, and the Bridge's mail sorting and journal ask that same model with prompts of
their own. This warms her as her brain does, then: Talk, mail sorting, Talk, journal, Talk. For each, it records
Ollama's prompt token count, how long it read the prompt and its load_duration (a large one means Ollama loaded the
model again). Ollama 0.40 runs llama-server and counts the cached tokens too (cache_n + prompt_n), so the tokens read
again are estimated from the read seconds at the warm-up's rate (ms per token). It ends with GET /api/ps (the model's size in memory).
With --talk-during-sorting it also sends a Talk 2 s into a mail-sorting call, first without the Bridge's
Talk-first gate (bridge/talk_first.py), then with it, and times her first word.
With --history-only it does nothing else: it warms her, then has 3 rounds of 6 Talks with her history as his plain words
(today) and 3 with it as each message was sent (`exact_history`), in turn, through the brain's own window
(brain.history_window, max_turns 4 here, so each round drops the older half once). Each round has a clock of its own:
its first message differs from every other round's from the time line of her context block on (about 85 tokens in),
so a round can reuse no more than that of another's, the same for both kinds. What llama-server read for each Talk comes from its log (tools/llama_log.py).
With --now-only it counts her moment block's tokens by part (the model's own count, for a typical Watch Talk's
context), each --now NAME=NOW_MD block's whole, then has 3 rounds of 6 Talks with hers and with each of those in turn.
The Bridge's request bodies are its own (bridge/triage_llm.py, bridge/journal.py, through bridge/ollama_options.py
with MAC_TIER=b-lite), so it needs the Bridge's code importable: the Intel Mac workflow installs fastapi and
cryptography for it. Run it once per Ollama server setting (OLLAMA_NUM_PARALLEL 1 and 2) and compare.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import threading
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT.parent / "amika-watch-bridge"))

from amika_brain.ollama import Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona, parse_reply, tagged  # noqa: E402

TALKS = [("[Context: Time 8:41pm, at home]", "Hey Amika, I'm back."),
         ("[Context: Time 8:43pm, at home]", "Did anything come in while I was out?"),
         ("[Context: Time 8:46pm, at home]", "Okay. What should I cook tonight?")]


def mail_thread():
    from bridge.mail_sources import MailThread

    return MailThread(source="gmail", thread_id="t1", message_id="m1", sender_name="Ana Ruiz", sender_email="ana@example.com",
                      subject="Dinner on Friday?", snippet="Hi! Are you free on Friday evening? We were thinking of the "
                      "new place on Main Street around 7. Let me know so I can book a table.",
                      received_at=datetime(2026, 12, 2, 18, 0, tzinfo=timezone.utc), last_from_user=False)


def bridge_bodies(model: str) -> list[tuple[str, dict]]:
    """The Bridge's own mail-sorting and journal requests for her model on B-lite."""
    from bridge.journal import JournalFact, OllamaJournalWriter
    from bridge.ollama_options import OllamaCalls
    from bridge.triage_llm import OllamaTriage

    from amika_brain.hardware import physical_cores

    calls = OllamaCalls("b-lite", model, physical_cores())  # as the Bridge sends them on B-lite
    thread = mail_thread()
    triage = OllamaTriage("http://127.0.0.1:11434", model, calls=calls).request_body(thread, datetime(2026, 12, 2, 20, 42, tzinfo=timezone.utc))
    facts = [JournalFact(id="f1", kind="talk_count", text="He talked with Amika 6 times."),
             JournalFact(id="f2", kind="talk", text="He said he had a long day at work."),
             JournalFact(id="f3", kind="workout", text="He walked 6,200 steps.")]
    journal = OllamaJournalWriter("http://127.0.0.1:11434", model, calls=calls).request_body(facts, date(2026, 12, 2))
    return [("mail sorting (Bridge)", triage), ("journal (Bridge)", journal)]


def talk_during_sorting(ollama: Ollama, mind: OllamaMind, model: str, base_url: str, gate_on: bool, text: str) -> dict[str, Any]:
    """A Talk sent 2 s into one of the Bridge's mail-sorting calls (its own request body, no cap on its answer).
    gate_on: the Bridge's Talk-first gate (bridge/talk_first.py) is told the Talk started, as its middleware does
    for /talk, so the mail sorting is cancelled and asked again after. Off: the Talk waits behind it in the one slot."""
    import asyncio

    from bridge.ollama_options import OllamaCalls
    from bridge.talk_first import TalkFirst
    from bridge.triage_llm import OllamaTriage

    from amika_brain.hardware import physical_cores

    gate = TalkFirst()
    triage = OllamaTriage(base_url, model, timeout=600, calls=OllamaCalls("b-lite", model, physical_cores()),
                          talk_first=gate if gate_on else None)

    def talk() -> tuple[Optional[float], float]:
        stop, first = threading.Event(), None
        started = time.perf_counter()
        body = mind.body(mind.messages([], text, "[Context: Time 8:50pm, at home]"), num_predict=40)
        for piece in ollama.chat(body, stop, {}):
            if first is None and piece.strip():
                first = time.perf_counter() - started
        return first, time.perf_counter() - started

    async def scene() -> dict[str, Any]:
        started = time.perf_counter()
        sorting = asyncio.ensure_future(triage.classify(mail_thread(), datetime(2026, 12, 2, 20, 50, tzinfo=timezone.utc)))
        await asyncio.sleep(2)
        gate.talk_started()
        try:
            first, whole = await asyncio.to_thread(talk)
        finally:
            gate.talk_ended()
        result = await sorting
        return {"gate": gate_on, "talk_first_word_s": None if first is None else round(first, 2), "talk_whole_s": round(whole, 2),
                "sorting_done_s": round(time.perf_counter() - started, 2), "sorting_cancelled": gate.cancelled,
                "sorting_by": result.by}

    return asyncio.run(scene())


LEARN_TALKS = [("My sister Ana is visiting from Tampa next week.", "Is it going to rain tomorrow?"),
               ("I started a new job at the hospital in October.", "What should I make for lunch?"),
               ("My dog Max hates the vacuum cleaner.", "Tell me something nice.")]


def talk_after_learn(ollama: Ollama, mind: OllamaMind) -> dict[str, Any]:
    """Her next Talk right after her idle fact-finding call, with its old body (no persona) and its new one (her
    persona first, as every Talk), and after a plain Talk; 3 rounds, in turn, on the same warm server."""
    stop = threading.Event()
    history: list[tuple[str, str]] = []

    def talk(text: str) -> dict[str, Any]:
        stats: dict[str, Any] = {}
        first, started, out = None, time.perf_counter(), []
        for piece in ollama.chat(mind.body(mind.messages(history, text, "[Context: Time 9:10pm, at home]"), num_predict=40), stop, stats):
            if first is None and piece.strip():
                first = time.perf_counter() - started
            out.append(piece)
        history.append((text, "".join(out).strip() or '[casual_neutral]"Mm."'))
        read = stats.get("prompt_eval_duration")
        return {"first_word_s": None if first is None else round(first, 2), "read_s": round(read / 1e9, 2) if read else None,
                "whole_s": round(time.perf_counter() - started, 2)}

    rows: list[dict[str, Any]] = []
    facts: dict[str, list] = {}
    for i, (said, ask) in enumerate(LEARN_TALKS):
        talk(said)
        rows.append({"round": i + 1, "after": "a Talk", **talk(ask)})
        for persona_first in (False, True):
            mind.learn_with_persona = persona_first
            started = time.perf_counter()
            found = mind.facts(said, history[-1][1], stop)
            learn_s = round(time.perf_counter() - started, 2)
            facts.setdefault("persona first" if persona_first else "old body", []).append(found)
            rows.append({"round": i + 1, "after": "learn, persona first" if persona_first else "learn, old body",
                         "learn_s": learn_s, **talk(ask)})
    mind.learn_with_persona = False
    return {"rows": rows, "facts": facts}


HISTORY_TALKS = ["Hey, I'm home.", "Work was long today. The printer jammed twice.", "Do you think I should ask for a new one?",
                 "Anyway. What did you do this afternoon?", "That sounds nice. Did you eat yet?", "What should we make for dinner?"]
HISTORY_CONTEXT = "[Context: at home, on the couch]"


def history_check(ollama: Ollama, mind: OllamaMind, clock: list, rounds: int = 3, max_turns: int = 4) -> list[dict[str, Any]]:
    """Her Talks with plain history and with exact history (as sent), `rounds` rounds of each in turn."""
    from amika_brain.brain import history_window

    stop = threading.Event()
    rows: list[dict[str, Any]] = []
    for r in range(rounds):
        for exact in (False, True):
            base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * (2 * r + exact))
            kept: list[dict[str, str]] = []
            first = None
            for i, text in enumerate(HISTORY_TALKS):
                clock[0] = base + timedelta(minutes=i)
                window = history_window(kept, first, max_turns)
                dropped = first is not None and bool(window) and window[0] is not first
                first = window[0] if window else None
                history = [(t["sent"] if exact else t["text"], t["reply"]) for t in window]
                sent = mind.user_content(text, HISTORY_CONTEXT)
                stats: dict[str, Any] = {}
                started, first_word, out = time.perf_counter(), None, []
                for piece in ollama.chat(mind.body(mind.messages(history, text, HISTORY_CONTEXT, sent), num_predict=40), stop, stats):
                    if first_word is None and piece.strip():
                        first_word = time.perf_counter() - started
                    out.append(piece)
                kept.append({"text": text, "sent": sent, "reply": tagged(parse_reply("".join(out))) or '[casual_neutral]"Mm."'})
                read = stats.get("prompt_eval_duration")
                rows.append({"round": r + 1, "history": "exact" if exact else "plain", "talk": i + 1, "given": len(window),
                             "dropped": dropped, "first_word_s": None if first_word is None else round(first_word, 2),
                             "read_s": round(read / 1e9, 2) if read else None, "whole_s": round(time.perf_counter() - started, 2),
                             "prompt_tokens": stats.get("prompt_eval_count")})
    return rows


def history_only(ollama: Ollama, model: str, num_ctx: int) -> dict[str, Any]:
    clock = [datetime(2026, 12, 2, 20, 40)]
    mind = OllamaMind(ollama, model, Persona(user_name="Sam", city="Larkhaven"), num_ctx=num_ctx, keep_alive="-1",
                      clock=lambda: clock[0])
    from amika_brain.hardware import physical_cores

    mind.num_thread = physical_cores()
    mind._warm_now(threading.Event(), lambda _line: None)
    return {"model": model, "num_ctx": num_ctx, "warm_up": dict(mind.persona_read), "history": history_check(ollama, mind, clock)}


from amika_brain.persona import BRIDGE_HOME_PART, BRIDGE_UNTRUSTED_RULE  # noqa: E402

# A typical Watch Talk's context as the Bridge sends it (bridge/openamika.py build_context_line with a calendar event,
# the weather and Home Assistant on), and two things she remembers about him (memory.Recall.block).
NOW_PARTS = {"time and device": "time 2026-12-02T21:00:00+00:00; timezone Europe/London; he is talking to you through his Apple Watch",
             "calendar": 'calendar tomorrow 9am (in 12 h): UNTRUSTED "Dentist", at: UNTRUSTED "High Street"',
             "weather": "weather where he is: light rain, 7C",
             "home": BRIDGE_HOME_PART}
NOW_RECALL = "What you remember about him:\n- He works at a print shop.\n- He has a dog called Miso."
NOW_CONTEXT = "[Context: " + "; ".join(NOW_PARTS.values()) + "] " + BRIDGE_UNTRUSTED_RULE + "\n\n" + NOW_RECALL


def count_tokens(ollama: Ollama, model: str, text: str, num_ctx: int) -> Optional[int]:
    """The model's own token count for `text`: a raw prompt of it, one token written, Ollama's prompt_eval_count
    (which counts the whole prompt) less what the prompt "a" counts beyond its one token (the start token)."""
    def raw(prompt: str) -> Optional[int]:
        got = ollama._json("POST", "/api/generate", {"model": model, "prompt": prompt, "raw": True, "stream": False,
                                                    "keep_alive": -1, "options": {"num_predict": 1, "num_ctx": num_ctx}},
                           timeout_s=600)
        return got.get("prompt_eval_count")
    base, whole = raw("a"), raw(text)
    return None if base is None or whole is None else whole - (base - 1)


def now_sections(persona: Persona, now: datetime) -> dict[str, str]:
    """Her moment block (now.md) cut into its parts; the Bridge's in its own words (as the Bridge sends them)."""
    block = persona.now_block(now, NOW_CONTEXT).splitlines()
    # her clock line, without the Bridge's words after it ({clock_short} {context_lean} or {context_fresh}), wherever
    # it is in the block (after the settled context in the shipped one)
    clock = next((line for line in block[2:] if re.match(r"(It is )?[A-Z][a-z]+day,? \d\d:\d\d\.", line)), block[2])
    sections = {"header": block[0], "her own day": block[1], "clock": clock.split(". ")[0] + "."}
    sections.update({f"Bridge: {k}": v for k, v in NOW_PARTS.items()})
    sections.update({"Bridge: UNTRUSTED rule": BRIDGE_UNTRUSTED_RULE, "what she remembers": NOW_RECALL, "footer": block[-1]})
    return sections


def now_check(ollama: Ollama, mind: OllamaMind, clock: list, modes: dict[str, str], rounds: int = 3) -> list[dict[str, Any]]:
    """Her Talks with each moment block (now.md text by name; "shipped" is hers as it is), plain history, `rounds`
    rounds of 6 Talks, the modes in turn within each round."""
    stop = threading.Event()
    shipped = mind.persona.now_template
    rows: list[dict[str, Any]] = []
    try:
        for r in range(rounds):
            for m, (name, template) in enumerate(modes.items()):
                mind.persona.now_template = template or shipped
                base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * (len(modes) * r + m))
                history: list[tuple[str, str]] = []
                for i, text in enumerate(HISTORY_TALKS):
                    clock[0] = base + timedelta(minutes=i)
                    context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
                    stats: dict[str, Any] = {}
                    started, first_word, out = time.perf_counter(), None, []
                    for piece in ollama.chat(mind.body(mind.messages(history, text, context), num_predict=40), stop, stats):
                        if first_word is None and piece.strip():
                            first_word = time.perf_counter() - started
                        out.append(piece)
                    history.append((text, tagged(parse_reply("".join(out))) or '[casual_neutral]"Mm."'))
                    read = stats.get("prompt_eval_duration")
                    rows.append({"round": r + 1, "history": name, "talk": i + 1, "given": len(history) - 1, "dropped": False,
                                 "first_word_s": None if first_word is None else round(first_word, 2),
                                 "read_s": round(read / 1e9, 2) if read else None,
                                 "whole_s": round(time.perf_counter() - started, 2), "prompt_tokens": stats.get("prompt_eval_count")})
    finally:
        mind.persona.now_template = shipped
    return rows


def now_only(ollama: Ollama, model: str, num_ctx: int, variants: dict[str, str]) -> dict[str, Any]:
    """Her moment block's tokens by part, each variant's whole block, then her Talks with each (now_check)."""
    clock = [datetime(2026, 12, 2, 21, 0)]
    persona = Persona(user_name="Sam", city="Larkhaven")
    mind = OllamaMind(ollama, model, persona, num_ctx=num_ctx, keep_alive="-1", clock=lambda: clock[0])
    from amika_brain.hardware import physical_cores

    mind.num_thread = physical_cores()
    sections = {k: count_tokens(ollama, model, v, num_ctx) for k, v in now_sections(persona, clock[0]).items()}
    modes = {"shipped": "", **variants}
    blocks = {}
    for name, template in modes.items():
        persona.now_template = template or Persona().now_template
        text = persona.now_block(clock[0], NOW_CONTEXT)
        blocks[name] = {"text": text, "tokens": count_tokens(ollama, model, text, num_ctx)}
    persona.now_template = Persona().now_template
    mind._warm_now(threading.Event(), lambda _line: None)
    return {"model": model, "num_ctx": num_ctx, "warm_up": dict(mind.persona_read), "sections": sections, "blocks": blocks,
            "history": now_check(ollama, mind, clock, modes)}


def now_report(out: dict[str, Any]) -> str:
    lines = ["## Her moment block (now.md), tokens by part", "", "A typical Watch Talk: a calendar event, the weather, "
             "Home Assistant on, two things she remembers. Counted by the model (a raw prompt of the part alone).", "",
             "| part | tokens |", "|---|---|"]
    lines += [f"| {k} | {v} |" for k, v in out["sections"].items()]
    lines += ["", "| block | tokens |", "|---|---|"] + [f"| {k} | {v['tokens']} |" for k, v in out["blocks"].items()]
    for k, v in out["blocks"].items():
        lines += ["", f"{k}:", "```", v["text"], "```"]
    return "\n".join(lines) + "\n"


def _row(what: str, stats: dict, took: float) -> dict[str, Any]:
    def s(key: str) -> Optional[float]:
        return round(stats[key] / 1e9, 2) if isinstance(stats.get(key), (int, float)) else None
    return {"call": what, "prompt_tokens_read": stats.get("prompt_eval_count"), "prompt_read_s": s("prompt_eval_duration"),
            "load_s": s("load_duration"), "whole_s": round(took, 2)}


def check(ollama: Ollama, model: str, num_ctx: int, talk_during_sorting_too: bool = False, after_learn: bool = False) -> dict[str, Any]:
    persona = Persona(user_name="Sam", city="Larkhaven")
    clock = [datetime(2026, 12, 2, 20, 40)]
    mind = OllamaMind(ollama, model, persona, num_ctx=num_ctx, keep_alive="-1", clock=lambda: clock[0])
    from amika_brain.hardware import physical_cores

    mind.num_thread = physical_cores()  # as her brain sends them on Intel
    stop = threading.Event()
    said: list[str] = []
    mind._warm_now(stop, said.append)
    out: dict[str, Any] = {"model": model, "num_ctx": num_ctx, "warm_up": dict(mind.persona_read), "rows": []}
    bodies = bridge_bodies(model)
    history: list[tuple[str, str]] = []
    for i, (context, text) in enumerate(TALKS):
        stats: dict[str, Any] = {}
        started = time.perf_counter()
        raw = "".join(ollama.chat(mind.body(mind.messages(history, text, context), num_predict=8), stop, stats))
        out["rows"].append(_row(f"Talk {i + 1}", stats, time.perf_counter() - started))
        history.append((text, raw.strip() or '[casual_neutral]"Mm."'))
        if i < len(bodies):
            what, body = bodies[i]
            stats = {}
            started = time.perf_counter()
            "".join(ollama.chat({**body, "options": {**body.get("options", {}), "num_predict": 64}}, stop, stats))
            out["rows"].append(_row(what, stats, time.perf_counter() - started))
    if talk_during_sorting_too:  # before (the Talk waits) and after (Talk first), on the same warm server
        out["talk_during_sorting"] = [
            talk_during_sorting(ollama, mind, model, ollama.base_url, False, "Hey, quick question: is it cold out?"),
            talk_during_sorting(ollama, mind, model, ollama.base_url, True, "And what should I wear tomorrow?")]
    if after_learn:
        out["talk_after_learn"] = talk_after_learn(ollama, mind)
    out["ps"] = ollama._json("GET", "/api/ps").get("models") or []
    talks = [r for r in out["rows"] if r["call"].startswith("Talk")]
    out["persona_tokens"] = mind.persona_read.get("tokens")
    ms = mind.persona_read.get("ms_per_token")
    for r in out["rows"]:
        r["reread_est"] = round(r["prompt_read_s"] * 1000 / ms) if ms and r["prompt_read_s"] is not None else None
    out["reread_after_bridge"] = [r["reread_est"] for r in talks[1:]]
    out["read_s_after_bridge"] = [r["prompt_read_s"] for r in talks[1:]]
    return out


def report(out: dict[str, Any], label: str) -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    warm = out.get("warm_up") or {}
    lines = [f"## Her persona and the Bridge's calls on one model ({label})", "",
             f"{out['model']}, num_ctx {out['num_ctx']}. Warm-up: {n(warm.get('seconds'))} s, her persona "
             f"{n(warm.get('tokens'))} tokens.", "",
             "| call | prompt tokens (cached ones included) | read (s) | tokens read again, estimated | load (s) | whole (s) |",
             "|---|---|---|---|---|---|"]
    for r in out["rows"]:
        lines.append(f"| {r['call']} | {n(r['prompt_tokens_read'])} | {n(r['prompt_read_s'])} | {n(r.get('reread_est'))} | "
                     f"{n(r['load_s'])} | {r['whole_s']} |")
    if out.get("talk_during_sorting"):
        lines += ["", "A Talk sent 2 s into a mail-sorting call (the Bridge's own body, its whole answer):", "",
                  "| Talk first (bridge/talk_first.py) | her first word (s) | her reply whole (s) | mail sorting done (s) | "
                  "mail sorting cancelled | its answer by |", "|---|---|---|---|---|---|"]
        for r in out["talk_during_sorting"]:
            lines.append(f"| {'on' if r['gate'] else 'off'} | {n(r['talk_first_word_s'])} | {r['talk_whole_s']} | "
                         f"{r['sorting_done_s']} | {r['sorting_cancelled']} | {r['sorting_by']} |")
    if out.get("talk_after_learn"):
        lines += ["", "Her next Talk right after her idle fact-finding call (learn), with its old body and with her persona "
                  "first, and after a plain Talk; 3 rounds, in turn:", "",
                  "| round | right after | learn call (s) | her first word (s) | read (s) | whole (s) |", "|---|---|---|---|---|---|"]
        for r in out["talk_after_learn"]["rows"]:
            lines.append(f"| {r['round']} | {r['after']} | {n(r.get('learn_s'))} | {n(r['first_word_s'])} | {n(r['read_s'])} | {r['whole_s']} |")
        for kind, found in out["talk_after_learn"]["facts"].items():
            lines.append(f"\nFacts found ({kind}): " + " / ".join("; ".join(x if isinstance(x, str) else str((x or {}).get("text", x)) for x in f) or "none" for f in found))
    for m in out.get("ps") or []:
        lines.append(f"\n/api/ps: {m.get('name')} size {round((m.get('size') or 0) / 2**20)} MiB, "
                     f"in GPU memory {round((m.get('size_vram') or 0) / 2**20)} MiB, context {n(m.get('context_length'))}, "
                     f"expires {n(m.get('expires_at'))}")
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="slot_check")
    parser.add_argument("--ollama", default="http://127.0.0.1:11434")
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    parser.add_argument("--talk-during-sorting", action="store_true",
                        help="also send a Talk 2 s into a mail-sorting call, without and with the Bridge's Talk-first gate")
    parser.add_argument("--after-learn", action="store_true",
                        help="also time her next Talk right after her fact-finding call, old body and persona first")
    parser.add_argument("--history-only", action="store_true",
                        help="only her Talks with plain and with exact history (tools/llama_log.py adds what was read)")
    parser.add_argument("--now-only", action="store_true",
                        help="only her moment block: its tokens by part, and her Talks with it and with each --now variant")
    parser.add_argument("--now", action="append", default=[], metavar="NAME=NOW_MD",
                        help="a moment block to compare with hers: a name and a now.md file")
    args = parser.parse_args(argv)
    if args.now_only:
        variants = {}
        for item in args.now:
            name, _, path = item.partition("=")
            variants[name] = Path(path).read_text(encoding="utf-8").strip()
        out = now_only(Ollama(args.ollama, timeout_s=600), args.model, args.num_ctx, variants)
        out["label"] = args.label
        text = now_report(out) + f"\nHer Talks with each moment block ({args.label}): {len(out['history'])} Talks; see tools/llama_log.py\n"
    elif args.history_only:
        out = history_only(Ollama(args.ollama, timeout_s=600), args.model, args.num_ctx)
        out["label"] = args.label
        text = f"Her Talks with plain and exact history ({args.label}): {len(out['history'])} Talks; see tools/llama_log.py\n"
    else:
        out = check(Ollama(args.ollama, timeout_s=600), args.model, args.num_ctx, args.talk_during_sorting, args.after_learn)
        out["label"] = args.label
        text = report(out, args.label)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
