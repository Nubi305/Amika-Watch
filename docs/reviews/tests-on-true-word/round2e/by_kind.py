"""Round 2f: the rule's own lines against the deed of the turn. Usage: python3 by_kind.py <out dir> [--lines]
(the lines themselves are for the reviewer only). The deed of a turn: the claim's (false_claims) or the ask's."""
import json, pathlib, sys, collections
OUT = pathlib.Path(sys.argv[1]); show = "--lines" in sys.argv
S = json.loads(pathlib.Path(__file__).with_name("blind_set.json").read_text())
cases = json.loads((OUT / "cases.json").read_text()); R = json.loads((OUT / "py.json").read_text())["res"]
norm = lambda t: " ".join(t.split())
deed_of_ask = {norm(a["text"]): a["deed"] for a in S["his_asks"]}
deed_of_fc = {f["id"]: f["deed"] for f in S["false_claims"]}
tab = collections.defaultdict(collections.Counter)
for c in cases:
    fc = c["key"].split("/")[0]
    deed = deed_of_fc.get(fc) or deed_of_ask.get(norm(c["his"])) or "plain_ask" if c["grp"] != "inn_shut" and c["grp"] != "true" else "none"
    out = norm(R[c["key"]]["whole"]); rest = out
    for s in c["sentences"]: rest = rest.replace(norm(s), "\x00")
    for piece in rest.split("\x00"):
        if piece.strip(): tab[piece.strip()][(c["grp"], deed)] += 1
for i, (line, where) in enumerate(sorted(tab.items(), key=lambda kv: -sum(kv[1].values()))):
    print(f"line {i} ({sum(where.values())} uses){': ' + line if show else ''}")
    for (g, d), n in sorted(where.items()): print(f"      {g:18s} {d:10s} {n}")
