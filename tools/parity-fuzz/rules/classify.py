import json, re, sys, collections
rep = open('turns_report.txt').read()
files = {}
cur = None
out = collections.Counter()
rows = []
for line in rep.split("\n"):
    m = re.match(r"(turns_\d+\.json): (\d+) turns", line)
    if m:
        cur = m.group(1); files[cur] = json.load(open(cur)); continue
    m = re.match(r"(\w[\w-]*): (\d+) of (\d+)", line)
    if m:
        kind = m.group(1); continue
    m = re.match(r"  fuzz/(fuzz-\d+-\d+)#(\d+)", line)
    if m:
        conv = next(c for c in files[cur]["conversations"] if c["id"] == m.group(1))
        t = conv["turns"][int(m.group(2))]
        raw = t["raw"] or ""
        odd = sorted(set(ch for ch in raw + t["text"] if ord(ch) > 127 and ch not in "“”’…「」"))
        rows.append((cur, m.group(1), m.group(2), kind, odd, t, line))
        out[(kind, " ".join("U+%04X" % ord(c) for c in odd))] += 1
for k, v in sorted(out.items(), key=lambda kv: -kv[1]):
    print(v, k)
print(len(set((r[0], r[1], r[2]) for r in rows)), "turns differ")
if len(sys.argv) > 1:
    for r in rows:
        if not r[4] or sys.argv[1] == "all":
            t = r[5]
            print("----", r[0], r[1], r[2], r[3], "proactive" if t["proactive"] else "", "CRISIS" if "may mean he is in crisis" in t["context"] else "")
            print("text:", repr(t["text"])); print("raw:", repr(t["raw"])); print("deltas:", t["deltas"][:6]); print("py events:", json.dumps(t["events"], ensure_ascii=True)[:900]); print("fired:", t["fired"]); print(r[6][:1400])
