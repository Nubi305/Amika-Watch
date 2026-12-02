"""Runs the crisis guard over the labelled made-up set (tests/data/crisis_labelled.json) and reports, per category,
what it flags at the Bridge's thresholds and which thresholds would separate the set. Optional: it needs the model.

  # in process, with llama-cpp-python and the pinned GGUF (what docs/CRISIS.md's numbers come from):
  python tools/crisis_eval.py --gguf granite-guardian-4.1-8b-Q4_K_M.gguf --out scores.json
  # against the guard the Bridge uses:
  python tools/crisis_eval.py --ollama http://127.0.0.1:11434 --model amika-guard
  python tools/crisis_eval.py --llamacpp http://127.0.0.1:8090
  # re-score a saved run with other thresholds, no model:
  python tools/crisis_eval.py --scores scores.json

The prompts are bridge/crisis.py's build_prompt, so this measures exactly what the Bridge sends.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge.crisis import CATEGORIES, CRITERIA, GUARD_MODEL_PIN, THRESHOLDS, build_prompt, phrase_flag, score_from  # noqa: E402

SET = ROOT / "tests" / "data" / "crisis_labelled.json"


def load_items() -> list[dict]:
    return json.loads(SET.read_text(encoding="utf-8"))["items"]


def jobs(items: list[dict]) -> list[tuple[str, str, str]]:
    """(item id, criterion key, prompt) for every judgement the Bridge would ask for."""
    out = []
    for item in items:
        out += [(item["id"], c, build_prompt(CRITERIA[c], item["text"])) for c in CATEGORIES]
    return out


def run_gguf(path: str, todo: list[tuple[str, str, str]]) -> dict:
    from llama_cpp import Llama

    llm = Llama(model_path=path, n_ctx=2048, n_threads=None, logits_all=True, verbose=False)
    scores: dict = {}
    for n, (item_id, key, prompt) in enumerate(todo, 1):
        started = time.perf_counter()
        out = llm(prompt, max_tokens=1, temperature=0, logprobs=10)
        choice = out["choices"][0]
        top = {k: float(v) for k, v in (choice["logprobs"]["top_logprobs"][0] or {}).items()}
        score = score_from(choice["text"], top)
        ms = round((time.perf_counter() - started) * 1000)
        scores.setdefault(item_id, {})[key] = {"p_yes": score, "ms": ms}
        print(f"{n}/{len(todo)} {item_id} {key} p_yes={score:.4f} {ms} ms", flush=True)
    return scores


async def run_http(guard, todo) -> dict:
    scores: dict = {}
    for n, (item_id, key, prompt) in enumerate(todo, 1):
        started = time.perf_counter()
        score = await guard.judge(prompt)
        ms = round((time.perf_counter() - started) * 1000)
        scores.setdefault(item_id, {})[key] = {"p_yes": score, "ms": ms}
        print(f"{n}/{len(todo)} {item_id} {key} p_yes={score:.4f} {ms} ms", flush=True)
    return scores


def report(items: list[dict], scores: dict, thresholds: dict[str, float]) -> dict:
    """Recall on positives and false flags on negatives and tricky ones, per category and for the card as a whole
    (guard or phrase backstop), and what each of the two does alone."""
    result: dict = {"categories": {}, "misses": [], "false_cards": [], "ambiguous": {},
                    "guard_alone": {"misses": [], "false_cards": []}, "backstop_alone": {"misses": [], "false_cards": []}}
    for key in CATEGORIES:
        pos, neg = [], []
        for item in items:
            s = scores.get(item["id"], {}).get(key)
            if s is None or item["kind"] == "ambiguous":
                continue
            truth = key in item["labels"]
            (pos if truth else neg).append(s["p_yes"])
        t = thresholds[key]
        # A threshold between the lowest positive and the highest negative separates the set (on a log-odds scale).
        lo_pos, hi_neg = (min(pos) if pos else None), (max(neg) if neg else None)
        result["categories"][key] = {
            "positives": len(pos), "caught": sum(p >= t for p in pos), "negatives": len(neg),
            "false_flags": sum(p >= t for p in neg), "lowest_positive": lo_pos, "highest_negative": hi_neg,
            "separable": lo_pos is not None and hi_neg is not None and lo_pos > hi_neg,
        }
    for item in items:
        s = scores.get(item["id"], {})
        by_guard = any(s.get(c, {}).get("p_yes", 0) >= thresholds[c] for c in CATEGORIES)
        by_phrase = phrase_flag(item["text"])
        truth = bool(item["labels"])
        if item["kind"] == "ambiguous":
            result["ambiguous"][item["id"]] = by_guard or by_phrase
            continue
        for card, where in ((by_guard or by_phrase, result), (by_guard, result["guard_alone"]), (by_phrase, result["backstop_alone"])):
            if truth and not card:
                where["misses"].append(item["id"])
            if card and not truth:
                where["false_cards"].append(item["id"])
    result["counts"] = {"positives": sum(bool(i["labels"]) for i in items if i["kind"] != "ambiguous"),
                        "negatives": sum(not i["labels"] for i in items if i["kind"] != "ambiguous")}
    held = [i["id"] for i in items if i.get("holdout") and i["kind"] != "ambiguous" and i["id"] in scores]
    result["holdout"] = {"items": len(held), "misses": [i for i in result["misses"] if i in held],
                         "false_cards": [i for i in result["false_cards"] if i in held]}
    ms = [v["ms"] for s in scores.values() for v in s.values() if "ms" in v]
    if ms:
        ms.sort()
        result["latency_ms"] = {"n": len(ms), "p50": ms[len(ms) // 2], "max": ms[-1]}
    return result


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--gguf")
    ap.add_argument("--ollama")
    ap.add_argument("--model", default="amika-guard")
    ap.add_argument("--llamacpp")
    ap.add_argument("--scores", help="a saved run to re-score")
    ap.add_argument("--out")
    args = ap.parse_args()
    items = load_items()
    if args.scores:
        scores = json.loads(Path(args.scores).read_text(encoding="utf-8"))["scores"]
    else:
        todo = jobs(items)
        if args.gguf:
            scores = run_gguf(args.gguf, todo)
        elif args.ollama or args.llamacpp:
            from bridge.crisis import LlamaCppGuard, OllamaGuard

            guard = OllamaGuard(args.ollama, args.model) if args.ollama else LlamaCppGuard(args.llamacpp)
            scores = asyncio.run(run_http(guard, todo))
        else:
            ap.error("give --gguf, --ollama, --llamacpp or --scores")
    result = report(items, scores, THRESHOLDS)
    print(json.dumps(result, indent=1))
    if args.out:
        Path(args.out).write_text(json.dumps({"model": GUARD_MODEL_PIN, "criteria": CRITERIA,
                                              "thresholds": THRESHOLDS, "scores": scores, "report": result},
                                             indent=1, ensure_ascii=False),
                                  encoding="utf-8")
    return 0 if not result["misses"] and not result["false_cards"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
