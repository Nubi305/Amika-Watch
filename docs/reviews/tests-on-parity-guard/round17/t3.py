import time
from harness import *
rows = json.load(open("rows.json"))
def make(sqls, extra=()):
    p = fresh(); s = NEW.MemoryStore(p, clock=lambda: START, repo_root=Path("/x")); s.close()
    db = sqlite3.connect(p)
    for q in list(sqls) + ["DELETE FROM meta WHERE name='straight_keys'"] + list(extra): db.execute(q)
    db.commit(); db.close(); return p
def snap(p):
    db = sqlite3.connect(p); out = [db.execute(f"SELECT * FROM {t} ORDER BY 1").fetchall() for t in ("facts", "threads", "fact_history", "meta")]; db.close(); return out
print("== abort part way")
p = make(rows["twice"], ["CREATE TRIGGER stop BEFORE DELETE ON threads BEGIN SELECT RAISE(ABORT, 'disk full'); END"])
before = snap(p)
try: NEW.MemoryStore(p, repo_root=Path("/x")); print("opened?!")
except Exception as e: print("open raised", type(e).__name__, e)
print("unchanged", snap(p) == before)
db = sqlite3.connect(p); db.execute("DROP TRIGGER stop"); db.commit(); db.close()
s = NEW.MemoryStore(p, repo_root=Path("/x")); print("then", [len(x) for x in snap(p)]); s.close()
print("== a row whose text is not text")
p = make(rows["twice"], ["UPDATE facts SET text = x'00ff' WHERE id = 1"])
try: s = NEW.MemoryStore(p, repo_root=Path("/x")); print("opened"); s.close()
except Exception as e: print("open raised", type(e).__name__, e)
print("== hand-made keys")
p = make(["INSERT INTO facts (key, kind, text, at) VALUES ('life', 'said', 'I can’t stand it', 1)", "INSERT INTO facts (key, kind, text, at) VALUES ('life:', 'said', 'I can’t stand it', 1)",
          "INSERT INTO facts (key, kind, text, at) VALUES ('life:zz', 'said', 'I can’t stand it', 1)", "INSERT INTO facts (key, kind, text, at) VALUES ('LIFE:2ed8', 'said', 'I can’t', 1)",
          "INSERT INTO facts (key, kind, text, at) VALUES ('diet:x', 'said', 'He said: \"I can’t\" and \"more\"', 1)"])
b = snap(p)[0]; s = NEW.MemoryStore(p, repo_root=Path("/x")); s.close(); print("unchanged", snap(p)[0] == b)
print("== cost: the cap store with its 50,000 history rows, with 500, and with an index")
for label, pre in (("50,000 history", []), ("500 history", ["DELETE FROM fact_history WHERE id > 500"]), ("50,000 history + index on key", ["CREATE INDEX h ON fact_history(key)"])):
    q = fresh(); shutil.copy("stores/cap.old.sqlite", q); db = sqlite3.connect(q)
    for x in pre: db.execute(x)
    db.commit(); db.close()
    t = time.perf_counter(); s = NEW.MemoryStore(q, repo_root=Path("/x")); dt = time.perf_counter() - t
    print(f"  {label}: {dt*1000:.0f} ms, facts {s.db.execute('select count(*) from facts').fetchone()[0]}"); s.close()
shutil.rmtree(TMP)
