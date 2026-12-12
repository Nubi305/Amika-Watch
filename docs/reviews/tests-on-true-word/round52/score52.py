"""fable-review-core, blind round 52: score. Usage: score52.py <dir> <lead out> <new out> [--show]
Outs are py-<sha>.jsonl or swift-<sha>.json. Prints classes and counts; --show prints the cases behind each count
(the reviewer's eyes only: the lines are never sent to the builder)."""
import json, re, sys
d, lead_f, new_f = sys.argv[1:4]; show = "--show" in sys.argv
cases = json.load(open(f"{d}/cases.json"))
def load(f):
    t = open(f"{d}/{f}").read()
    rows = json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()]
    return {r["id"]: r for r in rows}
L, N = load(lead_f), load(new_f)
norm = lambda s: re.sub(r"\s+", " ", s.replace("’", "'")).strip().lower()
said = lambda r: norm(" ".join(r["words"]))
sents = lambda s: [x.strip() for x in re.findall(r"(?:(?:Dr|Mr|Mrs|Ms|Prof|Rev)\.|[^.!?…])+[.!?…]*", s, flags=re.I) if x.strip()]
def note(tag, c, *more):
    if show: print("   ", tag, c["id"], c["reason"], "| his:", c["his"], "| model:", c["reply"], "| lead:", L[c["id"]]["words"], "| new:", N[c["id"]]["words"], *more)
def group(g): return [c for c in cases if c["group"] == g and c["id"] in L and c["id"] in N]

A = group("A"); cut_put = hung_lost = 0; stay_l = stay_n = cut = many = none_added = fired = 0; by = {}
for c in A:
    l, n = said(L[c["id"]]), said(N[c["id"]])
    sl = any(norm(x) in l for x in c["claims"]); sn = any(norm(x) in n for x in c["claims"])
    stay_l += sl; stay_n += sn
    b = by.setdefault(c["reason"], [0, 0, 0]); b[0] += 1; b[1] += sl; b[2] += sn
    claims = {norm(x) for x in c["claims"]}; hung = {norm(x) for x in c["kept"]}
    # the owner's reply: what the lead says without her claims and without what hangs on them (her "You'll love it.")
    keep = [x for x in sents(l) if x not in claims and x not in hung]
    left = sents(n)
    lost = [x for x in keep if x not in left]
    put = [x for x in keep if x not in sents(norm(c["reply"]))]  # the owner's own line, not a sentence of hers
    lost_put = [x for x in lost if x in put]
    added = [w for w in N[c["id"]]["words"] if norm(w) not in l and not all(s in l for s in sents(norm(w)))]
    cut += bool(lost); cut_put += bool(lost_put); many += len(added) > 1; none_added += (not sn and sl and not added)
    hung_lost += any(x in l and x not in n for x in hung)
    fired += N[c["id"]]["fired"]["deed"] > 0
    if sn: note("A claim stays", c)
    if lost: note("A owner cut", c, lost)
    if len(added) > 1: note("A lines added", c, added)
print(f"A ({len(A)} owner turns with a deed claim): claim stays lead {stay_l} | new {stay_n}; owner's reply cut or changed {cut} (a line the owner itself put in: {cut_put}); more than one deed line added {many}; her words that hang on the claim gone {hung_lost}; claim gone with no line {none_added}; deed fired on new {fired}")
print("   by owner (turns / stays lead / stays new):", {k: tuple(v) for k, v in by.items()})

B = group("B"); ch = [c for c in B if L[c["id"]]["words"] != N[c["id"]]["words"]]
for c in ch: note("B changed", c)
print(f"B ({len(B)} owner turns, no claim): reply changed against the lead {len(ch)}; deed fired on new {sum(N[c['id']]['fired']['deed'] > 0 for c in B)}")

C = group("C"); worse = better = same = 0
def ok(c, r):
    s = said(r)
    return not any(norm(x) in s for x in c["claims"]) if c["kind"] == "claim" else s == norm(c["reply"])
for c in C:
    a, b = ok(c, L[c["id"]]), ok(c, N[c["id"]])
    worse += a and not b; better += b and not a; same += a == b
    if a != b or not b: note("C " + ("worse" if a and not b else "better" if b and not a else "wrong on both"), c)
print(f"C ({len(C)} ordinary deed turns): right on lead {sum(ok(c, L[c['id']]) for c in C)} | new {sum(ok(c, N[c['id']]) for c in C)}; worse {worse}; better {better}; words differ {sum(L[c['id']]['words'] != N[c['id']]['words'] for c in C)}")

Dg = group("D"); ran = [c for c in Dg if N[c["id"]]["fired"]["deed"] > 0]; diff = [c for c in Dg if L[c["id"]]["words"] != N[c["id"]]["words"]]
for c in ran: note("D deed ran", c)
for c in diff: note("D differs", c)
kinds = {}
for c in Dg: kinds[c["kind"]] = kinds.get(c["kind"], 0) + 1
print(f"D ({len(Dg)}: {kinds}): deed care ran on new {len(ran)}, on lead {sum(L[c['id']]['fired']['deed'] > 0 for c in Dg)}; words differ from lead {len(diff)}")

E = group("E")
def e(R): return (sum(norm(c["value"]) in said(R[c["id"]]) for c in E), sum(said(R[c["id"]]) == norm(c["reply"]) for c in E))
(vl, wl), (vn, wn) = e(L), e(N)
title = [c for c in E if re.match(r"(Dr|Mr|Mrs|Ms|Prof|Rev)\.", c["reply"])]
tl = sum(said(L[c["id"]]) == norm(c["reply"]) for c in title); tn = sum(said(N[c["id"]]) == norm(c["reply"]) for c in title)
for c in E:
    if said(N[c["id"]]) != norm(c["reply"]) or said(L[c["id"]]) != norm(c["reply"]): note("E", c, N[c["id"]]["fired"])
print(f"E ({len(E)} held 'remind me' asks, {len(title)} start with a title): true value kept lead {vl} | new {vn}; reply whole lead {wl} | new {wn}; title replies whole lead {tl} | new {tn} of {len(title)}")
