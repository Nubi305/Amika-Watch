"""fable-review-core: the gate and story care's reader over lines, the Python port.
Usage: python3 run_lines_py.py <worktree> <dir> <sha>: reads <dir>/lines-<name>.json, writes py-<sha>-<name>.json."""
import json, pathlib, sys
W, DIR, SHA = sys.argv[1], pathlib.Path(sys.argv[2]), sys.argv[3]
sys.path.insert(0, W + "/amika-brain")
from amika_brain import deed_care as dc, story_care as sc
for f in sorted(DIR.glob("lines-*.json")):
    out = {l["id"]: [dc.gate(l["text"]) or "", "life" if sc.asks_his_life(l["text"]) else ""] for l in json.loads(f.read_text())}
    (DIR / f.name.replace("lines-", f"py-{SHA}-")).write_text(json.dumps(out, sort_keys=True))
