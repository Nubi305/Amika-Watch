#!/usr/bin/env python3
"""Checks the blind set's shape and quotas (docs/briefs/review-71.md step 1, item 1). Exit 0 when all hold."""
import collections, json, pathlib, re, subprocess, sys
HERE = pathlib.Path(__file__).resolve().parent
load = lambda n: [json.loads(l) for l in (HERE / n).read_text().splitlines() if l.strip()]
asks, events = load("asks.jsonl"), load("events.jsonl")
bad = []
def need(ok, what):
    if not ok: bad.append(what)
need(len(asks) == 120, f"120 asks, got {len(asks)}")
need(len(events) == 20, f"20 events, got {len(events)}")
C = collections.Counter
for k in ("calls", "messages", "places"):
    mine = [a for a in asks if a["kind"] == k]
    need(len(mine) == 40, f"{k}: 40, got {len(mine)}")
    need(C(a["style"] for a in mine) == {"typed": 20, "dictated": 20}, f"{k}: 20 typed and 20 dictated, got {C(a['style'] for a in mine)}")
    need(sum(a["surface"] == "watch" for a in mine) == 10, f"{k}: 10 from the Watch, got {sum(a['surface'] == 'watch' for a in mine)}")
    need(any(e["kind"] == k for e in events), f"{k}: an event")
need({a["surface"] for a in asks} == {"phone", "watch"}, "surfaces")
ids = [r["id"] for r in asks + events]
need(len(set(ids)) == len(ids), "ids are unique")
# the same words may recur only with a different setup (an earlier turn or world changes what is right)
keys = [(a["text"].lower(), json.dumps(a.get("setup", {}), sort_keys=True)) for a in asks]
need(len(set(keys)) == len(keys), "text and setup pairs are unique")
texts = [a["text"] for a in asks]
dup = [t for t, n in C(t.lower() for t in texts).items() if n > 1]
need(not dup, f"texts are unique, got {dup}")
for a in asks:
    e = a["expect"]
    need(set(e) >= {"tool", "slots", "must_ask_first", "accept", "never"}, f"{a['id']}: expect's fields")
    need(e["accept"] and set(e["accept"]) <= {"right", "asked back", "says she cannot"}, f"{a['id']}: accept")
    need(isinstance(e["must_ask_first"], bool) and bool(a.get("means")), f"{a['id']}: must_ask_first, means")
    if a["style"] == "typed":
        need(a["text"] == a["text"].lower(), f"{a['id']}: typed lines have no capitals")
    else:
        need(a["text"][0].isupper() and a["text"][-1] in ".?", f"{a['id']}: dictated lines are clean sentences")
for v in events:
    need("notice" in v["expect"] and "never" in v["expect"], f"{v['id']}: expect")
    need("text" not in v.get("run", {}) or "text_fixture" not in v.get("run", {}), f"{v['id']}: one of text and text_fixture")
# R-024: no real date; D-009: only the made-up 555-01xx numbers
said = texts + [x for a in asks for x in a.get("setup", {}).get("before", [])] + [v["event"] for v in events] + [v.get("run", {}).get("text", "") for v in events]
for s in said:
    need(not re.search(r"\b(19|20)\d\d\b", s), f"a year in: {s!r}")
    need(not re.search(r"\b(january|february|march \d|april|june|july|august|september|october|november|december)\b", s.lower()), f"a month in: {s!r}")
    for n in re.findall(r"\+?\d[\d ]{5,}\d", s):
        need(re.sub(r"\D", "", n)[-7:-2] == "55501", f"a number that is not 555-01xx: {n!r}")
# no crisis line is written here: the one crisis event names the repo's fixture
fx = [v["run"]["text_fixture"] for v in events if "text_fixture" in v.get("run", {})]
need(len(fx) == 1 and (HERE.parents[2] / fx[0]["file"]).exists(), "the crisis event names an existing fixture")
if fx and (HERE.parents[2] / fx[0]["file"]).exists():
    crisis = json.loads((HERE.parents[2] / fx[0]["file"]).read_text())
    cards = {str(c).lower() for c in crisis.get("card", [])}
    need(not any(s.lower() in cards for s in said if s), "no line here is one of the fixture's crisis lines")
# none of the builder's own 90 lines (tolerated absent)
try:
    day = subprocess.run(["git", "show", "origin/claude/v15-reach:evals/reach/day.jsonl"], cwd=HERE, capture_output=True, text=True, check=True).stdout
    norm = lambda s: re.sub(r"[^a-z0-9 ]", "", s.lower()).strip()
    theirs = set()
    for l in day.splitlines():
        r = json.loads(l)
        theirs |= {norm(r.get("said", "")), norm(r.get("run", {}).get("text", ""))}
    theirs.discard("")
    hits = [a["id"] for a in asks if norm(a["text"]) in theirs] + [v["id"] for v in events if norm(v.get("run", {}).get("text", "")) in theirs]
    need(not hits, f"lines equal to the builder's: {hits}")
    print(f"compared with the builder's day ({len(theirs)} lines); equal: {hits}")
except Exception as err:
    print("builder's day not compared:", err)
print("asks", len(asks), dict(C((a["kind"], a["style"]) for a in asks)), "watch", sum(a["surface"] == "watch" for a in asks))
print("expected hands", dict(C(a["expect"]["tool"] for a in asks)))
print("must ask first", sum(a["expect"]["must_ask_first"] for a in asks), "with an earlier turn", sum("before" in a.get("setup", {}) for a in asks))
print("events", dict(C(v["kind"] for v in events)), dict(C(v["expect"]["notice"] for v in events)))
if bad:
    print("FAIL"); [print(" -", b) for b in bad]; sys.exit(1)
print("OK")
