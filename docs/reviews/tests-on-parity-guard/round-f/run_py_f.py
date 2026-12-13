"""fable-review-core, blind round on parity-guard's round F (72d4f364 against the lead 8b45e99c): each case is a few of
his messages (with her reply) filed into a real MemoryStore at pinned times (UTC), as brain.py files a kept turn:
add_turn, then learn_from. After every step the threads are written out. Run from <worktree>/amika-brain with TZ=UTC:
  python run_py_f.py <cases.json> <out.jsonl>"""
import json, sys, tempfile
from pathlib import Path
sys.path.insert(0, ".")
from amika_brain.memory import MemoryStore

cases = json.load(open(sys.argv[1]))
with open(sys.argv[2], "w") as out:
    for case in cases:
        clock = {"now": case["steps"][0]["at"]}
        with tempfile.TemporaryDirectory() as home:
            store = MemoryStore(Path(home) / "memory.sqlite3", clock=lambda: clock["now"])
            snaps = []
            for i, step in enumerate(case["steps"]):
                clock["now"] = step["at"]
                if step.get("mark_asked"):  # she asked about it before this message of his
                    for t in store.threads():
                        if t.state == "open":
                            store.mark_asked(t.key, step["at"] - 60)
                store.add_turn(str(i), step["his"], step["hers"], step["hers"])
                store.learn_from(step["his"])
                snaps.append(sorted([t.text, t.event_on or "", t.state] for t in store.threads()))
            store.close() if hasattr(store, "close") else None
        out.write(json.dumps({"id": case["id"], "threads": snaps}, ensure_ascii=False) + "\n")
