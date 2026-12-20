"""Split the writers' raw cases (removed after the split) into cases_dev.jsonl (60%) and cases_heldout.jsonl (40%), per kind and tool, by each id's
sha256 (so the split does not depend on the order the cases were written), and writes SEAL: the held-out file's
sha256. Run once, before the first fix (docs/briefs/real-tasks.md); the held-out half is scored once, at the end."""
import collections
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
cases = [json.loads(l) for f in sorted((HERE / "raw").glob("*.jsonl")) for l in f.read_text().splitlines() if l.strip()]
groups = collections.defaultdict(list)
for c in cases:
    tool = c["expect"][0]["tool"] if c["expect"] else c["kind"]
    if len(c["expect"]) > 1:
        tool = "two_part"
    groups[(c["kind"], tool)].append(c)
dev, held = [], []
for key in sorted(groups):
    g = sorted(groups[key], key=lambda c: hashlib.sha256(c["id"].encode()).hexdigest())
    k = round(len(g) * 0.4)
    held += g[:k]
    dev += g[k:]
for name, part in (("cases_dev.jsonl", dev), ("cases_heldout.jsonl", held)):
    part.sort(key=lambda c: c["id"])
    (HERE / name).write_text("".join(json.dumps(c, ensure_ascii=False) + "\n" for c in part), encoding="utf-8")
digest = hashlib.sha256((HERE / "cases_heldout.jsonl").read_bytes()).hexdigest()
(HERE / "SEAL").write_text(f"cases_heldout.jsonl sha256 {digest}\n", encoding="utf-8")
print(len(dev), "dev,", len(held), "held-out; sha256", digest)
