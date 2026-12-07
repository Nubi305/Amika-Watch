"""fable-review-core, set 5 on parity-guard's liking rule. Each case of likes5.json through the learn call's path:
a sentence through about_him, then a fresh store's learn_inferred(said=his words). Usage:
python3 run_likes5_py.py <worktree> <out dir> <sha>. Writes cases.json (the Swift test reads it) and py-<sha>.json."""
import json, pathlib, sys, tempfile
W, OUT, SHA = sys.argv[1], pathlib.Path(sys.argv[2]), sys.argv[3]
sys.path.insert(0, W + "/amika-brain")
from amika_brain import memory as M
from amika_brain.about_him import about_him
cases = json.loads(pathlib.Path(__file__).with_name("likes5.json").read_text())
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "cases.json").write_text(json.dumps(cases, indent=0))
out = {}
for c in cases:
    with tempfile.TemporaryDirectory() as d:
        store = M.MemoryStore(pathlib.Path(d) / "m.sqlite3")
        items = [y for y in ((about_him(x, c["said"]) if isinstance(x, str) else x) for x in c["items"]) if y is not None]
        n = store.learn_inferred(items, at=1_800_000_000.0, said=c["said"]) if items else 0
        out[c["id"]] = dict(n=n, facts=sorted([f.key.split(":")[0], f.text] for f in store.facts()))
(OUT / f"py-{SHA}.json").write_text(json.dumps(out, sort_keys=True, ensure_ascii=False))
