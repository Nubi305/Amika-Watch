from harness import *
def facts(s): return s.db.execute("SELECT key, text FROM facts ORDER BY id").fetchall()
def hist(s): return s.db.execute("SELECT key, text FROM fact_history ORDER BY id").fetchall()
def thr(s): return s.db.execute("SELECT key, text, state FROM threads ORDER BY id").fetchall()
def old_then_new(lines, sql=()):
    p = fresh(); s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x"))
    for i, l in enumerate(lines):
        s.add_turn(f"t{i}", l, "Okay.", "Okay.", at=START + 60*i); s.learn_from(l, at=START + 60*i)
    for q in sql: s.db.execute(*q)
    before = (facts(s), hist(s), thr(s)); s.close()
    return before, NEW.MemoryStore(p, clock=lambda: START + 86400, repo_root=Path("/x"))
short = lambda rows: [(r[0][:13],) + tuple(x if not isinstance(x, str) else x[:60] + ("…" if len(x) > 60 else "") for x in r[1:]) for r in rows]
print("== A. long sentence, wrapper cut at 240")
long_diet = "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive me home in the morning after"
long_rem = "Please remember that " + long_diet[0].lower() + long_diet[1:] + "."
for l in (long_diet + ".", long_rem):
    b, s = old_then_new([l]); print(len(l), "before", short(b[0])); print("  after ", short(facts(s)))
    s.learn_from(l, at=START + 86400 + 60); print("  again ", short(facts(s))); s.close()
print("== B. chain: new key of X is old key of Y (two marks)")
X = "My mum’s been staying at Land s End."; Y = "My mum's been staying at Land’s End."
for order in ([X, Y], [Y, X]):
    b, s = old_then_new(order); print("before", short(b[0])); print("  after", short(facts(s)), "HIST", short(hist(s)))
    for l in order: s.learn_from(l, at=START + 86400 + 60)
    print("  again", short(facts(s)), "HIST", short(hist(s))); s.close()
print("== C. thread with marks, fact said again without the mark (same old key)")
b, s = old_then_new(["My mum’s exam is on Friday.", "My mum s exam is on Friday."])
print("before", short(b[0]), short(b[2])); print("  after", short(facts(s)), short(thr(s)))
s.learn_from("My mum s exam is on Friday.", at=START + 86400 + 60); print("  again", short(facts(s)), short(thr(s))); s.close()
print("== D. corrected fact")
b, s = old_then_new(["I’ve got my driving test on Friday.", "Actually my driving test is on Monday now."])
print("before", short(b[0]), "H", short(b[1]), "T", b[2]); print("  after", short(facts(s)), "H", short(hist(s)), "T", thr(s)); 
s.learn_from("I’ve got my driving test on Friday.", at=START + 86400 + 60); print("  again", short(facts(s)), "T", short(thr(s)))
s.learn_from("Forget that.", at=START + 86400 + 120); print("  forgot", short(facts(s)), "H", short(hist(s)), "T", short(thr(s))); s.close()
shutil.rmtree(TMP)
