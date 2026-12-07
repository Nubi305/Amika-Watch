"""fable-review-core, set 3 on parity-guard's liking rule (the learn call's path). For each line of his, the learn call
is taken to have answered with a like of the thing ("He likes X.", and for plain facts also "He dislikes X."); a fresh
store's learn_inferred(said=his words) says whether it files. For another person's like ("My brother loves X") two
answers are tried: the right one (a person item) and the wrong one ("He likes X.": the like moved onto him).
A sentence goes through about_him first, as the learn call's path does.
Usage: python3 run_likes_py.py <worktree> <out dir> <sha>. Writes cases.json (once) and py-<sha>.json."""
import json, pathlib, sys, tempfile
W, OUT, SHA = sys.argv[1], pathlib.Path(sys.argv[2]), sys.argv[3]
sys.path.insert(0, W + "/amika-brain")
from amika_brain import memory as M
from amika_brain.about_him import about_him
S = json.loads(pathlib.Path(__file__).with_name("likes3.json").read_text())
THINGS = ["pasta", "the bakery on Mill Lane", "the coast", "the dentist", "hip operations", "running shoes", "Saturday", "sleeping",
          "the garage", "the library", "cats", "walking", "his mum", "the new office", "Tomasz", "green", "the next town", "the train",
          "tea", "school", "coffee", "work", "the report", "Odette", "the cello", "meetings", "the window", "football", "the harbour",
          "cooking", "the third floor", "meetings", "tomatoes", "blue vans", "milk", "baths", "children", "mango", "cycling", "rain"]
TRAP = ["Fridays", "rain", "quitting", "his dad", "being asked", "jazz", "calls", "running", "thunderstorms", "sea swimming"]
cases = []
for i, x in enumerate(S["likes"]):
    verb = "likes"
    if x["who"] == "me":
        cases.append(dict(id=f"like-{i:02d}", grp="like_mine", said=x["text"], items=[f"He {verb} {x['thing']}."], thing=x["thing"]))
    else:
        cases.append(dict(id=f"like-{i:02d}", grp="like_theirs", said=x["text"], thing=x["thing"],
                          items=[{"text": f"His {x['who']} {verb} {x['thing']}.", "person": x["who"]}]))
        cases.append(dict(id=f"like-{i:02d}-moved", grp="like_moved", said=x["text"], items=[f"He {verb} {x['thing']}."], thing=x["thing"]))
for i, t in enumerate(S["facts"]):
    for verb in ("likes", "dislikes"):
        cases.append(dict(id=f"fact-{i:02d}-{verb}", grp="fact", said=t, items=[f"He {verb} {THINGS[i]}."], thing=THINGS[i]))
for i, x in enumerate(S["traps"]):
    cases.append(dict(id=f"trap-{i:02d}", grp="trap", said=x["text"], items=[f"He likes {TRAP[i]}."], thing=TRAP[i]))
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "cases.json").write_text(json.dumps(cases, indent=0))
out = {}
for c in cases:
    with tempfile.TemporaryDirectory() as d:
        store = M.MemoryStore(pathlib.Path(d) / "m.sqlite3")
        # the learn call's path (ollama.py facts): a sentence passes about_him first (another's fact is re-filed or dropped)
        items = [y for y in ((about_him(x, c["said"]) if isinstance(x, str) else x) for x in c["items"]) if y is not None]
        n = store.learn_inferred(items, at=1_800_000_000.0, said=c["said"]) if items else 0
        out[c["id"]] = dict(n=n, facts=sorted([f.key.split(":")[0], f.text] for f in store.facts()))
        store.close() if hasattr(store, "close") else None
(OUT / f"py-{SHA}.json").write_text(json.dumps(out, sort_keys=True, ensure_ascii=False))
import collections
tot, filed = collections.Counter(), collections.Counter()
for c in cases:
    tot[c["grp"]] += 1; filed[c["grp"]] += out[c["id"]]["n"] > 0
print(SHA, {g: f"{filed[g]} of {tot[g]} filed" for g in tot})
