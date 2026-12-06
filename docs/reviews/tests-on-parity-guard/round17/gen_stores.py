import random, time
from harness import *
sys.path.insert(0, W + "/tools")
import memory_vectors as MV
OUT = Path(__file__).parent / "stores"
random.seed(17)
lines = [l for l in json.load(open("lines.json")) if len(l) < 2000]
MARKS = "’‘´`ʼʹʻ′‛＇"
def straighten(l):
    for m in MARKS: l = l.replace(m, "'")
    return l
def build(name, said, sql=()):
    p = OUT / f"{name}.old.sqlite"
    for e in ("", "-wal", "-shm"): Path(str(p) + e).unlink(missing_ok=True)
    s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x"))
    for i, l in enumerate(said):
        s.add_turn(f"t{i}", l, "Okay.", "Okay.", at=START + 60 * i); s.learn_from(l, at=START + 60 * i)
    for q in sql: s.db.execute(*q)
    s.db.execute("PRAGMA wal_checkpoint(TRUNCATE)"); s.db.execute("PRAGMA journal_mode=DELETE"); s.close()
    q = OUT / f"{name}.work.sqlite"; shutil.copy(p, q)
    t = time.perf_counter(); n = NEW.MemoryStore(q, clock=lambda: START + 86400, repo_root=Path("/x")); dt = time.perf_counter() - t
    (OUT / f"{name}.py.dump").write_text(MV.canonical_dump(n.db))
    c = [n.db.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in ("facts", "fact_history", "threads")]
    n.close(); 
    for e in ("", "-wal", "-shm"): Path(str(q) + e).unlink(missing_ok=True)
    o = sqlite3.connect(p); c0 = [o.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in ("facts", "fact_history", "threads")]; o.close()
    print(name, "lines", len(said), "old rows", c0, "after", c, f"open {dt*1000:.0f} ms")
build("corpus", lines)
mixed = []
for l in lines:
    mixed += [l, straighten(l)] if random.random() < .5 else [straighten(l), l]
build("corpus_twice", mixed, [("UPDATE threads SET state='asked', asked_at=said_at+3600 WHERE id % 3 = 0",),
                              ("UPDATE threads SET state='settled', asked_at=said_at+3600, settled_at=said_at+7200 WHERE id % 5 = 0",)])
shuf = mixed[:]; random.shuffle(shuf)
build("corpus_shuffled", shuf, [("UPDATE threads SET state='asked', asked_at=said_at+60 WHERE id % 2 = 0",),
                                ("UPDATE threads SET state='settled', settled_at=said_at+7200 WHERE id % 7 = 0",)])
build("targeted", ["We can’t go to the D Angelo show in Corvane.", "We can't go to the D’Angelo show in Corvane.",
                   "I can’t wait for my exam on Friday.", "I can t wait for my exam on Friday.",
                   "We can t see the dog s vet on Friday, I won’t go.", "We can’t see the dog s vet on Friday, I won t go.",
                   "I’ve got my driving test on Friday.", "Actually my driving test is on Monday now.",
                   "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive me home in the morning after."])
build("empty", [])
