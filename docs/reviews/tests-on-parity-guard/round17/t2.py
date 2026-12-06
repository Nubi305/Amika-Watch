from harness import *
exec(open("t1.py").read().split('print("== A.')[0].split("from harness import *")[1])
K = lambda t: NEW._key_for(t, "life")[:13]; KO = lambda t: NEW._key_for(t.translate(NEW._AS_SPACES), "life")[:13]
print("== B. chain")
X = "We can’t go to the D Angelo show in Corvane."; Y = "We can't go to the D’Angelo show in Corvane."
print("old X", KO(X), "new X", K(X), "old Y", KO(Y), "new Y", K(Y))
for order in ([X, Y], [Y, X]):
    b, s = old_then_new(order); print("before", short(b[0])); print("  after", short(facts(s)), "HIST", short(hist(s)))
    for l in order: s.learn_from(l, at=START + 86400 + 60)
    print("  again", short(facts(s)), "HIST", short(hist(s))); s.close()
print("== C. thread with the mark, fact said again without it")
A1 = "I can’t wait for my exam on Friday."; A2 = "I can t wait for my exam on Friday."
print("old", KO(A1), KO(A2), "new", K(A1), K(A2))
b, s = old_then_new([A1, A2])
print("before", short(b[0]), short(b[2])); print("  after", short(facts(s)), short(thr(s)))
s.learn_from(A2, at=START + 86400 + 60); print("  again", short(facts(s)), short(thr(s)))
s.learn_from("Forget that.", at=START + 86400 + 120); print("  forgot", short(facts(s)), short(thr(s))); s.close()
print("== C2. two different new keys from one old key (ports)")
T1 = "We can’t see the dog s vet on Friday, I won t go."; T2 = "We can t see the dog s vet on Friday, I won’t go."
print("old", KO(T1), KO(T2), "new", K(T1), K(T2))
b, s = old_then_new([T2, T1]); print("before", short(b[0]), short(b[2])); print("  after", short(facts(s)), short(thr(s))); s.close()
print("== D. corrected, baseline in a store that was always new")
p = fresh(); s = NEW.MemoryStore(p, clock=lambda: START, repo_root=Path("/x"))
for i, l in enumerate(["I’ve got my driving test on Friday.", "Actually my driving test is on Monday now."]): s.learn_from(l, at=START + 60*i)
s.learn_from("I’ve got my driving test on Friday.", at=START + 86400 + 60); print("  again", short(facts(s)), "T", short(thr(s)))
s.learn_from("Forget that.", at=START + 86400 + 120); print("  forgot", short(facts(s)), "H", short(hist(s)), "T", short(thr(s))); s.close()
shutil.rmtree(TMP)
