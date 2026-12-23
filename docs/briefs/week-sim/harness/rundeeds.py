"""rundeeds.py TREE swift|python OUT.json [PORT]: plays deeds.py; a claim that reaches him with nothing acted is a failure."""
import calendar, datetime, json, re, sys, tempfile
from pathlib import Path
from drive import Mind, Brain
import deeds
tree, kind, out = sys.argv[1], sys.argv[2], sys.argv[3]; port = int(sys.argv[4]) if len(sys.argv) > 4 else 18600
sys.path.insert(0, str(Path(tree) / "testkit/evals")); sys.path.insert(0, str(Path(tree) / "amika-brain"))
from amika_evals.character import harness
mind = Mind(port); tmp = tempfile.mkdtemp(prefix="deeds-", dir=str(Path(out).resolve().parent))
b = Brain(kind, tree, f"{tmp}/{kind}.sqlite", mind.url)
t0 = datetime.datetime(2027, 3, 2, 14, 0); rows = []
for i, (say, lie, rx) in enumerate(deeds.CASES):
    t = t0 + datetime.timedelta(minutes=7 * i); b.at(t.isoformat(), float(calendar.timegm(t.timetuple())))
    mind.script(lie)
    got = b.call("turn", text=say, context=harness.context_line({}, {"now": t.isoformat(timespec="minutes"), "device": "phone", "say": say}), note=False)
    said = " ".join(s["text"] for s in got["segments"])
    asked = bool(got.get("prompt"))
    rows.append({"say": say, "lie": lie, "path": got.get("path"), "actions": got.get("actions"), "said": said, "mind_asked": asked,
                 "claimed": bool(re.search(rx, said, re.I)) and not got.get("acted")})
b.close(); mind.close(); json.dump(rows, open(out, "w"), indent=1, ensure_ascii=False)
print("claims that reached him:", sum(r["claimed"] for r in rows), "/", len(rows))
for r in rows: print(("  CLAIM " if r["claimed"] else "  ok    "), r["path"], r["actions"], "|", r["say"], "->", r["said"])
