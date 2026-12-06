import importlib.util, json, sys, os, shutil, sqlite3, tempfile, collections
from pathlib import Path
W = os.environ["AMIKA_TREE"]  # a checkout of parity-guard 4c1116ac
sys.path.insert(0, W + "/amika-brain")
import amika_brain
from amika_brain import memory as NEW
spec = importlib.util.spec_from_file_location("amika_brain.memory_17df", str(Path(__file__).parent / "memory_17df.py"))
OLD = importlib.util.module_from_spec(spec); sys.modules[spec.name] = OLD; spec.loader.exec_module(OLD)
START = 1796032800.0
TMP = Path(tempfile.mkdtemp(dir=str(Path(__file__).parent)))
n = 0
def fresh():
    global n; n += 1
    return TMP / f"s{n}.sqlite3"
def dump(store):
    db = store.db
    return {t: db.execute(f"SELECT key, text FROM {t} ORDER BY id").fetchall() for t in ("facts", "fact_history", "threads")}
def run(mod_first, line, extra=()):
    p = fresh()
    s = mod_first.MemoryStore(p, clock=lambda: START, repo_root=Path("/nonexistent"))
    s.add_turn("t0", line, "Okay.", "Okay.", at=START); s.learn_from(line, at=START)
    first = dump(s); s.close()
    s = NEW.MemoryStore(p, clock=lambda: START + 100, repo_root=Path("/nonexistent"))
    opened = dump(s)
    s.add_turn("t1", line, "Okay.", "Okay.", at=START + 60); s.learn_from(line, at=START + 60)
    again = dump(s)
    s.add_turn("t2", "Forget that.", "Okay.", "Okay.", at=START + 120); s.learn_from("Forget that.", at=START + 120)
    after = dump(s); s.close()
    return first, opened, again, after
if __name__ == "__main__":
    lines = json.load(open(sys.argv[1]))
    lines = [l for l in lines if len(l) < 2000]
    cls = collections.Counter(); ex = collections.defaultdict(list)
    for l in lines:
        try:
            o = run(OLD, l); nw = run(NEW, l)
        except Exception as e:
            cls["EXC " + type(e).__name__] += 1; ex["EXC"].append((l, repr(e))); continue
        cnt = lambda d: tuple(len(d[t]) for t in ("facts", "fact_history", "threads"))
        same_first = sorted(t for k, t in o[0]["facts"]) == sorted(t for k, t in nw[0]["facts"])
        if cnt(o[2]) == cnt(nw[2]) and cnt(o[3]) == cnt(nw[3]):
            cls["same counts"] += 1
        else:
            k = ("old and new filed the same words" if same_first else "old filed other words") + f" again {cnt(o[2])} vs {cnt(nw[2])} forgot {cnt(o[3])} vs {cnt(nw[3])}"
            cls[k] += 1; ex[k].append(l)
    for k, v in cls.most_common(): print(v, k)
    json.dump({k: v[:12] for k, v in ex.items()}, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
    shutil.rmtree(TMP)
