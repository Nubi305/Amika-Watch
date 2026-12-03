"""What her life memory costs on this Mac (docs/briefs/memory-life.md): the time of one recall, with words only and with
a small local embedding model through Ollama, and the memory each takes.

    python tools/memory_check.py --embed all-minilm,nomic-embed-text --summary FILE --json FILE

It fills a memory of its own (a temporary folder, deleted afterwards) with the made-up month of the character eval's
memory-long case (testkit/evals/character/cases/memory-long.json) repeated to `--facts` facts, then times `recall` for
its 20 questions: words only, then with each embedding model (the facts are embedded first, as her idle time would,
and that is timed too). The iPhone's recall call gives the Bridge 250 ms (docs/PHONE_BRAIN.md). Ollama's resident
memory for each embedding model comes from GET /api/ps. Free local models only (R-001); all of it made up.
"""
from __future__ import annotations

import argparse
import json
import resource
import shutil
import statistics
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from amika_brain.memory import MemoryStore  # noqa: E402
from amika_brain.ollama import Ollama  # noqa: E402

CASE = ROOT.parent / "testkit" / "evals" / "character" / "cases" / "memory-long.json"


def fill(store: MemoryStore, case: dict, facts: int) -> None:
    rounds = 0
    while store.counts()["facts"] < facts and rounds < 40:
        for day in case["days"]:
            for user, reply, clock in day["said"]:
                at = datetime.fromisoformat(f"{day['date']}T{clock}").timestamp() - rounds * 86400 * 31
                store.add_turn(f"m-{rounds}", user + ("" if not rounds else f" (round {rounds})"), reply, reply, at=at)
                store.learn_from(user + ("" if not rounds else f" Round {rounds} note."), at=at)
        rounds += 1


def time_recalls(store: MemoryStore, questions: list[str], repeat: int = 3) -> dict:
    times = []
    for _ in range(repeat):
        for q in questions:
            started = time.perf_counter()
            store.recall(q, 12)
            times.append((time.perf_counter() - started) * 1000)
    return {"recalls": len(times), "ms_median": round(statistics.median(times), 1), "ms_max": round(max(times), 1)}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--embed", default="", help="embedding models to time, comma separated (pulled already)")
    parser.add_argument("--facts", type=int, default=400)
    parser.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args()
    case = json.loads(CASE.read_text(encoding="utf-8"))
    questions = [q["ask"] for q in case["questions"]]
    out: dict = {"facts_wanted": args.facts, "rows": []}
    work = Path(tempfile.mkdtemp(prefix="memory-check-"))
    try:
        store = MemoryStore(work / "memory.sqlite3", repo_root=work)
        started = time.perf_counter()
        fill(store, case, args.facts)
        out["fill_s"] = round(time.perf_counter() - started, 2)
        out["facts"] = store.counts()["facts"]
        store.clock = lambda: datetime.fromisoformat(case["ask_at"]).timestamp()
        out["rows"].append({"how": "words only", **time_recalls(store, questions),
                            "brain_rss_mb": round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / (1 << 20 if sys.platform == "darwin" else 1 << 10))})
        ollama = Ollama(args.ollama_url, timeout_s=300)
        for model in [m.strip() for m in args.embed.split(",") if m.strip()]:
            row: dict = {"how": f"words and {model}"}
            try:
                with store.lock:  # each model embeds every fact itself (another model's vectors don't compare)
                    store.db.execute("UPDATE facts SET vec = NULL")
                    store.db.commit()
                store.embed = lambda texts, _m=model: ollama.embed(_m, texts)
                started = time.perf_counter()
                store.embed(["warm up"])
                row["load_s"] = round(time.perf_counter() - started, 2)
                started = time.perf_counter()
                done = 0
                while (n := store.fill_vectors(64)):
                    done += n
                row["embed_facts_s"] = round(time.perf_counter() - started, 2)
                row["embedded"] = done
                row.update(time_recalls(store, questions))
                ps = ollama._json("GET", "/api/ps").get("models") or []
                row["ollama_mb"] = {str(m.get("name")): round((m.get("size") or 0) / 1e6) for m in ps if isinstance(m, dict)}
            except Exception as exc:  # a model that is not pulled: reported, not fatal
                row["error"] = f"{type(exc).__name__}: {str(exc)[:160]}"
            out["rows"].append(row)
            store.embed = None
        store.close()
    finally:
        shutil.rmtree(work, ignore_errors=True)
    lines = [f"### Her life memory on this Mac: recall of 20 questions over {out.get('facts')} facts (filled in {out.get('fill_s')} s)", "",
             "| how | recall median (ms) | recall max (ms) | embedding the facts (s) | model load (s) | Ollama resident (MB) | error |",
             "|---|---|---|---|---|---|---|"]
    for r in out["rows"]:
        lines.append(f"| {r['how']} | {r.get('ms_median', '')} | {r.get('ms_max', '')} | {r.get('embed_facts_s', '')} | "
                     f"{r.get('load_s', '')} | {r.get('ollama_mb', '')} | {r.get('error', '')} |")
    text = "\n".join(lines) + "\n"
    print(text)
    print("MEMORY-CHECK " + json.dumps(out))
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text)
    if args.json:
        Path(args.json).write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
