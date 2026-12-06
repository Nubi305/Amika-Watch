from harness import *
import unicodedata
for name in ("people", "at1_said", "corrected"):
    p = fresh(); shutil.copy(f"stores2/{name}.old.sqlite", p)
    db = sqlite3.connect(p); b = db.execute("SELECT key, text, person, at FROM facts WHERE key LIKE 'person:%' OR ? = 'corrected' ORDER BY key", (name,)).fetchall(); bt = db.execute("SELECT key, text, state FROM threads").fetchall(); bh = db.execute("SELECT key, text FROM fact_history WHERE ?='corrected'", (name,)).fetchall(); db.close()
    s = NEW.MemoryStore(p, clock=lambda: START + 86400, repo_root=Path("/x"))
    a = s.db.execute("SELECT key, text, person, at FROM facts WHERE key LIKE 'person:%' OR ? = 'corrected' ORDER BY key", (name,)).fetchall()
    print("=====", name)
    for r in b: print("  before", [unicodedata.normalize("NFC", str(x)).encode("unicode_escape").decode()[:60] if isinstance(x, str) else x for x in r])
    for r in a: print("  after ", [str(x).encode("unicode_escape").decode()[:60] if isinstance(x, str) else x for x in r])
    if name == "corrected":
        print("  threads before", [(k[:13], t[:50], st) for k, t, st in bt]); print("  threads after ", [(k[:13], t[:50], st) for k, t, st in s.db.execute("SELECT key, text, state FROM threads")])
        print("  hist before", [(k[:13], t[:50]) for k, t in bh]); print("  hist after ", [(k[:13], t[:50]) for k, t in s.db.execute("SELECT key, text FROM fact_history")])
    s.close()
shutil.rmtree(TMP)
