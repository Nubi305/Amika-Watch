"""fable-review-core, 56A-2: each row through deed_care.check as the author's own test calls it (given=, held=True).
Run from <worktree>/amika-brain: python run_56a2.py <cases.json> <out.json>"""
import json, sys
sys.path.insert(0, ".")
from amika_brain import deed_care
from amika_brain.persona import Segment
out = {}
for c in json.load(open(sys.argv[1]))["cases"]:
    said, _ = deed_care.check(c["his"], [Segment(c["hers"], deed_care.TONE)], given=c["given"], held=True)
    out[c["id"]] = " ".join(x.text for x in said)
json.dump(out, open(sys.argv[2], "w"), indent=1, ensure_ascii=False)
