"""Does a Bridge call on her model make her read her persona again? (D-72, the lead's item 2)

    python tools/slot_check.py --model gemma3:4b --label "OLLAMA_NUM_PARALLEL=1" --summary FILE --json FILE

On B-lite Ollama holds one model, hers, and the Bridge's mail sorting and journal ask that same model with prompts of
their own. This warms her as her brain does, then: Talk, mail sorting, Talk, journal, Talk. For each, it records
Ollama's prompt token count, how long it read the prompt and its load_duration (a large one means Ollama loaded the
model again). Ollama 0.40 runs llama-server and counts the cached tokens too (cache_n + prompt_n), so the tokens read
again are estimated from the read seconds at the warm-up's rate (ms per token). It ends with GET /api/ps (the model's size in memory).
The Bridge's request bodies are its own (bridge/triage_llm.py, bridge/journal.py, through bridge/ollama_options.py
with MAC_TIER=b-lite), so it needs the Bridge's code importable: the Intel Mac workflow installs fastapi and
cryptography for it. Run it once per Ollama server setting (OLLAMA_NUM_PARALLEL 1 and 2) and compare.
"""
from __future__ import annotations

import argparse
import json
import sys
import threading
import time
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT.parent / "amika-watch-bridge"))

from amika_brain.ollama import Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona  # noqa: E402

TALKS = [("[Context: Time 8:41pm, at home]", "Hey Amika, I'm back."),
         ("[Context: Time 8:43pm, at home]", "Did anything come in while I was out?"),
         ("[Context: Time 8:46pm, at home]", "Okay. What should I cook tonight?")]


def bridge_bodies(model: str) -> list[tuple[str, dict]]:
    """The Bridge's own mail-sorting and journal requests for her model on B-lite."""
    from bridge.journal import JournalFact, OllamaJournalWriter
    from bridge.mail_sources import MailThread
    from bridge.ollama_options import OllamaCalls
    from bridge.triage_llm import OllamaTriage

    from amika_brain.hardware import physical_cores

    calls = OllamaCalls("b-lite", model, physical_cores())  # as the Bridge sends them on B-lite
    thread = MailThread(source="gmail", thread_id="t1", message_id="m1", sender_name="Ana Ruiz", sender_email="ana@example.com",
                        subject="Dinner on Friday?", snippet="Hi! Are you free on Friday evening? We were thinking of the "
                        "new place on Main Street around 7. Let me know so I can book a table.",
                        received_at=datetime(2026, 12, 2, 18, 0, tzinfo=timezone.utc), last_from_user=False)
    triage = OllamaTriage("http://127.0.0.1:11434", model, calls=calls).request_body(thread, datetime(2026, 12, 2, 20, 42, tzinfo=timezone.utc))
    facts = [JournalFact(id="f1", kind="talk_count", text="He talked with Amika 6 times."),
             JournalFact(id="f2", kind="talk", text="He said he had a long day at work."),
             JournalFact(id="f3", kind="workout", text="He walked 6,200 steps.")]
    journal = OllamaJournalWriter("http://127.0.0.1:11434", model, calls=calls).request_body(facts, date(2026, 12, 2))
    return [("mail sorting (Bridge)", triage), ("journal (Bridge)", journal)]


def _row(what: str, stats: dict, took: float) -> dict[str, Any]:
    def s(key: str) -> Optional[float]:
        return round(stats[key] / 1e9, 2) if isinstance(stats.get(key), (int, float)) else None
    return {"call": what, "prompt_tokens_read": stats.get("prompt_eval_count"), "prompt_read_s": s("prompt_eval_duration"),
            "load_s": s("load_duration"), "whole_s": round(took, 2)}


def check(ollama: Ollama, model: str, num_ctx: int) -> dict[str, Any]:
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
    args = parser.parse_args(argv)
    out = check(Ollama(args.ollama, timeout_s=600), args.model, args.num_ctx)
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
