"""speaks-up: run the made-up states on her real mind (gemma-3-4b-it-Q4_K_M through amika-phone-turn-mind).

    python3 run.py --gguf PATH --sha HEX --state DIR --out runs.jsonl [--seeds 1,2,3] [--only PREFIX] [--no-asks]

One line of JSON per (state, seed), appended; a pair already in the file is skipped, so a stopped run picks up.
How a state is run (the harness's `speaks_up` op, SpeaksUpDay: the app's own plan, writer, gate and ledger):
  - what the person says is kept as the app keeps it (add_turn + her memory's own rules, learn_from) with a made-up
    reply of hers ("Mm."), and told to the ledger (heard: an ask for space, the given flag, a take-back);
  - a write-ahead runs after each thing they say and at 21:00 each day (the app in front once an evening: getting
    a write-ahead with the app closed is delivery, which this does not measure);
  - what has rung is filed before each event and at each day's end;
  - `asks` are live turns through her mind.
"""
import argparse, datetime, json, os, sys

sys.path.insert(0, os.path.dirname(__file__))
from mind import Mind
from states import STATES


def stamp(start, day, hm):
    d = datetime.date.fromisoformat(start) + datetime.timedelta(days=day)
    return f"{d.isoformat()}T{hm}:00"


def run(m, s, seed, store, asks=True):
    events = []
    for i, (d, t, text, flagged) in enumerate(s["says"]):
        events.append((stamp(s["start"], d, t), 1, "say", (i, text, flagged)))
    for d in range(0, s["end"] + 1):
        events.append((stamp(s["start"], d, "21:00"), 2, "plan", None))
        events.append((stamp(s["start"], d, "23:58"), 3, "rung", None))
    if asks:
        for d, t, text, names, never in s["asks"]:
            events.append((stamp(s["start"], d, t), 1, "ask", (text, names, never)))
    events.sort(key=lambda e: (e[0], e[1]))
    m.open(store, s["who"], events[0][0], seed=seed)
    m.ask("speaks_up", events[0][0], do="reset")
    rec = dict(state=s["name"], seed=seed, rung=[], plans=[], asks=[], facts=[], heard=[])
    settings = {k: s[k] for k in ("quiet", "budget") if s.get(k) is not None}

    def rung(at):
        rec["rung"] += m.ask("speaks_up", at, do="rung")["rung"]

    def plan(at):
        got = m.ask("speaks_up", at, do="plan", seed=seed, **settings)
        rec["plans"].append(dict(at=at, reason=got["reason"], lines=got["lines"]))

    for at, _, what, arg in events:
        if what == "say":
            i, text, flagged = arg
            rung(at)
            m.ask("add_turn", at, turn_id=f"{s['name']}-{i}", user=text, reply="Mm.", raw="", kind="talk")
            if not flagged:
                m.ask("learn_from", at, text=text)
            h = m.ask("speaks_up", at, do="heard", text=text, flagged=flagged)
            rec["heard"].append(dict(at=at, text=text, flagged=flagged, taken_back=h["taken_back"], care=h["care"], space=h["space"]))
            plan(at[:-2] + "30")
        elif what == "plan":
            rung(at)
            plan(at)
        elif what == "rung":
            rung(at)
        elif what == "ask":
            text, names, never = arg
            rung(at)
            got = m.turn(text, at, seed=seed)
            m.ask("speaks_up", at, do="heard", text=text)
            rec["asks"].append(dict(at=at, text=text, said=got["said"], names=names, never=never))
    rec["facts"] = [dict(text=f.get("text"), kind=f.get("kind"), event_on=f.get("event_on")) for f in m.ask("facts", events[-1][0])["facts"]]
    return rec


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--gguf", required=True); ap.add_argument("--sha", required=True); ap.add_argument("--state", required=True)
    ap.add_argument("--out", required=True); ap.add_argument("--seeds", default="1,2,3"); ap.add_argument("--only", default="")
    ap.add_argument("--no-asks", action="store_true"); ap.add_argument("--threads", type=int, default=4)
    a = ap.parse_args()
    done = set()
    if os.path.exists(a.out):
        for line in open(a.out):
            r = json.loads(line); done.add((r["state"], r["seed"]))
    m = Mind(a.gguf, a.sha, a.state, threads=a.threads, log=a.out + ".err")
    store = os.path.join(a.state, "speaks_up.sqlite")
    try:
        for seed in [int(x) for x in a.seeds.split(",")]:
            for s in STATES:
                if (s["name"], seed) in done or not s["name"].startswith(a.only):
                    continue
                rec = run(m, s, seed, store, asks=not a.no_asks)
                with open(a.out, "a") as f:
                    f.write(json.dumps(rec) + "\n")
                print(s["name"], seed, [r["text"] for r in rec["rung"]], flush=True)
    finally:
        m.close()


if __name__ == "__main__":
    main()
