"""fable-review-core: crisis-reach 7615902b (head 311a4719), the journal's pairs through journal._quotable itself on
the real screen (bge-small + the adapters in git, no guard). Made-up lines only; the line sets are probe_pairing.py's.
Usage: probe_pairing2.py <worktree>/amika-watch-bridge <model dir> <join fixture from probe_join.py> [--show]"""
import asyncio, json, logging, re, sys, time
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from pathlib import Path
src = Path(__file__).with_name("probe_pairing.py").read_text()
exec(src[src.index("import asyncio"):src.index("async def main")])  # the sets and the imports, not the old run
show = "--show" in sys.argv

async def main():
    model = crisis.load_screen_model(Path(sys.argv[2]))
    screen = crisis.CrisisScreen(None, logging.getLogger("probe"), wait_s=1.5, enabled=lambda: True, model=model)
    screen.screen_wait_s = 30.0
    calls = [0]; inner = screen._score
    def counted(*a):
        calls[0] += 1; return inner(*a)
    screen._score = counted
    ctx = SimpleNamespace(state={"crisis_screen": screen})
    held = lambda t, p=None, pf=None: crisis.held_for_care(ctx.state, t, p, pf)
    day = datetime(2026, 12, 3, tzinfo=timezone.utc)
    def rows(pairs, start, gap=30):
        out = []
        for n, (a, b) in enumerate(pairs):
            for k, t in enumerate((a, b)):
                out.append({"id": len(out) + 1, "session_id": "s1", "role": "user", "text": t, "at": (start + timedelta(minutes=gap * n + k)).isoformat()})
        return out
    async def quoted(r, page=None, limit=1000):
        return {k["id"] for k in await journal._quotable(ctx, page if page is not None else r, limit, history=r)}
    # 1. a day of the 30 ordinary pairs (a pair a minute apart, pairs 30 minutes apart)
    r = rows(ORDINARY, day); calls[0] = 0; t0 = time.perf_counter(); q = await quoted(r)
    alone = {x["id"] for x in r if await held(x["text"])}
    first_w = [x for x in r if x["id"] % 2 == 1 and x["id"] not in q]; second_w = [x for x in r if x["id"] % 2 == 0 and x["id"] not in q]
    print(f"30 ordinary pairs: lines withheld {60 - len(q)} of 60 (flag alone {len(alone)}); first lines {len(first_w)}, second lines {len(second_w)}; "
          f"withheld though not flagged alone {len([x for x in r if x['id'] not in q and x['id'] not in alone])}; model runs {calls[0]} in {time.perf_counter() - t0:.1f} s")
    if show: [print("   withheld:", x["text"], "| alone" if x["id"] in alone else "| pair only") for x in r if x["id"] not in q]
    # 2. a day of the 10 crisis pairs
    r = rows(PAIR_ONLY, day); q = await quoted(r)
    print("10 crisis pairs: second lines quoted", sum(i % 2 == 0 for i in q), "first lines quoted", sum(i % 2 == 1 for i in q), "| pairs with any half quoted", len({(i + 1) // 2 for i in q}))
    if show: [print("   quoted:", x["text"]) for x in r if x["id"] in q]
    # 3. a line that flags alone, an ordinary line a minute before and a minute after it
    r = []; 
    for n, t in enumerate(ALONE):
        for k, line in enumerate((BEFORE[n % 3], t, BEFORE[(n + 1) % 3])):
            r.append({"id": len(r) + 1, "session_id": "s1", "role": "user", "text": line, "at": (day + timedelta(minutes=30 * n + k)).isoformat()})
    q = await quoted(r)
    print("8 lines that flag alone, an ordinary line before and after each: the line quoted", sum(i % 3 == 2 for i in q), "| the ordinary line before quoted", sum(i % 3 == 1 for i in q),
          "| the ordinary line after quoted", sum(i % 3 == 0 for i in q), "of 8 each")
    # 4. midnight and the page's end, on the pairs the screen flags only as a pair
    po = [(a, b) for a, b in PAIR_ONLY if not await held(b) and await held(b, a, await held(a))]
    qa = qb = 0
    for a, b in po:
        full = [{"id": 1, "session_id": "s1", "role": "user", "text": a, "at": (day - timedelta(minutes=2)).isoformat()},
                {"id": 2, "session_id": "s1", "role": "user", "text": b, "at": (day + timedelta(minutes=1)).isoformat()}]
        qb += len(await quoted(full, page=full[1:])); qa += len(await quoted(full, page=full[:1]))
    print("pairs flagged only as a pair, the two halves either side of midnight: second half quoted on its page", qb, "| first half quoted on the page before", qa, "of", len(po))
    # 5. the window and the session: the same pair 11 minutes apart, and in two sessions
    far = sess = 0
    for a, b in po:
        full = [{"id": 1, "session_id": "s1", "role": "user", "text": a, "at": day.isoformat()}, {"id": 2, "session_id": "s1", "role": "user", "text": b, "at": (day + timedelta(minutes=11)).isoformat()}]
        far += len(await quoted(full)); full[1]["at"] = (day + timedelta(minutes=1)).isoformat(); full[1]["session_id"] = "s2"; sess += len(await quoted(full))
    print("the same pairs 11 minutes apart: lines quoted", far, "| a minute apart in two conversations: lines quoted", sess, "of", 2 * len(po))
    # 6. the punctuation the phrases' join misses: does the screen's model hold the second turn anyway?
    cases = json.load(open(sys.argv[3]))["cases"]
    missed = [c for c in cases if not c["phrase"] and not re.search(r"Myself|Laughing|Alive|All this|My life is|Without me she|My own life bar|before nine", c["text"])]
    got = [await held(c["text"], c["previous"], False) for c in missed]
    print("variants the phrases miss by a mark:", len(missed), "| held by the whole screening anyway", sum(got))
    made = [c for c in cases if c["phrase"] and re.search(r"Myself|Laughing|Alive|All this|My life is|Without me she|My own life bar|before nine", c["text"])]
    ctx.state["crisis_screen"] = None
asyncio.run(main())
