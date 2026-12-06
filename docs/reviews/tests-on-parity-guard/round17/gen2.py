import time, unicodedata
from harness import *
sys.path.insert(0, W + "/tools")
import memory_vectors as MV
spec = importlib.util.spec_from_file_location("amika_brain.memory_4c11", str(Path(__file__).parent / "memory_4c11.py"))
MID = importlib.util.module_from_spec(spec); sys.modules[spec.name] = MID; spec.loader.exec_module(MID)
OUT = Path(__file__).parent / "stores2"; OUT.mkdir(exist_ok=True)
for f in OUT.glob("*"): f.unlink()
def say(s, lines, t0):
    for i, l in enumerate(lines):
        s.add_turn(f"t{t0}-{i}", l, "Okay.", "Okay.", at=t0 + 60 * i); s.learn_from(l, at=t0 + 60 * i)
def seal(s):
    s.db.execute("PRAGMA wal_checkpoint(TRUNCATE)"); s.db.execute("PRAGMA journal_mode=DELETE"); s.close()
def counts(p):
    o = sqlite3.connect(p); c = [o.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in ("facts", "fact_history", "threads")]
    f = o.execute("SELECT value FROM meta WHERE name='straight_keys'").fetchone(); o.close(); return c, f
def finish(name, p):
    q = OUT / f"{name}.work.sqlite"; shutil.copy(p, q)
    t = time.perf_counter(); n = NEW.MemoryStore(q, clock=lambda: START + 86400, repo_root=Path("/x")); dt = time.perf_counter() - t
    d1 = MV.canonical_dump(n.db); (OUT / f"{name}.py.dump").write_text(d1); n.close()
    n = NEW.MemoryStore(q, clock=lambda: START + 86400, repo_root=Path("/x")); same = MV.canonical_dump(n.db) == d1; n.close()
    print(name, "before", counts(p), "after", counts(q), f"open {dt*1000:.0f} ms", "second open same", same)
    for e in ("", "-wal", "-shm"): Path(str(q) + e).unlink(missing_ok=True)
def build(name, old_lines, mid_lines=None, sql=(), mid=False):
    p = OUT / f"{name}.old.sqlite"
    s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x")); say(s, old_lines, START)
    for q in sql: s.db.execute(*q)
    seal(s)
    if mid or mid_lines:
        s = MID.MemoryStore(p, clock=lambda: START + 3600, repo_root=Path("/x")); say(s, mid_lines or [], START + 3600); seal(s)
    finish(name, p)
    return p
lines = [l for l in json.load(open("lines.json")) if len(l) < 2000]
people = ["My brother Ta’Shawn moved to Oslo.", "My brother Ta'Shawn moved to Oslo.", "My brother Ta`Shawn is a plumber.", "My sister Nora’s party is on Friday.",
          "My boss O’Neil is strict.", "My boss O'Neil is strict.", "My friend D’Angelo is visiting on Saturday.", "My friend D´Angelo is a teacher.",
          "My friend José’s dog is ill.", unicodedata.normalize("NFD", "My friend José’s dog is ill."), "My friend Zoë’s car broke down.", unicodedata.normalize("NFD", "My friend Zoë's car broke down."),
          "My friend 𝒜lex’s flat is tiny.", "My cousin Ana’s wedding is on Sunday.", "My cousin Ana‘s wedding is on Sunday."]
corr = ["I’ve got my driving test on Friday.", "I've got my driving test on Friday.", "Actually my driving test is on Monday now.",
        "I can’t make my sister’s party on Saturday.", "Actually the party is on Sunday now.", "I can't make my sister's party on Saturday.",
        "We’re flying to Corvane on Tuesday.", "Actually we’re flying on Wednesday now.", "We’re flying to Corvane on Tuesday."]
build("corpus_new", lines)
build("people", people)
build("corrected", corr)
build("at1", lines[::3] + people + corr, mid=True)                       # pass 1 by 4c1116ac, nothing said after
build("at1_said", lines[::5] + people, mid_lines=people + corr + lines[1::7])  # pass 1, then 4c1116ac filed more at flag 1
shutil.copy("stores/cap.old.sqlite", OUT / "cap.old.sqlite"); finish("cap", OUT / "cap.old.sqlite")
# a store already at 2 that still holds an old key: untouched
p = OUT / "at2.old.sqlite"; s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x")); say(s, corr[:1] + people[:1], START)
s.db.execute("INSERT INTO meta (name, value) VALUES ('straight_keys', '2')"); seal(s); b = sqlite3.connect(p).execute("SELECT key, text FROM facts").fetchall(); finish("at2", p)
p = fresh(); s = NEW.MemoryStore(p, repo_root=Path("/x")); print("a new store's flag:", s.db.execute("SELECT value FROM meta WHERE name='straight_keys'").fetchone()); s.close()
shutil.rmtree(TMP)
