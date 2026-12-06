from harness import *
def q(v):
    if v is None: return "NULL"
    if isinstance(v, (int, float)): return repr(v)
    return "'" + v.replace("'", "''") + "'"
def rows_sql(lines, extra=()):
    p = fresh(); s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x"))
    for i, l in enumerate(lines):
        s.add_turn(f"t{i}", l, "Okay.", "Okay.", at=START + 60 * i); s.learn_from(l, at=START + 60 * i)
    for e in extra: s.db.execute(e)
    out = []
    for t, cols in (("facts", "key, kind, text, at, event_on, person"), ("fact_history", "key, kind, text, at, replaced_at"),
                    ("threads", "key, text, said_at, event_on, state, asked_at, settled_at")):
        for r in s.db.execute(f"SELECT {cols} FROM {t} ORDER BY id"):
            out.append(f"INSERT INTO {t} ({cols}) VALUES ({', '.join(q(v) for v in r)})")
    s.close(); return out
LONG = "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive me home in the morning after."
cases = {
 "corrected": ["I’ve got my driving test on Friday.", "Actually my driving test is on Monday now."],
 "long": [LONG],
 "apart": ["I can’t wait for my exam on Friday.", "I can t wait for my exam on Friday."],
 "chain": ["We can’t go to the D Angelo show in Corvane.", "We can't go to the D’Angelo show in Corvane."],
 "twoReadings": ["We can t see the dog s vet on Friday, I won’t go.", "We can’t see the dog s vet on Friday, I won t go."],
 "twice": ["I've got my driving test on Friday.", "I’ve got my driving test on Friday."],
}
out = []
for name, lines in cases.items():
    sql = rows_sql(lines)
    out.append(f"    static let {name}: [String] = [\n" + "\n".join(f'        #"{s}"#,' for s in sql) + "\n    ]")
open("rows.swift", "w").write("\n".join(out) + "\n")
json.dump({k: rows_sql(v) for k, v in cases.items()}, open("rows.json", "w"), ensure_ascii=False, indent=1)
shutil.rmtree(TMP)
