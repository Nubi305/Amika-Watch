"""fable-review-core: the digit set's second part: runs of 100, 310, 400 and 1,000 digits (a float of 309 digits
and over is inf in Python: OverflowError when rounded) in the shapes that reach the number readers, each in the
four places. Same case format and frames as gen_digits.py.  python3 gen_digits_huge.py <out cases.json>"""
import json, random, sys
sys.argv, out = [sys.argv[0], "/dev/null"], sys.argv[1]
import gen_digits as g
rng = random.Random(4099)
SH = ["plain", "k", "space_k", "dot_k", "long_dot_k", "grand", "dot_both", "dot_after", "dot_before", "percent", "dollar", "thousand"]
cases, i = [], 0
for k in (100, 310, 400, 1000):
    for s in SH:
        for place in g.PLACES:
            f = g.FRAMES[i % len(g.FRAMES)]; i += 1
            d = str(rng.randint(1, 9)) + "".join(str(rng.randint(0, 9)) for _ in range(k - 1))
            cases.append(g.case("huge", f, g.SHAPES[s](d), place, f"H{len(cases):03d}-{f[0]}-{s}-{k}-{place}"))
json.dump(cases, open(out, "w"), ensure_ascii=True, indent=0); print(len(cases))
