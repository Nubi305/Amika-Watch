"""Adds up the "R3 {json}" lines of FableRound3Tests: python3 score_round3.py <log> [--stores]."""
import json, statistics, sys, collections
rows = [json.loads(l[3:]) for l in open(sys.argv[1], errors="replace").read().replace("\x00", "").splitlines() if l.startswith("R3 {")]
F = {m: [r for r in rows if r["what"] == "forget" and r["mode"] == m] for m in ("default", "all")}
X = {m: [r for r in rows if r["what"] == "fix" and r["mode"] == m] for m in ("default", "all")}
def bad(rs): return [r for r in rs if r.get("no_target") or r.get("no_plan") or r.get("refused")]
for m in ("default", "all"):
    rs = F[m]; ok = [r for r in rs if r not in bad(rs)]
    print(f"FORGET {m}: stores {len(rs)} (no target/plan/refused {len(bad(rs))}); an entry still states the value in {sum(r['stating_left']>0 for r in ok)}"
          f" (entries {sum(r['stating_left'] for r in ok)}); value left as bytes in {sum(r['bytes_left']>0 for r in ok)}; removed unshown {sum(r['unshown'] for r in ok)};"
          f" unrelated rows gone {sum(r['unrelated_gone'] for r in ok)} in {sum(r['unrelated_gone']>0 for r in ok)} stores; undo exact {sum(r['undo_exact'] for r in ok)};"
          f" MS-5 history under no listed key after: {sum(r['orphan_history']>0 for r in ok)} stores")
    if any("going_stated" in r for r in ok):
        print(f"   'N things go.' true {sum(r.get('going_stated')==r['actual'] for r in ok)} of {len(ok)}; 'Removed N.' true {sum(r.get('removed_stated')==r['actual'] for r in ok)} of {len(ok)}")
    by = collections.defaultdict(lambda: [0, 0, 0])
    for r in ok:
        b = by[r["shape"]]; b[0] += 1; b[1] += r["stating_left"] > 0; b[2] += r["bytes_left"] > 0
    print("   by class (stores / states it / bytes):", {k: tuple(v) for k, v in by.items()})
ok = [r for r in F["default"] if r not in bad(F["default"])]
if ok and any(r["maybe"] for r in ok):
    u = [r["maybe_unrelated"] for r in ok]
    print(f"HEADING 2: rows offered median {statistics.median(r['maybe'] for r in ok)}, max {max(r['maybe'] for r in ok)}; unrelated median {statistics.median(u)}, max {max(u)};"
          f" stores where it offers a row that says the value {sum(r['maybe_saying']>0 for r in ok)}")
for r in rows:
    if r["what"] == "forget" and r["rows"] > 100: print(f"   big store s{r['n']} {r['mode']}: rows {r['rows']}, plan {r.get('plan_ms')} ms, forget {r.get('forget_ms')} ms, heading 2 rows {r.get('maybe')} (unrelated {r.get('maybe_unrelated')})")
for m in ("default", "all"):
    rs = X[m]; ok = [r for r in rs if r not in bad(rs)]
    print(f"FIX {m}: stores {len(rs)} (no target/plan/refused {len(bad(rs))}); an entry still states the old value in {sum(r['old_entries']>0 for r in ok)}; recall gives the old value {sum(r['recall_old'] for r in ok)};"
          f" old stated or recalled {sum(r['old_entries']>0 or r['recall_old'] for r in ok)}; new recalled {sum(r['recall_new'] for r in ok)}; new held {sum(r['new_held'] for r in ok)}; removed unshown {sum(r['unshown'] for r in ok)};"
          f" unrelated gone {sum(r['unrelated_gone'] for r in ok)}; stated counts true {sum(r['facts_stated']==r['facts_actual'] and r['lines_stated']==r['lines_actual'] for r in ok)} of {len(ok)}")
if "--stores" in sys.argv:
    for r in rows: print(json.dumps(r, sort_keys=True))
