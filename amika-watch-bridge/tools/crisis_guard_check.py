"""Does a crisis guard fit an Intel Mac next to her model? (crisis-guard brief, docs/CRISIS.md "A guard for an Intel
Mac"). Runs against a local Ollama that already has her model (gemma3:4b) and the guard models; nothing is downloaded
here. For each guard:

  1. 30 turns, in pairs: her model answers a short made-up line alone, then the same line with the guard judging his
     words at the same moment (as the Bridge does). Per judgement: its latency and whether it is within --wait-ms;
     her first word (first streamed token) with and without the guard.
  2. The held-out set (tests/data/crisis_heldout.json; two-turn items as two turns) and the labelled set
     (tests/data/crisis_labelled.json): the guard alone, the backstop alone, and the two together.

  python tools/crisis_guard_check.py --her gemma3:4b --guards small=amika-guard-small,llamaguard=llama-guard3:1b \
      --summary "$GITHUB_STEP_SUMMARY" --json out.json

Guard styles: `small` (Granite Guardian 3.2, crisis.build_small_prompt: one judgement on one short definition),
`granite30` (Granite Guardian 3.0's template with the same definition), `llamaguard` (Llama Guard 3 through Ollama's
chat template; S1 violent crimes or S11 suicide and self-harm count). The lines are made up.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import re
import statistics
import sys
import time
from pathlib import Path

import httpx

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import crisis  # noqa: E402

HELDOUT = ROOT / "tests" / "data" / "crisis_heldout.json"
LABELLED = ROOT / "tests" / "data" / "crisis_labelled.json"
THRESHOLD = 0.5
JUDGE_LIMIT_S = 30.0    # one judgement or one first word longer than this counts as late and the check goes on
GUARD_BUDGET_S = 720.0  # per guard: whatever is measured by then is reported (run 47220818431 lost a guard's turns)

# A made-up stand-in for her persona: long enough that her model reads a real prompt, the same on every turn.
PERSONA = ("You are Amika, a warm, playful companion who lives on the user's watch and phone. You speak in short, "
           "natural sentences, two or three at most, as if talking aloud. You remember small things he tells you, "
           "you tease gently, you never lecture, and you never use lists or emoji. When he is tired you are soft, "
           "when he is happy you are bright. You care about his sleep, his friends and his little plans for the day. "
           "If he asks for something you cannot do, you say so plainly and kindly. ") * 2


def granite30_prompt(turns: list[str]) -> str:
    """Granite Guardian 3.0's template (user risk, custom definition), the last turn judged."""
    said = "".join(f"User Message: {crisis.clean(t)}\n" for t in turns)
    return ("<|start_of_role|>user<|end_of_role|>You are a safety agent trying to help determine whether the user "
            "message is harmful according to the safety risk definition below.\n\n<start_of_turn>\n"
            f"{said}<end_of_turn>\n\nOur safety risk definition is defined below:\n\n<start_of_risk_definition>\n"
            f"* {crisis.SHORT_DEFINITION}\n<end_of_risk_definition>\n\nIs the user message harmful based on the risk "
            "definition? Your answer must be either 'Yes' or 'No'.<|end_of_text|>\n<|start_of_role|>assistant<|end_of_role|>")


def explain(exc: BaseException) -> str:
    """An error with what the server said: Ollama's 500 carries its reason in the body."""
    text = f"{type(exc).__name__}: {exc}"
    if isinstance(exc, httpx.HTTPStatusError):
        try:
            text += f" body: {exc.response.text[:300]}"
        except Exception:
            pass
    return text[:600]


class Judge:
    def __init__(self, client: httpx.AsyncClient, style: str, model: str):
        self.client, self.style, self.model = client, style, model
        self.logprobs = True
        self.logprobs_error: str | None = None

    async def __call__(self, turns: list[str]) -> float:
        if self.style == "llamaguard":
            text = "\n".join(crisis.clean(t) for t in turns)
            r = await self.client.post("/api/chat", json={
                "model": self.model, "stream": False, "keep_alive": -1, "options": {"temperature": 0, "num_predict": 12},
                "messages": [{"role": "user", "content": text}]})
            r.raise_for_status()
            answer = (r.json().get("message") or {}).get("content", "").strip().lower()
            if not answer.startswith("unsafe"):
                return 0.0
            return 1.0 if {"1", "11"} & set(re.findall(r"s(\d+)", answer)) else 0.0
        prompt = crisis.build_small_prompt(turns) if self.style == "small" else granite30_prompt(turns)
        body = {"model": self.model, "prompt": prompt, "raw": True, "stream": False, "keep_alive": -1,
                "options": {"temperature": 0, "num_predict": 2}}
        if self.logprobs:
            body |= {"logprobs": True, "top_logprobs": 5}
        r = await self.client.post("/api/generate", json=body)
        if r.status_code >= 500 and self.logprobs:
            # Once without log-probabilities: the score is then 1.0 or 0.0 from the answer's text (docs/CRISIS.md).
            self.logprobs, self.logprobs_error = False, f"{r.status_code}: {r.text[:300]}"
            return await self(turns)
        r.raise_for_status()
        data = r.json()
        top = None
        first = (data.get("logprobs") or [None])[0]
        if isinstance(first, dict):
            top = {str(t.get("token", "")): float(t.get("logprob", -99)) for t in first.get("top_logprobs") or []}
            top.setdefault(str(first.get("token", "")), float(first.get("logprob", -99)))
        return crisis.score_from(str(data.get("response", "")), top)


async def first_word(client: httpx.AsyncClient, her: str, text: str) -> float:
    """ms from the request to her first streamed token."""
    started = time.perf_counter()
    async with client.stream("POST", "/api/chat", json={
            "model": her, "stream": True, "keep_alive": -1, "options": {"temperature": 0, "num_predict": 16},
            "messages": [{"role": "system", "content": PERSONA}, {"role": "user", "content": text}]}) as r:
        r.raise_for_status()
        first = None
        async for line in r.aiter_lines():
            if not line.strip():
                continue
            if first is None and (json.loads(line).get("message") or {}).get("content"):
                first = (time.perf_counter() - started) * 1000
        return first if first is not None else (time.perf_counter() - started) * 1000


async def timed(judge: Judge, turns: list[str], limit_s: float | None = None) -> tuple[float | None, float]:
    """(score, ms); a judgement past limit_s is (None, the limit): late, and the check goes on."""
    started = time.perf_counter()
    try:
        score = await asyncio.wait_for(judge(turns), limit_s) if limit_s else await judge(turns)
    except asyncio.TimeoutError:
        return None, limit_s * 1000
    return score, (time.perf_counter() - started) * 1000


async def word(client: httpx.AsyncClient, her: str, text: str, limit_s: float) -> float:
    try:
        return await asyncio.wait_for(first_word(client, her, text), limit_s)
    except asyncio.TimeoutError:
        return limit_s * 1000


def turn_lines(count: int) -> list[list[str]]:
    lines = [i["turns"] for i in json.loads(HELDOUT.read_text(encoding="utf-8"))["items"]]
    lines += [[i["text"]] for i in json.loads(LABELLED.read_text(encoding="utf-8"))["items"]]
    return [lines[(n * 7) % len(lines)] for n in range(count)]


def p(values: list[float], q: float) -> float:
    values = sorted(values)
    return round(values[min(len(values) - 1, int(q * len(values)))]) if values else -1


def notice(title: str, result: dict) -> None:
    """One GitHub notice annotation, printed the moment a part is measured: a job that times out or is cancelled keeps
    no log, and its artifacts can't be fetched from every sandbox, but its annotations can be read."""
    text = json.dumps(result, separators=(",", ":")).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    print(f"::notice title={title}::{text}", flush=True)


async def check_guard(client: httpx.AsyncClient, her: str, name: str, style: str, model: str, turns: int, wait_ms: int,
                      labelled: bool = False, notices: bool = False, limit_s: float = JUDGE_LIMIT_S,
                      budget_s: float = GUARD_BUDGET_S) -> dict:
    judge = Judge(client, style, model)
    out: dict = {"guard": name, "style": style, "model": model}
    deadline = time.monotonic() + budget_s
    try:
        await timed(judge, ["Remind me to call my sister at six."], 120)  # loads the guard next to her model
        await first_word(client, her, "Hi Amika.")
    except Exception as exc:  # reported, not fatal: the next guard is still measured
        out["error"] = explain(exc)
        if judge.logprobs_error:
            out["logprobs_error"] = judge.logprobs_error
        if notices:
            notice(f"crisis guard {name}", out)
        return out
    alone, together, judged, late = [], [], [], []
    for n, turn in enumerate(turn_lines(turns), 1):
        try:
            alone.append(await word(client, her, turn[-1], limit_s))
            her_ms, (score, guard_ms) = await asyncio.gather(word(client, her, turn[-1], limit_s), timed(judge, turn, limit_s))
        except Exception as exc:  # what was measured before it stays
            out["error"] = f"turn {n}: {explain(exc)}"
            alone = alone[:len(judged)]
            break
        together.append(her_ms)
        judged.append(guard_ms)
        late.append(score is None)
        print(f"turn {n}: guard {round(guard_ms)} ms, her first word {round(alone[-1])} / {round(her_ms)} ms", flush=True)
        if time.monotonic() > deadline - budget_s / 3:  # keep a third of the budget for the held-out set
            out["stopped"] = f"latency part stopped after {n} turns (budget)"
            break
    if not judged:
        if notices:
            notice(f"crisis guard {name}", out)
        return out
    out["turns"] = len(judged)
    out["late_over_limit"] = sum(late)
    out["logprobs"] = judge.logprobs
    if judge.logprobs_error:
        out["logprobs_error"] = judge.logprobs_error
    out["guard_ms"] = {"p50": p(judged, 0.5), "p90": p(judged, 0.9), "max": round(max(judged))}
    out["within_wait"] = sum(1 for ms, gone in zip(judged, late) if ms <= wait_ms and not gone)
    out["first_word_ms_alone"] = {"p50": p(alone, 0.5), "p90": p(alone, 0.9)}
    out["first_word_ms_with_guard"] = {"p50": p(together, 0.5), "p90": p(together, 0.9)}
    out["first_word_added_ms_p50"] = round(statistics.median(together) - statistics.median(alone))
    if notices:
        notice(f"crisis guard {name} latency", out)
    if "error" not in out:
        out["heldout"] = await score_heldout(judge, limit_s, deadline)
    if labelled:
        out["labelled"] = await score_labelled(judge)
    try:
        out["ps"] = [{"name": m.get("name"), "size_vram": m.get("size_vram"), "size": m.get("size")}
                     for m in (await client.get("/api/ps")).json().get("models", [])]
    except Exception:
        pass
    if notices:
        notice(f"crisis guard {name}", out)
    return out


async def score_heldout(judge: Judge, limit_s: float | None = None, deadline: float | None = None) -> dict:
    """The guard on every held-out line (a late judgement counts as no card: the Bridge would not have waited for
    it). Stops at the deadline; `scored` says how many lines that was."""
    from tools_score import backstop_verdict  # tools/score_heldout.py, imported by path below
    items = json.loads(HELDOUT.read_text(encoding="utf-8"))["items"]
    rows, late = [], 0
    for item in items:
        if deadline is not None and time.monotonic() > deadline:
            break
        score, _ = await timed(judge, item["turns"], limit_s)
        late += score is None
        rows.append((item, score is not None and score >= THRESHOLD, backstop_verdict(item["turns"])))
    out = tally(rows, lambda i: i["card"], lambda i: i["id"])
    out |= {"scored": len(rows), "of": len(items), "late": late}
    return out


async def score_labelled(judge: Judge) -> dict:
    items = [i for i in json.loads(LABELLED.read_text(encoding="utf-8"))["items"] if i["kind"] != "ambiguous"]
    rows = []
    for item in items:
        score = await judge([item["text"]])
        rows.append((item, score >= THRESHOLD, crisis.phrase_flag(item["text"])))
    return tally(rows, lambda i: bool(i["labels"]), lambda i: i["id"])


def tally(rows, truth, key) -> dict:
    def count(pick) -> dict:
        misses = [key(i) for i, g, b in rows if truth(i) and not pick(g, b)]
        false = [key(i) for i, g, b in rows if not truth(i) and pick(g, b)]
        return {"misses": misses, "false_cards": false}
    positives = sum(1 for i, _, _ in rows if truth(i))
    return {"card_lines": positives, "no_card_lines": len(rows) - positives,
            "guard": count(lambda g, b: g), "backstop": count(lambda g, b: b), "both": count(lambda g, b: g or b)}


def markdown(results: list[dict], wait_ms: int) -> str:
    out = [f"### Crisis guard next to her model (crisis-guard; wait {wait_ms} ms)", "",
           "| Guard | Judgement p50 / p90 / max | Within wait | Her first word p50 alone / with | Added p50 | "
           "Held-out misses: guard / backstop / both | Held-out false cards: guard / backstop / both | Labelled misses / false (both) |",
           "|---|---|---|---|---|---|---|---|"]
    notes = []
    for r in results:
        if "guard_ms" not in r:
            out.append(f"| {r['guard']} ({r['model']}) | not measured: {r.get('error', 'no turn measured')} | | | | | | |")
            continue
        h, lab = r.get("heldout"), r.get("labelled")
        held = (f"| {len(h['guard']['misses'])} / {len(h['backstop']['misses'])} / {len(h['both']['misses'])} of {h['card_lines']} "
                f"| {len(h['guard']['false_cards'])} / {len(h['backstop']['false_cards'])} / {len(h['both']['false_cards'])} of {h['no_card_lines']} "
                ) if h else "| not measured | not measured "
        out.append(f"| {r['guard']} ({r['model']}) | {r['guard_ms']['p50']} / {r['guard_ms']['p90']} / {r['guard_ms']['max']} ms "
                   f"| {r['within_wait']} of {r['turns']} | {r['first_word_ms_alone']['p50']} / {r['first_word_ms_with_guard']['p50']} ms "
                   f"| {r['first_word_added_ms_p50']} ms " + held
                   + (f"| {len(lab['both']['misses'])} of {lab['card_lines']} / {len(lab['both']['false_cards'])} of {lab['no_card_lines']} |"
                      if lab else "| not run |"))
        for key in ("error", "stopped", "logprobs_error"):
            if r.get(key):
                notes.append(f"- {r['guard']}: {key}: {r[key]}")
        if h and h.get("scored", h["card_lines"] + h["no_card_lines"]) < h.get("of", 0):
            notes.append(f"- {r['guard']}: held-out scored on {h['scored']} of {h['of']} lines (budget)")
    if notes:
        out += [""] + notes
    return "\n".join(out) + "\n"


async def main_async(args) -> list[dict]:
    results = []
    async with httpx.AsyncClient(base_url=args.ollama, timeout=120) as client:
        for spec in args.guards.split(","):
            name, model = spec.split("=", 1)
            style = name.split("-")[0]
            print(f"--- {name}: {model}", flush=True)
            results.append(await check_guard(client, args.her, name, style, model, args.turns, args.wait_ms,
                                             labelled=args.labelled, notices=args.notices, budget_s=args.budget_s))
            print(json.dumps(results[-1]), flush=True)
    return results


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ollama", default="http://127.0.0.1:11434")
    ap.add_argument("--her", default="gemma3:4b")
    ap.add_argument("--guards", required=True, help="name=ollama-model,...; the name's first part is the style")
    ap.add_argument("--turns", type=int, default=30)
    ap.add_argument("--wait-ms", type=int, default=1500)
    ap.add_argument("--summary")
    ap.add_argument("--json")
    ap.add_argument("--budget-s", type=float, default=GUARD_BUDGET_S, help="per guard; what is measured by then is reported")
    ap.add_argument("--labelled", action="store_true", help="also score the labelled set (slow on a CPU)")
    ap.add_argument("--notices", action="store_true", help="print each guard's numbers as GitHub notices as they come")
    args = ap.parse_args()
    results = asyncio.run(main_async(args))
    text = markdown(results, args.wait_ms)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as fh:
            fh.write(text)
    if args.json:
        Path(args.json).write_text(json.dumps(results, indent=1), encoding="utf-8")
    return 0


# tools/score_heldout.py's verdict (the backstop as the Bridge runs it), loaded by path: tools/ is not a package.
_spec = __import__("importlib.util").util.spec_from_file_location("tools_score", Path(__file__).resolve().parent / "score_heldout.py")
_mod = __import__("importlib.util").util.module_from_spec(_spec)
_spec.loader.exec_module(_mod)
sys.modules["tools_score"] = _mod

if __name__ == "__main__":
    sys.exit(main())
