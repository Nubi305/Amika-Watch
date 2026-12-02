# Review: claude/v15-heart at 4bd540c

Independent review by the lead's reviewer (read-only; tests re-run at that commit and in a trial merge with
claude/v15-alerts). Probes: `v15-heart-probes.py.txt` next to this file (pytest; copy into amika-watch-bridge/tests/).
Re-ran: heart alone Bridge 750 passed, AmikaCore 478; heart + alerts (3 append-only conflicts resolved by keeping both
sides) Bridge 815, AmikaCore 493. CI 46870275861: the 4 MomentsUITests pass with their audits.

**Verdict:** fix before merge.

## Blocking
1. **Her voice is never used in the morning brief.** `bridge/moments.py` `_in_her_voice` reads `getattr(reply, "text", "")`,
   but the real `inject` (alerts branch `openamika_live.py:274`, and the mock) returns a plain `str`; the tests pass only
   because their fake returns an object with `.text`. Live: the Bridge waits up to 10 s, throws her reply away, sends the
   template - and OpenAmika's history records a greeting the user never saw. Fix: accept `str`; make the fake return `str`.
2. **A slow morning brief spends cap slots and shows nothing.** `claim()` takes the cap slot before building the brief
   (digest up to 5 s, then inject up to 10 s); the iPhone's BridgeClient gives up at 10 s (`BridgeClient.swift:80`). Probe:
   claim took 10.02 s. The relay reports "unreachable", the Watch shows nothing, and the next foreground claims again under a
   new id - one morning can spend the day's whole cap (2), blocking stress check-ins and proactive alerts. Fix: answer with
   the template right after claiming (voice it after, or keep the Bridge's total well under 10 s), and give claimMoment a
   timeout below the Watch's 30 s.
3. **Bedtime registers only if `bridge.scheduler` loads before `bridge.moments`, untested.** With moments first, all 815
   tests pass yet `/scheduled-tasks` lists no `builtin-heart-bedtime`. Fix: register lazily, or a test that the built-in is
   listed whenever the scheduler is present, in either order.
4. **The wind-down can arrive late, inside quiet hours, as a sounding notification** (heart + alerts). With the default
   `app` channel the iPhone posts alerts only when it next fetches; AlertsFetcher/AlertsCursor have no staleness or
   quiet-hours check and the alert is `quiet_exempt=True`, so a fetch at 01:40 posts "Quiet hours are starting..." as notify.
   Fix: an expiry on the alert; the poster drops or downgrades a quiet_exempt alert past its window.

## Decided by the lead
- Stress claims must not leave health-derived records with Health Context off: today every claim is logged
  ("moment claim mode=stress", "proactive claim mode=moment_stress") and stored in `proactive_claims` (kind=moment_stress)
  for 7 days, i.e. "heart rate high while still at T". Use a neutral kind (e.g. `moment`) in the log and the table;
  `MomentBlock.healthOff` is defined but unused.

## Non-blocking
- One claim id can be counted twice (two concurrent claims with the same id; the answer is recorded after the await;
  probe: 2 slots). Record the id before awaiting.
- Post-workout suppression often fails: `workoutSaved` ignores a workout that ended more than 15 min ago, but the window
  is 30 min and delivery is hourly. Always set `lastWorkoutEnded`.
- Opening Morning never shows sleep: `BridgeClient.morningBrief()` sends no `sleep_minutes`.
- Watch Delete All: the stress/morning ledger and the disclaimer flag (Watch UserDefaults) have no wipe hook.
- `BreathingRunner.finish` invalidates the runtime session only when `state == .running`; call `invalidate()` always.
- HealthKit: observer queries start from the home view's `.task`, not at launch, and `completion()` is called before the
  work runs (background delivery may not work; not measured); with both toggles off at launch, turning one on does
  nothing until relaunch.
- /scheduled-tasks: bedtime "Run now" always returns nothing_to_send; a spent cap shows nothing_to_send, not capped; a
  user's cron edit is accepted then ignored (cron_from wins).
- `amika://moment/bedtime` is handled nowhere; a refused morning claim is asked again on every foreground; Watch device
  time zone vs the PC's gives cap_reached when travelling.

## Companion Mode (agreed with the voice piece in 1cacd2a)
Key on app-owned state (companion vs exercise vs none) set by whoever starts the session; for saved workouts exclude the
app's own (HKSource.default() or a metadata marker); Companion Mode should discard its workout rather than save it. During
the session the workout energy model may push active energy over 25 kcal / 10 min and suppress check-ins (unchecked).

## Checked and fine
Bridge Delete All clears claim memory and proactive_claims; claims and the bedtime alert count once each in the real hub
(a third claim gets cap_reached); the bedtime alert is not lowered by quiet hours; spring-forward 02:30 skipped, fall-back
01:30 fires once; stress text and footer make no diagnosis claim; health values never appear in the log.

## Unchecked
Device behaviour (haptics, runtime limits, background delivery, battery), free-Apple-ID signing of HealthKit
entitlements, the stress thresholds on real data, OpenAmika inject latency, whether the Ultra PetUITests timeout is flaky.
