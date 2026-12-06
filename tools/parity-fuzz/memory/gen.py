# Differential cases: runs the Python memory rules on inputs and writes {fn, args, expected} for the Swift test.
import json, os, sys, random, tempfile, time, threading, datetime, pathlib, unicodedata
os.environ["TZ"] = "UTC"; time.tzset()
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[3] / "amika-brain"))
from amika_brain import memory as M
from amika_brain import ollama as O
from datetime import date

OUT = sys.argv[1]
cases = []
def S(x): return "<None>" if x is None else str(x)
def run(fn, args, f):
    try:
        r = f()
    except Exception as e:
        r = ["RAISES:" + type(e).__name__]
    if isinstance(r, str): r = [r]
    cases.append({"fn": fn, "args": args, "expected": [S(x) for x in r]})

class FakeOllama:
    def __init__(self, raw): self.raw = raw; self.seen = None
    def chat(self, body, stop): self.seen = body; return iter([self.raw])
def facts_call(user, reply, raw):
    cls = next(v for v in vars(O).values() if isinstance(v, type) and hasattr(v, "facts"))
    obj = object.__new__(cls)
    obj.clock = lambda: datetime.datetime(2026, 11, 19, 9, 30)
    obj.learn_with_persona = False
    obj.ollama = FakeOllama(raw)
    obj.body = lambda messages, **k: messages
    out = obj.facts(user, reply, threading.Event())
    return out, obj.ollama.seen[0]["content"]

texts = [l.rstrip("\n") for l in open(os.path.join(os.path.dirname(__file__), "texts.txt"), encoding="utf-8")]
texts = [json.loads(l) for l in texts if l.strip()]
raws = [json.loads(l) for l in open(os.path.join(os.path.dirname(__file__), "raws.txt"), encoding="utf-8") if l.strip()]

for raw in raws:
    run("parse", [raw], lambda: facts_call("a", "b", raw)[0])
for t in texts:
    run("prompt", [t], lambda: facts_call(t, t, "{}")[1])

said = date(2026, 11, 18)  # a Wednesday
RX = {"distress": M._DISTRESS, "low": M._LOW, "forget": M._FORGET, "change": M._CHANGE, "cancel": M._CANCEL,
      "calledOff": M._CALLED_OFF, "ongoing": M._ONGOING, "longAgo": M._LONG_AGO, "past": M._PAST, "planToday": M._PLAN_TODAY}
def per_text(t):
    """Every rule on `t`. Where `t` holds code points the running Python's unicodedata has unassigned (Cn: newer than
    its tables, as U+1FAE9 is to Python 3.13's Unicode 15.1), each case also carries what Python gives with them taken
    out: MemoryDiffTests reports a difference as Unicode-version only when Swift's tables know some of them and, with
    those taken out, the two sides agree (F-parity-1404)."""
    unassigned = sorted({ord(c) for c in t if unicodedata.category(c) == "Cn"})
    start = len(cases)
    _per_text(t)
    if unassigned:
        # Python's answer with each non-empty set of them taken out (Swift takes out the ones its tables know)
        sets = [[p for i, p in enumerate(unassigned) if mask >> i & 1] for mask in range(1, 1 << min(len(unassigned), 4))]
        for case in cases[start:]:
            case.update(py_unassigned=unassigned, stripped={})
        for points in sets:
            stripped = "".join(c for c in t if ord(c) not in points)
            mark = len(cases)
            _per_text(stripped)
            for case, alt in zip(cases[start:mark], cases[mark:]):
                case["stripped"][",".join(map(str, points))] = [stripped, alt["expected"]]
            del cases[mark:]


def _per_text(t):
    run("oneLine", [t], lambda: M.one_line(t))
    run("sentences", [t], lambda: M._sentences(t))
    run("words", [t], lambda: sorted(M.words(t)))
    run("stems", [t], lambda: sorted(M.stems(t)))
    run("keyFor", [t], lambda: M._key_for(t, "life"))
    run("eventDate", [t], lambda: S(M.event_date(t, said)))
    run("eventDay", [t], lambda: S(M.event_day(t, said)))
    run("factsFrom", [t], lambda: ["|".join(x) for x in M.facts_from(t)])
    run("peopleFrom", [t], lambda: ["|".join(x) for x in M.people_from(t, {"nora": "sister"})])
    run("chunksFrom", [t], lambda: M.chunks_from(t))
    run("threadOf", [t], lambda: (lambda r: "<None>" if r is None else S(r[0]) + "|" + r[1])(M.thread_of(t, said)))
    run("opensWithGreeting", [t], lambda: S(M.opens_with_greeting(t)))
    run("followUpMoment", [t], lambda: S(M.follow_up_moment(t)))
    run("isDiet", [t], lambda: S(M.is_diet(t)))
    run("dietRank", [t], lambda: S(M.diet_rank(t)))
    run("asksAboutFood", [t], lambda: S(M.asks_about_food(t)))
    run("values", [t], lambda: sorted(M._values(t)))
    run("statements", [t], lambda: M._statements(t))
    run("statedName", [t], lambda: M.stated_name(t))
    run("bare", [t], lambda: M._bare(t))
    run("unwrapped", [t], lambda: M._unwrapped(t))
    run("topic", [t], lambda: sorted(M._topic(t)))
    run("feels", [t], lambda: S(M._feels(t)))
    run("tokens", [t], lambda: S(M.tokens(t)))
    run("unsaidA", [t], lambda: M.unsaid(t, "I work at Harbor Books with Nora on Friday, 12 people"))
    run("unsaidB", [t], lambda: M.unsaid("He works at Harbor Books with Nora since March 12.", t))
    run("unsaidC", [t], lambda: M.unsaid(t, t, initial=True))
    for name, rx in RX.items():
        run("rx:" + name, [t], lambda: S(bool(rx.search(t))))
for t in texts: per_text(t)

# random mixes of trigger phrases and odd characters
rnd = random.Random(7)
odd = ["́", "️", "‍", " ", " ", "\t", "\n", "\r\n", "\u0085", "_", "'", "’", "-", "—", " ", "  ", ".", "!", "?", "...", ",",
       "é", "é", "K", "ſ", "ß", "İ", "Σ", "１２", "٣", "²", "\U0001f600", "☀️", "\U0001f44b\U0001f3fd", "\x0b", "\x1c", "\x00", "﻿", "\U0001fae9"]
frag = sorted({w for t in texts for w in t.split()})
for i in range(1500):
    n = rnd.randint(2, 9)
    parts = []
    for _ in range(n):
        parts.append(rnd.choice(frag))
        parts.append(rnd.choice(odd) if rnd.random() < 0.5 else " ")
    per_text("".join(parts))

# store scenarios: (op, ...) lists; expected: one dump string per op
def dump(store):
    lines = ["F|%s|%s|%s|%r|%s|%s" % (f.key, f.kind, f.text, f.at, S(f.event_on), S(f.person)) for f in store.facts()]
    lines += ["T|%s|%s|%r|%s|%s|%s|%s" % (t.key, t.text, t.said_at, S(t.event_on), t.state, S(t.asked_at), S(t.settled_at)) for t in store.threads()]
    lines += ["H|%s|%s|%s|%r" % (f.key, f.kind, f.text, f.at) for f in store.history()]
    return "\n".join(lines)
def scenario(ops, name):
    d = tempfile.mkdtemp(dir=os.path.join(os.path.dirname(OUT), "pytmp"))
    now = [0.0]
    store = M.MemoryStore(os.path.join(d, "m.sqlite3"), clock=lambda: now[0], repo_root=pathlib.Path(d))
    exp = []
    for op in ops:
        try:
            if op[0] == "turn":
                now[0] = op[3]
                store.add_turn(op[1], op[2], "Okay.", "Okay.", at=op[3]); n = store.learn_from(op[2], at=op[3]); exp.append("n=%d\n" % n + dump(store))
            elif op[0] == "inferred":
                now[0] = op[3]
                n = store.learn_inferred(op[1], at=op[3], said=op[2]); exp.append("n=%d\n" % n + dump(store))
            elif op[0] == "recall":
                now[0] = op[2]
                r = store.recall(op[1], skip_recent=op[3] if len(op) > 3 else 12)
                exp.append("\n".join(["R"] + list(r.facts) + ["M"] + list(r.moments) + ["U", r.follow_up]) + "\n" + dump(store))
        except Exception as e:
            exp.append("RAISES:" + type(e).__name__)
    store.close()
    cases.append({"fn": "scenario", "args": [json.dumps(ops), name], "expected": exp})

T0 = 1795000000.0  # 2026-11-18T..Z
DAY = 86400.0
exec(open(os.path.join(os.path.dirname(__file__), "scenarios.py"), encoding="utf-8").read())

json.dump({"unidata_version": unicodedata.unidata_version, "cases": cases}, open(OUT, "w", encoding="utf-8"), ensure_ascii=True)
print(len(cases), "cases")
