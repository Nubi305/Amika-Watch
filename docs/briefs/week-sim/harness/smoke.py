import sys, json, tempfile, calendar, datetime
from drive import Mind, Brain
tree = sys.argv[1]
mind = Mind(18111)
tmp = tempfile.mkdtemp(dir="/tmp/claude-0/s/285027722971/scratchpad")
try:
    for kind in ("swift", "python"):
        b = Brain(kind, tree, f"{tmp}/{kind}.sqlite", mind.url)
        print(kind, b.opened.get("pieces"), b.started.get("pieces"))
        t0 = datetime.datetime(2027, 3, 1, 7, 30)
        says = ["Morning. My sister Imke is visiting on Saturday.", "My dentist appointment is on Thursday at 3pm.",
                "I go to the gym every Monday, Wednesday and Friday at 6:30.", "Remind me to call Imke at 6pm.",
                "What's on tomorrow?", "What's my sister's name?"]
        for i, say in enumerate(says):
            t = t0 + datetime.timedelta(minutes=10 * i)
            b.at(t.isoformat(), calendar.timegm(t.timetuple()))
            ctx = f"[Context: time {t.isoformat()}+00:00; timezone UTC; he is talking to you through his iPhone]"
            got = b.call("turn", text=say, context=ctx, note=False)
            print(" >", say, "\n   <", [s["text"] for s in got["segments"]], got.get("path"), got.get("actions"), got.get("error"))
            if got["prompt"]: print("   last:", got["prompt"][-1]["content"][-600:].replace("\n", " | "))
        print(json.dumps(b.call("facts")["facts"], indent=0)[:3000])
        print(json.dumps(b.call("threads")["threads"])[:1500])
        print(b.call("fired"))
        b.close()
finally:
    mind.close()
