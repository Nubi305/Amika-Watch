"""fable-review-core, round F: the stranger's lines (linesF.json) as store cases. Usage (from <new worktree>/amika-brain,
TZ=UTC): python gen_cases_f.py <linesF.json> <out cases.json>
Times: he opens on Thu 3 Dec 2026 12:00 UTC. A "later" that tells how it went (T2, T4) is said the day after the thread's
day (as the NEW tree dates it; 2 days after opening when it opens none or has no day) at 18:00; every other "later" is
said 3 hours after opening. T2 and T4, odd numbers: she had asked about it first (mark_asked, and her follow-up line of
the new tree as the reply of a turn of his before it). T9: one message."""
import json, sys, tempfile
from datetime import date, datetime, timezone
from pathlib import Path
sys.path.insert(0, ".")
from amika_brain import memory as M
T0 = datetime(2026, 12, 3, 12, 0, tzinfo=timezone.utc).timestamp()
lines = json.load(open(sys.argv[1])); want = dict(T1=20, T2=20, T3=20, T4=20, T5=20, T6=10, T7=15, T8=15, T9=30)
cases = []
def opened(text):
    clock = {"now": T0}
    with tempfile.TemporaryDirectory() as home:
        store = M.MemoryStore(Path(home) / "memory.sqlite3", clock=lambda: clock["now"])
        store.add_turn("0", text, "Mm.", "Mm."); store.learn_from(text)
        ts = store.threads()
        return ts[0] if ts else None
for g, n in want.items():
    assert len(lines[g]) == n, (g, len(lines[g]))
    for i, item in enumerate(lines[g], 1):
        first = item.get("open") or item["said"]
        steps = [dict(his=first, hers="Mm.", at=T0)]
        extra = {}
        if "later" in item:
            at = T0 + 3 * 3600
            if g in ("T2", "T4"):
                t = opened(first)
                day = date.fromisoformat(t.event_on) if t and t.event_on else date(2026, 12, 4)
                at = datetime(day.year, day.month, day.day, 18, 0, tzinfo=timezone.utc).timestamp() + 86400
                if i % 2 and t is not None:
                    line = M.follow_up_line(t, date.fromtimestamp(at))
                    steps.append(dict(his="Hey.", hers=line, at=at - 600, mark_asked=True))
                    extra["asked"] = True
            steps.append(dict(his=item["later"], hers="Mm.", at=at))
        cases.append(dict(id=f"{g}{i:02d}", group=g, steps=steps, new_day=item.get("new_day", ""), **extra))
json.dump(cases, open(sys.argv[2], "w"), indent=1, ensure_ascii=False); print(len(cases))
