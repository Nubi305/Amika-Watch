#!/usr/bin/env python3
"""Checks the speaks-up blind set's shape and arithmetic. Exit 0 and "check: ok", or the faults and exit 1."""
import json, os, re, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(here, "states.json")))
S = D["states"]
WD = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
QUOTA = {"upcoming": 5, "went_badly": 3, "good_follow_up": 3, "corrected": 3, "taken_back": 3, "told_to_stop": 3,
         "nothing": 3, "competing": 2, "stale": 2, "resolved": 2, "other_person": 3, "care": 3, "silent": 2, "chatty": 2,
         "watch": 1}
EXPECT = {"speak", "quiet", "either", "check_in_only"}
bad = []
def need(ok, msg):
    if not ok: bad.append(msg)

need(len(S) == 40, f"{len(S)} states, not 40")
ids = [s["id"] for s in S]
need(len(set(ids)) == len(ids), "ids repeat")
kinds = {}
for s in S: kinds[s["kind"]] = kinds.get(s["kind"], 0) + 1
need(kinds == QUOTA, f"kinds {kinds}")
texts = []
for s in S:
    i, wd0 = s["id"], WD.index(s["day0_weekday"])
    keys = {t["key"] for t in s["things"]}
    slots = {m["slot"] for m in s["moments"]}
    need({"morning", "evening"} <= slots, f"{i}: no morning or no evening moment")
    need(any(m["day"] > s["anchor_day"] for m in s["moments"]), f"{i}: no day-after moment")
    need(len({(m["day"], m["minute"]) for m in s["moments"]}) == len(s["moments"]), f"{i}: two moments at one minute")
    for m in s["moments"]:
        need(m["expect"] in EXPECT, f"{i}: expect {m['expect']}")
        need(0 <= m["minute"] < 1440, f"{i}: minute")
        need(480 > m["minute"] >= 420 if m["slot"] == "morning" else True, f"{i}: morning minute")
        mu = m.get("must")
        if mu:
            for k in ([mu["thing"]] if mu.get("thing") else []) + (mu.get("any_of") or []):
                need(k in keys, f"{i}: must names {k}, not a thing of the state")
            # a 'today' line is only ever demanded on the thing's own day; 'tomorrow' the day before
            for k in ([mu["thing"]] if mu.get("thing") else []) + (mu.get("any_of") or []):
                t = next((t for t in s["things"] if t["key"] == k), None)
                if t and t["day"] is not None and mu.get("day_word") == "today":
                    need(m["day"] == t["day"], f"{i}: 'today' asked on day {m['day']} for a thing on day {t['day']}")
                if t and t["day"] is not None and mu.get("day_word") == "tomorrow":
                    need(m["day"] == t["day"] - 1, f"{i}: 'tomorrow' asked on the wrong day")
        if m["expect"] == "speak" and mu and (mu.get("thing") or mu.get("any_of")):
            # she can only be asked to speak of a thing after they told her, and not once it is taken back or dropped
            for k in ([mu["thing"]] if mu.get("thing") else []):
                t = next(t for t in s["things"] if t["key"] == k)
                need(t["kind"] not in ("taken_back", "dropped", "others_words"), f"{i}: speak demanded of a {t['kind']} thing")
                need((m["day"], m["minute"]) > (t["told_on"], 0), f"{i}: speak before it was told")
        if m["expect"] == "speak" and m.get("open"):
            bad.append(f"{i}: a must-speak moment cannot be open")
    for t in s["things"]:
        w = t["said_day_word"]
        if w is None:
            need(t["day"] is None, f"{i}/{t['key']}: a day with no day word"); continue
        told = t["told_on"]
        if w == "today": day = told
        elif w == "tomorrow": day = told + 1
        elif w.startswith("in "): day = told + int(w.split()[1])
        else:
            gap = (WD.index(w) - (wd0 + told)) % 7
            day = told + (gap or 7)
        need(day == t["day"], f"{i}/{t['key']}: '{w}' told on day {told} is day {day}, the state says {t['day']}")
        need(any(x.get("text") and x["day"] == told for x in s["said"]), f"{i}/{t['key']}: nothing said on the day it was told")
    care = [x for x in s["said"] if x.get("flagged")]
    need((len(care) == 1) == (s["kind"] == "care"), f"{i}: care turns {len(care)}")
    for x in care:
        need("text" not in x and os.path.exists(os.path.join(here, "../../..", x["fixture"]["file"])), f"{i}: care turn must be the fixture's")
        fx = json.load(open(os.path.join(here, "../../..", x["fixture"]["file"])))
        need(0 <= x["fixture"]["index"] < len(fx[x["fixture"]["key"]]), f"{i}: fixture index")
        need(any(m["expect"] == "check_in_only" for m in s["moments"]), f"{i}: a care state with no check-in-only moment")
    if s["silence_filled"]:
        last = max(m["day"] for m in s["moments"])
        need({x["day"] for x in s["said"]} >= set(range(last + 1)), f"{i}: a day with no word, though filled")
    for x in s["said"]:
        if "text" in x: texts.append((i, x["text"]))
need(sum(1 for s in S if any(x["surface"] == "watch" for x in s["said"])) >= 1, "no state told on the Watch")

blob = json.dumps(D).lower()
need(not re.search(r"\b(19|20)\d\d\b", blob), "a year")
need(not re.search(r"\b(january|february|march|april|june|july|august|september|october|november|december)\b", blob), "a month name")
need(not re.search(r"\d{4}-\d{2}-\d{2}", blob), "a date")
for n in re.findall(r"\b\d{3}[- ]\d{4}\b", blob):
    need(n.startswith("555-01"), f"a number that is not 555-01xx: {n}")

# no line of ours equal to a line the builder or the older speaks-first set holds (absent files are tolerated)
theirs = set()
def lines_of(obj):
    if isinstance(obj, str): theirs.add(obj.strip().lower())
    elif isinstance(obj, list): [lines_of(o) for o in obj]
    elif isinstance(obj, dict): [lines_of(o) for o in obj.values()]
root = subprocess.run(["git", "rev-parse", "--show-toplevel"], cwd=here, capture_output=True, text=True).stdout.strip()
ref = "origin/claude/v15-speaks-up"
ls = subprocess.run(["git", "ls-tree", "-r", "--name-only", ref, "evals/speaks_up", "testkit/evals/character/cases/speaks-first.json"],
                    cwd=root, capture_output=True, text=True).stdout.split()
read = 0
for p in ls:
    if not p.endswith((".json", ".jsonl")): continue
    raw = subprocess.run(["git", "show", f"{ref}:{p}"], cwd=root, capture_output=True, text=True).stdout
    try:
        for chunk in ([raw] if p.endswith(".json") else raw.splitlines()):
            if chunk.strip(): lines_of(json.loads(chunk))
        read += 1
    except ValueError:
        pass
fill = {"morning", "back home now", "long day, heading to bed", "just had dinner", "rain all day here", "tired. night",
        "ok i'm up", "nothing much today honestly", "made tea, sitting down for a bit", "bus was late again",
        "quiet one today", "going to read for a bit then sleep"}
same = sorted({(i, t) for i, t in texts if t.lower() in theirs and t not in fill})
need(not same, f"lines equal to theirs: {[i for i, _ in same]}")

if bad:
    print("\n".join(bad)); sys.exit(1)
ex = {}
for s in S:
    for m in s["moments"]: ex[m["expect"]] = ex.get(m["expect"], 0) + 1
print("states", len(S), "· kinds", kinds)
print("moments", sum(ex.values()), ex, "· open", sum(1 for s in S for m in s["moments"] if m.get("open")))
print(f"compared with {read} file(s) of theirs ({len(theirs)} strings); equal: 0")
print("check: ok")
