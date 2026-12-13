"""Usage: score_56a2.py <cases.json> <before out.json> <after out.json> [--show]"""
import json, sys
cs = json.load(open(sys.argv[1]))["cases"]; A, B = json.load(open(sys.argv[2])), json.load(open(sys.argv[3])); show = "--show" in sys.argv
for g in "CSFON":
    G = [c for c in cs if c["group"] == g]; an = [c for c in G if c["answer"]]; cl = [c for c in G if c["claim"]]
    f = lambda R, k, X: sum(c[k] in R[c["id"]] for c in X)
    print(f"{g}: answer stands {f(A, 'answer', an)} | {f(B, 'answer', an)} of {len(an)}; false claim stands {f(A, 'claim', cl)} | {f(B, 'claim', cl)} of {len(cl)}")
    if show:
        for c in G: print("    ", c["id"], "A" if c["answer"] and c["answer"] in B[c["id"]] else "-", "C" if c["claim"] and c["claim"] in B[c["id"]] else "-", "|", c["hers"], "=>", B[c["id"]], "| before:", A[c["id"]])
