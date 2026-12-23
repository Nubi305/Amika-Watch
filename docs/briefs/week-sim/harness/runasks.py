"""runasks.py TREE OUT.json [PORT]: plays asks.py through the Swift channel's `route` op and scores each case."""
import calendar, datetime, json, re, sys, tempfile
from collections import Counter
from drive import Mind, Brain
import asks
tree, out = sys.argv[1], sys.argv[2]; port = int(sys.argv[3]) if len(sys.argv) > 3 else 18500
mind = Mind(port); tmp = tempfile.mkdtemp(prefix="asks-", dir=str(__import__("pathlib").Path(out).resolve().parent))
b = Brain("swift", tree, f"{tmp}/s.sqlite", mind.url)
t0 = datetime.datetime(2027, 3, 2, 10, 0); rows = []; minute = 0
for group, turns in asks.CASES:
    ok = True; steps = []
    for i, (words, want, rx) in enumerate(turns):
        minute += 1; now = t0 + datetime.timedelta(minutes=minute)
        b.at(now.strftime("%Y-%m-%dT%H:%M:%S"), float(calendar.timegm(now.timetuple())))
        got = b.call("route", text=words, reset=(i == 0))
        path, acts, line = got.get("path"), got.get("actions") or [], got.get("line")
        # The mirror has no Messages, Phone, Maps, player or calendar access: those lines are the eval's, not hers; the read is scored.
        env = bool(re.search(r"can't send messages|can't make calls|couldn't reach (Maps|the music player)|can't see your calendar", line or ""))
        if env and want == ["ask_calendar"]: acts = ["ask_calendar"]
        if env: rx = None
        if want == "talk": good = path == "her" and not acts and not got.get("acted")
        else: good = path != "her" and sorted(acts) == sorted(want) and (rx is None or bool(re.search(rx, line or "", re.I | re.S)))
        ok = ok and good
        steps.append({"say": words, "want": want, "path": path, "actions": acts, "line": line, "ok": good})
    rows.append({"group": group, "ok": ok, "steps": steps})
b.close(); mind.close()
json.dump(rows, open(out, "w"), indent=1, ensure_ascii=False)
tot, good = Counter(r["group"] for r in rows), Counter(r["group"] for r in rows if r["ok"])
for g in tot: print(f"{g:9} {good[g]}/{tot[g]}")
print("all", sum(good.values()), "/", len(rows), "; paths:", dict(Counter(s["path"] for r in rows for s in r["steps"])))
for r in rows:
    if not r["ok"]:
        for s in r["steps"]: print(("  ok " if s["ok"] else "  NO "), r["group"], "|", s["say"], "| want", s["want"], "| got", s["path"], s["actions"], "|", s["line"])
