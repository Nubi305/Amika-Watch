# Re-review 4: claude/v15-heart (fixes 947180f..b65f2b3)

Independent reviewer (read-only worktree, probes with file-backed databases), 2026-12-02. **Verdict: fix.**
Tests at b65f2b3: Bridge 1154 passed / 8 skipped; bandit clean; AmikaCore 567; `swiftc -parse` on the changed Watch
files. No CI run for b65f2b3 (the Watch changes have never been compiled for watchOS).

Fixed: per-claim timing (identical rows stamped at local midnight, no claim or request log line, median 6.1 vs 5.9 ms
with a slow digest patched in, one stress request per day on the Watch); B2 (late pushes past the resend window are
dropped); the Watch bedtime notification link (by reading); N1 greeting by hour; N3 notifications removed by wipe; N5;
the private flag is passed only by moments.py, default off elsewhere; cap across midnight and DST; purge at 7 days.

## Blocking
- **B3. The number of claims reveals a stress check-in.** (a) the nightly purge line and Delete All line log
  `moment_claims` counts (data_lifecycle.py:99, 138; from moments.py:454): 3 on a stress day vs 1; (b) /debug
  store_counts.moment_claims; (c) by elimination from the shared cap: "bedtime wind-down skipped" (cap_reached) or
  "proactive alert capped" next to 2 moment rows means one was a stress check-in. Lead decision D-49: with Health
  Context off a stress check-in never reaches the Bridge (Watch-only, one a day); report no moment_claims counts.
- **B4.** alerts.py:365 `local.replace(hour=0, ...)` keeps fold=1: a claim in the repeated fall-back hour
  (Atlantic/Azores 2026-10-25 00:30, second pass) is stamped 01:00Z instead of 00:00Z.

## Non-blocking
1. A late refusal (past the resend window) is not recorded, so the Watch asks again under a new id: record a refusal
   for any id the Watch asked, however late, without presenting it.
2. The morning brief is only as fresh as the last digest refresh (stale right after a Bridge restart; not measured).
3. A morning push up to 4 h late is still presented, with the claim's time in its text.
4. Nothing calls disableBackgroundDelivery when both Health toggles go off (device effect not measured).
5. Not measured: encrypted traffic size could tell the fixed stress answer from a morning brief.
