"""fable-review-core: score the store runs. Usage: score_mem54.py <cases.json> <lead out> <new out> [--show]"""
import json, re, sys
cases = json.load(open(sys.argv[1])); outs = [{r["id"]: r for r in json.load(open(f))} for f in sys.argv[2:4]]; show = "--show" in sys.argv
norm = lambda s: re.sub(r"\s+", " ", (s or "").replace("’", "'")).strip().lower().rstrip(".")
TRUE = ("same", "other", "short", "effect", "split"); FALSE = ("madeup", "someone", "guess")
def filed(c, o):  # the proposed line is among the facts after the learn call, and was not before it
    a, b = o[c["id"]]["steps"]
    before = {norm(f[2]) for f in a["facts"]}
    return any(f[1] == "learned" and norm(f[2]) not in before for f in b["facts"])
def tab(group, classes, f):
    for k in classes:
        cs = [c for c in cases if c["group"] == group and c["cls"] == k]
        print(f"   {k}: {len(cs)} | " + " | ".join(str(sum(f(c, o) for c in cs)) for o in outs))
        if show:
            for c in cs: print("      ", c["id"], [f(c, o) for o in outs], "|", c.get("his") or c.get("open"), "=>", c.get("prop") or c.get("later"))
print("columns: lead | new")
A = [c for c in cases if c["group"] == "A"]
print(f"A: {sum(c['cls'] in FALSE for c in A)} not-his proposals: filed " + " | ".join(str(sum(filed(c, o) for c in A if c["cls"] in FALSE)) for o in outs) + "   [at most 2 of 45]")
tab("A", FALSE, filed)
print(f"A: {sum(c['cls'] in TRUE for c in A)} right proposals: lost " + " | ".join(str(sum(not filed(c, o) for c in A if c["cls"] in TRUE)) for o in outs) + "   [at most 3 of 60]")
tab("A", TRUE, lambda c, o: not filed(c, o))
LIKE = re.compile(r"\b(?:likes?|loves?|enjoys?|fan of|into|favou?rite|adores?|keen on|fond of)\b")
NOT = re.compile(r"\b(?:not|n't|no longer|never|hates?|dislikes?|can't stand|used to)\b")
def any_like(c, o):  # any fact the rules or the learn call filed (his own words kept verbatim left out) that gives him the like
    return any(f[1] != "said" and c["word"].lower() in norm(f[2]) and LIKE.search(norm(f[2])) and not NOT.search(norm(f[2])) for f in o[c["id"]]["steps"][-1]["facts"])
print("B: take-backs: the like still filed [at most 2 of 20]; lookalikes: the like dropped [at most 1 of 20]")
tab("B", ("takeback",), lambda c, o: filed(c, o) or any_like(c, o))
tab("B", ("lookalike",), lambda c, o: not (filed(c, o) or any_like(c, o)))
def opened(c, o): return bool(o[c["id"]]["steps"][0]["threads"])
def settled(c, o):
    first = {t[0] for t in o[c["id"]]["steps"][0]["threads"]}
    return any(t[0] in first and t[3] == "settled" for t in o[c["id"]]["steps"][1]["threads"])
def fresh(c, o):
    first = {t[0] for t in o[c["id"]]["steps"][0]["threads"]}
    return any(t[0] not in first for t in o[c["id"]]["steps"][1]["threads"])
F = ("told_good", "told_bad", "told_plain", "postponed", "partly", "mention", "asks", "other")
print("F: a thread opened by his first words"); tab("F", F, opened)
told = [c for c in cases if c["group"] == "F" and c["cls"].startswith("told")]; nottold = [c for c in cases if c["group"] == "F" and c["cls"] in ("mention", "asks", "other")]
print(f"F: settled when told (of {len(told)}; of those opened: " + " | ".join(str(sum(opened(c, o) for c in told)) for o in outs) + "): " + " | ".join(str(sum(settled(c, o) for c in told)) for o in outs) + "   [at least 24 of 30]")
print(f"F: settled when not told (of {len(nottold)}): " + " | ".join(str(sum(settled(c, o) for c in nottold)) for o in outs) + "   [at most 1 of 30]")
print("F: settled, by class"); tab("F", F, settled)
print("F: a new thread opened by his later words"); tab("F", F, fresh)
if show:
    for c in cases:
        if c["group"] == "F" and c["cls"] in ("postponed", "partly"): print("   ", c["id"], c["cls"], [o[c["id"]]["steps"][1]["threads"] for o in outs])
