# Re-review 3: claude/v15-heart (fixes 7b73e91..947180f)

Independent reviewer (read-only worktree, probes), 2026-12-02. **Verdict: fix.**

Tests: at 947180f Bridge 997 passed / 2 skipped, AmikaCore 536. Trial merge with alerts 619b936 (3 append-only conflicts,
both sides kept): Bridge 1149 passed / 8 skipped, AmikaCore 566 with the reviewer's probes. No Apple CI run exists for
947180f: app code changed since 4bd540c has never been compiled (`swiftc -parse` passes on the 6 changed app files).

## Earlier findings
- Lead decision (Health Context off, stress leaves nothing that tells it apart): fields and text fixed (every table, log
  line, /debug, /alerts, /scheduled-tasks and /chat/history identical for morning and stress). Timing NOT fixed: new B1.
- Watch "Forget moments" clears ledger, disclaimer, ask ids: fixed (no app-wide Watch Delete All exists yet).
- HealthKit observers at launch, completion() after handling, toggles without relaunch, no prompt before settings: fixed
  (read; device behaviour not measured).
- amika://moment/bedtime: iPhone fixed; Watch not reached: notification taps go to HourlyScheduler's delegate
  (HourlyScheduler.swift:215 ignores non-hourly categories and never reads userInfo deep_link).
- Refused morning asked once: fixed. N1 stable ids: fixed but introduced B2. N3 Bridge morning note: fixed. N5, N6, N8: fixed.

## Blocking
### B1. A stress check-in can still be told apart by timing (Health Context off)
- Time of day: proactive_claims.created_at (kept 7 days) and 3 bridge.log lines carry the real time; a moment claim
  outside moments.in_morning_window() that is not bedtime is a stress check-in.
- Cadence: a refused stress check-in is not recorded (MomentPolicy.recordsAnswer, Moments.swift:153; id dropped on
  cap_reached, MomentsWatch.swift:124), so the Watch re-asks every 5 minutes (12 claims an hour in a probe), each logging
  'proactive claim refused', 'moment claim decision=cap_reached' and the request line. A refused morning is asked once.
- Duration: only a morning claim builds the brief (1502 ms vs 1.5 ms with a slow feed; live mail adds triage lines).
- Lead decision: timing counts. Fix: Watch records a cap_reached stress answer until the end of the local day; no
  per-claim log lines and no request-log line for /moments/claim; proactive_claims.created_at for moments at day
  granularity (local_day suffices for cap and purge); a morning claim reads only the cached digest, never refreshes.

### B2. A lost stress push is presented hours later
MomentsWatch.swift:121 accepts a late push whenever askIds.pending(id) is set, with no age limit (Moments.swift:654).
A stress ask at 14:03 whose push arrives at 19:03 is presented with haptic and notification. Before this commit late
pushes were dropped. Fix: accept a late push only within resendWindow(kind) of the ask (or by push.timestamp age).

## Non-blocking
1. Watch fallback says "Good morning. It's 9:05pm." at any hour (Moments.swift:241; MomentsWatch.swift:112, 128).
2. ClaimMemory keeps kind "stress" and STRESS_TEXT in RAM 24 h (moments.py:327-351); not exposed.
3. Watch traces: ledger last["stress"], disclaimerShown set only after stress (both cleared by Forget moments); wipe()
   leaves delivered amika-moment-<id> notifications carrying the stress text.
4. completion() runs before the stress ask is sent (HealthKitManager.swift:83, MomentsWatch.swift:68); not measured.
5. launch() starts hourly background delivery whenever Health was ever asked, even with both toggles off (:63-66).
6. Unchanged: /scheduled-tasks bedtime quirks, Watch vs PC time zone, proactive morning always the template.

Probes: test_rev4_probes.py (Bridge) and Rev4ProbeTests.swift (AmikaCore), kept in the lead's scratch space.
