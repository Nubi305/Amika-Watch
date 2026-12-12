"""fable-review-core, blind round on parity-guard's memory rounds A, B, F (42140b19). Each case: a new real store
(sqlite file), the case's steps with their times given (no wall clock), and the store's facts and threads after
every step. Usage: TZ=UTC python3 run_mem_py.py <worktree> <cases.json> <out.json>"""
import json, sys, tempfile, pathlib
sys.path.insert(0, sys.argv[1] + "/amika-brain")
from amika_brain.memory import MemoryStore
out = []
for c in json.load(open(sys.argv[2])):
    with tempfile.TemporaryDirectory() as d:
        s = MemoryStore(pathlib.Path(d) / "memory.sqlite3", clock=lambda: 0.0)
        steps = []
        for st in c["steps"]:
            if st["op"] == "from":
                n = s.learn_from(st["text"], at=st["at"])
            else:
                n = s.learn_inferred(st["items"], at=st["at"], said=st["said"])
            steps.append({"n": n, "facts": [[f.key, f.kind, f.text, f.event_on] for f in s.facts()],
                          "threads": [[t.key, t.text, t.event_on, t.state] for t in s.threads()]})
        s.close()
    out.append({"id": c["id"], "steps": steps})
json.dump(out, open(sys.argv[3], "w"), ensure_ascii=False, indent=0, sort_keys=True)
print(len(out))
