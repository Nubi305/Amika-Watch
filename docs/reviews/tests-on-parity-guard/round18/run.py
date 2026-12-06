import sys, json, importlib.util, os, tempfile
import os; W = os.environ["AMIKA_TREE"]  # a checkout of parity-guard 1684d901; memory_lead.py is git show 64b476c3:amika-brain/amika_brain/memory.py
sys.path.insert(0, W + "/amika-brain")
from amika_brain import memory as M
from amika_brain.about_him import about_him
from amika_brain.ollama import learn_empty
spec = importlib.util.spec_from_file_location("amika_brain.memory_lead", "memory_lead.py"); L = importlib.util.module_from_spec(spec); sys.modules[spec.name] = L; spec.loader.exec_module(L)
import sets as S
def name(mod, l):
    f = [t for k, _, t in mod.facts_from(l) if k == "name"]
    return (mod.stated_name(l), f[0] if f else "")
def learned(said, fact):
    """What the learn call's path files for `fact` after his line `said`: the texts filed."""
    if learn_empty(fact): return ["<empty>"]
    his = about_him(fact, said)
    if his is None: return ["<not about him>"]
    s = M.MemoryStore(os.path.join(tempfile.mkdtemp(), "m.db"), clock=lambda: 1796032800)
    try:
        s.learn_inferred([his], said=said)
        return [f"{f.key.split(':')[0]}|{f.text}" for f in s.facts()]
    finally: s.close()
out = {"talk": [name(M, l) for l in S.TALK], "names": [name(M, l) for _, l, _ in S.NAMES], "caps": [name(M, l) for l in S.CAPS],
       "noframe": [learned(a, b) for a, b in S.NOFRAME], "framed": [learned(a, b) for a, b in S.FRAMED], "others": [learned(a, b) for a, b in S.OTHERS], "echo": [learned(a, b) for a, b in S.ECHO]}
json.dump(out, open("py_out.json", "w"), ensure_ascii=False, indent=0)
bad = [(l, n) for l, n in zip(S.TALK, out["talk"]) if any(n)]
print(f"1. talk: name filed {len(bad)} of {len(S.TALK)}"); [print("    ", b) for b in bad]
miss = [(c, l, n) for (c, l, want), n in zip(S.NAMES, out["names"]) if n[0] != want]
print(f"2. names: filed {len(S.NAMES) - len(miss)} of {len(S.NAMES)}"); [print("    miss", m) for m in miss]
ch = [(l, name(L, l), n) for l, n in zip(S.CAPS, out["caps"]) if tuple(name(L, l)) != tuple(n)]
print(f"3. caps: changed {len(ch)} of {len(S.CAPS)} against the lead 64b476c3"); [print("    ", c) for c in ch]
for l, n in zip(S.CAPS, out["caps"]): print("      ", repr(l), n[0] or "-")
isname = lambda fs: [f for f in fs if "name is" in f.lower() or "called" in f.lower() or "named" in f.lower() or "goes by" in f.lower()]
nf = [(a, b, f) for (a, b), f in zip(S.NOFRAME, out["noframe"]) if isname(f)]
print(f"4a. no frame: his name filed {len(nf)} of {len(S.NOFRAME)}"); [print("    ", x) for x in nf]
fr = [(a, b, f) for (a, b), f in zip(S.FRAMED, out["framed"]) if not isname(f)]
print(f"4b. framed: filed {len(S.FRAMED) - len(fr)} of {len(S.FRAMED)}"); [print("    miss", x) for x in fr]
ot = [(a, b, f) for (a, b), f in zip(S.OTHERS, out["others"]) if isname(f)]
print(f"4c. another person's name: filed as his {len(ot)} of {len(S.OTHERS)}"); [print("    ", x) for x in ot]
print("4d. echo:", [(a, b, f) for (a, b), f in zip(S.ECHO, out["echo"])])
