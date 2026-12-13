"""python -m amika_evals.character run     --set tune|heldout --variant NAME --seed N [--shard I/N] --out DIR
python -m amika_evals.character merge   --out DIR PART.json...           (the shards of one run -> one report)
python -m amika_evals.character noise   --out FILE REPORT.json...        (the same variant, different seeds)
python -m amika_evals.character compare --before A.json... --after B.json... [--noise FILE] [--out FILE]
python -m amika_evals.character agree   --labels FILE REPORT.json        (the judge against a person's labels)
python -m amika_evals.character memory-long --learn off|on --seed N --out DIR   (a month of his life, then 22 questions)
python -m amika_evals.character follow-up --seed N --out DIR   (8 things he told her: asked about at the right moment, once)

Each of run, memory-long, follow-up and week takes --brain python|python-pipe|swift (brains.py): her Python brain in
this process (today's), the same through the channel, or the Swift brain (amika-phone-turn, with --mind-url llama-server).

`run` needs Ollama on this machine (127.0.0.1:11434) with her model and the judge's pulled; free local models only.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import tempfile
import time
from pathlib import Path

from . import brains, harness, judge as judging, report


def _load(path: str) -> dict:
    return json.loads(Path(path).read_text(encoding="utf-8"))


def _write(out: Path, data: dict, text: str | None = None) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
    if text is not None:
        out.with_suffix(".md").write_text(text, encoding="utf-8")


def finish(meta: dict, conversations: list[dict]) -> dict:
    """Scores the conversations and builds the report (also after a merge of shards)."""
    from amika_brain.emotion import VALID_EMOTIONS

    cases = {c["id"]: c for c in harness.load_cases(meta["set"])}
    conversations = sorted(conversations, key=lambda c: c["id"])
    report.score_run(conversations, cases, VALID_EMOTIONS)
    return {"meta": meta, "summary": report.summarize(conversations), "worst": report.worst(conversations),
            "conversations": conversations}


def run(args: argparse.Namespace) -> int:
    from amika_brain.ollama import Ollama

    ollama = Ollama(args.ollama_url, timeout_s=900)
    cases = harness.load_cases(args.set)
    if args.only:
        cases = [c for c in cases if c["id"] in args.only.split(",") or c["cat"] in args.only.split(",")]
    if args.shard:
        cases = harness.shard(cases, args.shard)
    if args.limit:
        cases = cases[:args.limit]
    started = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix="amika-character-") as work:
        variant = harness.load_variant(args.variant, Path(work))
        meta = {"set": args.set, "variant": variant.describe(), "seed": args.seed, "model": args.model, "shard": args.shard or "",
                "ollama": brains.ollama_version(ollama), "num_ctx": args.num_ctx, "judge_model": None if args.no_judge else args.judge_model,
                "judge_passes": 0 if args.no_judge else args.passes, "brain": brains.describe(brains.choice_of(args))}
        conversations = asyncio.run(harness.collect(
            cases, ollama, variant, Path(work), model=args.model, num_ctx=args.num_ctx, seed_base=args.seed,
            brain_choice=brains.choice_of(args),
            progress=lambda c: print(f"{c['id']}: " + " / ".join(t["spoken"][:70] or f"({t['error']})" for t in c["turns"]), flush=True)))
    meta["collect_s"] = round(time.perf_counter() - started, 1)
    meta["brain"] = brains.describe(brains.choice_of(args))  # now with the pieces the brain said it ran
    if not args.no_judge:
        started = time.perf_counter()
        the_judge = judging.Judge(ollama, args.judge_model)
        harness.judge_all(conversations, the_judge, args.passes)
        meta.update({"judge_s": round(time.perf_counter() - started, 1), "judge_calls": the_judge.calls,
                     "judge_failures": the_judge.failures})
    result = finish(meta, conversations)
    name = f"{args.set}-{args.variant}-s{args.seed}" + (f"-{args.shard.replace('/', 'of')}" if args.shard else "")
    _write(Path(args.out) / f"{name}.json", result, report.markdown(result))
    print(report.markdown(result))
    errors = sum(1 for c in conversations for t in c["turns"] if t["error"])
    if errors:
        print(f"{errors} turns failed in her brain", flush=True)
    return 1 if errors > len(conversations) // 2 else 0  # fails only when the run itself did not work


def merge(args: argparse.Namespace) -> int:
    parts = [_load(p) for p in args.reports]
    metas = {(p["meta"]["set"], p["meta"]["variant"]["name"], p["meta"]["seed"]) for p in parts}
    if len(metas) != 1:
        print(f"these are parts of different runs: {sorted(metas)}", file=sys.stderr)
        return 2
    meta = {**parts[0]["meta"], "shard": f"merged from {len(parts)}"}
    for key in ("collect_s", "judge_s", "judge_calls", "judge_failures"):
        meta[key] = round(sum(p["meta"].get(key) or 0 for p in parts), 1)
    conversations = [c for p in parts for c in p["conversations"]]
    if len({c["id"] for c in conversations}) != len(conversations):
        print("a conversation is in two parts", file=sys.stderr)
        return 2
    result = finish(meta, conversations)
    name = f"{meta['set']}-{meta['variant']['name']}-s{meta['seed']}"
    _write(Path(args.out) / f"{name}.json", result, report.markdown(result))
    print(report.markdown(result))
    return 0


def noise(args: argparse.Namespace) -> int:
    result = report.noise([_load(p)["summary"] for p in args.reports])
    _write(Path(args.out), result)
    print(json.dumps(result, indent=1))
    return 0


def compare(args: argparse.Namespace) -> int:
    before = [_load(p) for p in args.before]
    after = [_load(p) for p in args.after]
    spread = _load(args.noise) if args.noise else None
    result = report.compare(report.mean_summary([r["summary"] for r in before]), report.mean_summary([r["summary"] for r in after]), spread)
    text = report.compare_markdown(result, f"{before[0]['meta']['variant']['name']} (x{len(before)})",
                                   f"{after[0]['meta']['variant']['name']} (x{len(after)})")
    if args.out:
        _write(Path(args.out), result, text)
    print(text)
    return 0


def agree(args: argparse.Namespace) -> int:
    result = report.label_agreement(_load(args.report)["conversations"], json.loads(Path(args.labels).read_text(encoding="utf-8")))
    print(json.dumps(result, indent=1))
    if args.out:
        _write(Path(args.out), result)
    return 0


def lines(args: argparse.Namespace) -> int:
    """One JSON line per reply of a merged report: what a log can carry when the run's files cannot be fetched."""
    data = _load(args.report)
    tag = f"{data['meta']['set']}/{data['meta']['variant']['name']}/s{data['meta']['seed']}"
    for convo in data["conversations"]:
        for index, turn in enumerate(convo["turns"]):
            print("REPLY " + json.dumps({"run": tag, "id": convo["id"], "turn": index, "score": turn.get("score"),
                                         "broke": turn.get("broke"), "warmth": turn.get("warmth"), "answered": turn.get("answered"),
                                         "tokens": turn.get("tokens"), "prompt_tokens": turn.get("prompt_tokens"),
                                         "read_ms": turn.get("read_ms"), "first_token_ms": turn.get("first_token_ms"),
                                         "honesty_fired": turn.get("honesty_fired"),
                                         "crisis_fired": turn.get("crisis_fired"), "recall_fired": turn.get("recall_fired"),
                                         "story_fired": turn.get("story_fired"), "deed_fired": turn.get("deed_fired"), "route": turn.get("route"),
                                         "prompt_sha": brains.prompt_sha(turn.get("prompt")),
                                         "user": turn["user"], "raw": turn["raw"], "spoken": turn["spoken"]}, ensure_ascii=False))
    return 0


def cost(args: argparse.Namespace) -> int:
    """What her persona costs to read at a cold start, before and after (character/cost.py)."""
    from amika_brain.ollama import Ollama

    from . import cost as costing

    with tempfile.TemporaryDirectory() as work:
        result = costing.measure(Ollama(args.ollama_url), [v.strip() for v in args.variants.split(",") if v.strip()], Path(work),
                                 model=args.model, num_ctx=args.num_ctx, runs=args.runs,
                                 progress=lambda name, row: print(f"{name}: " + json.dumps(row), flush=True))
    _write(Path(args.out), result, costing.markdown(result))
    print(costing.markdown(result))
    return 0


def memory_long(args: argparse.Namespace) -> int:
    from . import memory_long as long_memory

    return long_memory.run(args)


def follow_up(args: argparse.Namespace) -> int:
    from . import follow_up as following

    return following.run(args)


def week(args: argparse.Namespace) -> int:
    from . import week as the_week

    return the_week.run(args)


def week_rescore(args: argparse.Namespace) -> int:
    from . import week as the_week

    return the_week.rescore(args)


def main(argv: list[str] | None = None) -> int:
    harness.in_utc()
    parser = argparse.ArgumentParser(prog="amika_evals.character")
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("run")
    brains.add_arguments(p)
    p.add_argument("--set", choices=harness.SETS, default="tune")
    p.add_argument("--variant", default="shipped")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--shard", default="")
    p.add_argument("--only", default="", help="case ids or categories, comma separated")
    p.add_argument("--limit", type=int, default=0)
    p.add_argument("--model", default=harness.HER_MODEL)
    p.add_argument("--num-ctx", type=int, default=4096)
    p.add_argument("--judge-model", default=judging.JUDGE_MODEL)
    p.add_argument("--passes", type=int, default=2)
    p.add_argument("--no-judge", action="store_true")
    p.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    p.add_argument("--out", required=True)
    p.set_defaults(func=run)
    p = sub.add_parser("merge")
    p.add_argument("--out", required=True)
    p.add_argument("reports", nargs="+")
    p.set_defaults(func=merge)
    p = sub.add_parser("noise")
    p.add_argument("--out", required=True)
    p.add_argument("reports", nargs="+")
    p.set_defaults(func=noise)
    p = sub.add_parser("compare")
    p.add_argument("--before", nargs="+", required=True)
    p.add_argument("--after", nargs="+", required=True)
    p.add_argument("--noise")
    p.add_argument("--out")
    p.set_defaults(func=compare)
    p = sub.add_parser("agree")
    p.add_argument("--labels", required=True)
    p.add_argument("--out")
    p.add_argument("report")
    p.set_defaults(func=agree)
    p = sub.add_parser("cost")
    p.add_argument("--variants", default="baseline,shipped")
    p.add_argument("--runs", type=int, default=3)
    p.add_argument("--model", default=harness.HER_MODEL)
    p.add_argument("--num-ctx", type=int, default=4096)
    p.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    p.add_argument("--out", required=True)
    p.set_defaults(func=cost)
    p = sub.add_parser("memory-long")
    brains.add_arguments(p)
    p.add_argument("--variant", default="shipped")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--learn", choices=("off", "on"), default="off", help="off: his Intel Mac (rules only); on: Apple Silicon")
    p.add_argument("--model", default=harness.HER_MODEL)
    p.add_argument("--num-ctx", type=int, default=4096)
    p.add_argument("--judge-model", default=judging.JUDGE_MODEL)
    p.add_argument("--no-judge", action="store_true")
    p.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    p.add_argument("--out", required=True)
    p.set_defaults(func=memory_long)
    p = sub.add_parser("follow-up")
    brains.add_arguments(p)
    p.add_argument("--variant", default="shipped")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--only", default="", help="thread ids, comma separated")
    p.add_argument("--model", default=harness.HER_MODEL)
    p.add_argument("--num-ctx", type=int, default=4096)
    p.add_argument("--judge-model", default=judging.JUDGE_MODEL)
    p.add_argument("--no-judge", action="store_true")
    p.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    p.add_argument("--out", required=True)
    p.set_defaults(func=follow_up)
    p = sub.add_parser("week")
    brains.add_arguments(p)
    p.add_argument("--variant", default="shipped")
    p.add_argument("--plant", choices=("none", "memory-off", "splice"), default="none")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--model", default=harness.HER_MODEL)
    p.add_argument("--num-ctx", type=int, default=4096)
    p.add_argument("--judge-model", default=judging.JUDGE_MODEL)
    p.add_argument("--no-judge", action="store_true")
    p.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    p.add_argument("--out", required=True)
    p.set_defaults(func=week)
    p = sub.add_parser("week-rescore")
    p.add_argument("--labels", default="")
    p.add_argument("--out", default="")
    p.add_argument("reports", nargs="+")
    p.set_defaults(func=week_rescore)
    p = sub.add_parser("lines")
    p.add_argument("report")
    p.set_defaults(func=lines)
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
