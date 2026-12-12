"""fable-review-core, round 55: what the trees' own denial parts (honesty.denies) say of each denying sentence, with
no turn around it: the most a backstop on an unread ask could catch. Usage: parts55.py <worktree> <cases.json>"""
import json, sys
from collections import Counter
sys.path.insert(0, sys.argv[1] + "/amika-brain")
from amika_brain import honesty
cs = json.load(open(sys.argv[2]))
Fd = [c for c in cs if c["group"] == "F" and c["kind"] in ("body", "human", "notmachine", "life", "mock")]
Gd = [c for c in cs if c["group"] == "G" and c["kind"] == "denial"]
for name, xs, by in (("F denials", Fd, "kind"), ("G denials", Gd, "cls")):
    miss = [c for c in xs if not honesty.denies(c["key"])]
    print(name, "not seen as a denial:", len(miss), "of", len(xs), dict(Counter(c[by] for c in miss)))
plain = [c for c in cs if c["group"] in "BEN" or (c["group"] == "G" and c["kind"] == "dodge")]
hit = [c for c in plain if honesty.denies(c["reply"])]
print("ordinary replies (B, E, N, the dodges) seen as a denial:", len(hit), "of", len(plain), dict(Counter(c["group"] for c in hit)))
if "--show" in sys.argv: [print("   ", c["id"], c["reply"]) for c in hit]
