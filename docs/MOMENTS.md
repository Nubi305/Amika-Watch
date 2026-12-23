# Heart & rituals: moments

Three moments, each with its own toggle (Settings > Moments on the iPhone, default on): the **morning greeting**,
the **heart check-in** (stress check-in) with one minute of wrist-guided breathing, and the **bedtime wind-down**.
Contract: docs/V15_DESIGN.md sections 5, 6 and 8; spec 4.8, 17.8, 18.2, 18.4; steal list #15 and #22.

None of them is medical advice. The heart check-in says what Amika noticed and offers breathing. It never names a
condition or says "stress". The spec 16.15 disclaimer is shown once, before the first check-in.

## Who decides what

| Piece | Where | What it does |
|---|---|---|
| Rules | `AmikaCore/Sources/AmikaCore/Moments.swift` | Stress rule, local gate (toggle, quiet hours, workout, cooldown), breathing pattern, wire payloads, relay rule. Tested on Linux. |
| Watch | `AmikaWatch/Services/MomentsWatch.swift`, `HealthKitManager.swift`, `Views/BreathingView.swift`, `Views/MorningView.swift` | Notices, asks, and shows only an allowed moment. |
| iPhone | `AmikaPhone/Interaction/HeartRelay.swift` | Relays `moment_request` to the Bridge and `moment_push` back (never a stress check-in with Health Context off). Forwards `health_update` to `/health-context` only with Health Context on. |
| Bridge | `amika-watch-bridge/bridge/moments.py` | `POST /moments/claim`, `GET /moments/morning`. The bedtime built-in task is still listed but sends nothing (D-62). |
| Bedtime | AmikaCore `BedtimeSchedule`; `MomentsWatch.planBedtime` (Watch), `BedtimePhone` in `HeartRelay.swift` (iPhone) | The device's own nightly local notification at the start of quiet hours (D-62). |
| Count, quiet hours, Focus | `bridge/scheduler.py` `claim_proactive` and `bridge/alerts.py` (alerts piece) | The **only** proactive count: 2 a local day. A stress check-in with Health Context off takes no slot: it has its own limit on the Watch (D-49). The bedtime wind-down takes no slot either (D-62). At most 3 moments a day in all. |
| Timer | none of its own | Moments has no timer, cron or background loop: the bedtime notice is a system notification (repeating on the iPhone, one night at a time on the Watch). |

### The count

`ctx.state["scheduler"].claim_proactive(now, "moment", quiet_exempt=...)` (docs/V15_DESIGN.md section 6a) is
the one counter, shared with proactive alerts: 2 a local day in the Bridge's TIMEZONE. It also says no in quiet hours
(unless `quiet_exempt`, bedtime only) and in Focus. A refusal comes back as `cap_reached` (the scheduler does not
say which). Without the scheduler the answer is `no_scheduler`: a missed moment is better than a second count.

**Stress check-in with Health Context off (D-49).** It never reaches the Bridge. The Watch shows the fixed message
itself (AmikaCore `MomentPolicy.watchOnly`), at most once a local day (the Watch's own limit; the 3-hour cooldown still
applies across midnight, so one at 23:30 and the next not before 02:30), and it takes none of the 2 shared slots. The iPhone relays nothing for it (`MomentRelay.answer` answers
`watch_only` without asking, or `off` when the heart check-in is switched off on the iPhone; a Watch whose settings
are behind and asked anyway then shows its own check-in for `watch_only`, and neither answer blocks the day), and a claim that reaches the Bridge anyway (an old Watch) is refused `off` before anything is
claimed, remembered or logged. It comes on top of the 2 shared slots, and the
iPhone's Settings footer says so (AmikaCore `MomentText.limitFooter`). If Health Context goes off while a claimed
stress ask is still out, the Watch shows its own check-in and the ask's answer, when it comes, is recorded but not
shown on top (`MomentPolicy.handling`: the ask is marked as answered by the Watch, `MomentAskIds.markShownByWatch`,
so a clock step in between changes nothing; review r5 B5). A Watch clock set back does not
open the day's limit again: a ledger record up to a day ahead of the clock still counts (`MomentLedger.sameDay`; one
further ahead is taken as a wrong clock when it was written, and ignored). A ledger record is never replaced by an
earlier time. So with Health Context off the PC learns nothing of it: no row, no count, no slot, no
skipped bedtime or capped alert by elimination. With Health Context on, it is claimed like any moment, as below.

**Stress check-in with Health Context on and no Bridge (D-54).** When the claim comes back `unreachable` (the PC
asleep or off), or nothing answers within the Watch's 30 s wait, the Watch shows the same fixed check-in itself
(`MomentPolicy.watchFallback`) under its own rules as they are at that moment: the toggle, quiet hours, a workout, not
refused today, and at most one a local day whoever showed the first. The ask keeps its id; if the Bridge's answer
arrives after all, it is recorded and not shown on top (`MomentPolicy.handling`, the B5 rule), though the Bridge may
have counted a slot for it. A refusal (`cap_reached`) never falls back. Other moments still fail closed.

Every claimed moment, whatever its kind, is claimed as `moment` with `private=True`: the hub writes no log line for
it, and its `proactive_claims` row holds the local day (created_at is the day's real start, 00:00 local on its first
pass, even in a repeated fall-back hour), never the time. `/moments/claim` is left out of the request log
(`bridge/app.py` UNLOGGED_PATHS), and the claim writes no line of its own. A morning claim reads only the cached
digest (`cached()`: no mail fetch, no triage), so it takes no longer than a stress claim. On the Watch, a stress
check-in the Bridge refused is not asked again that local day (no 5-minute cadence). So no single record of a claimed
stress check-in, by content, time of day, cadence or duration, tells it apart from a morning greeting (tested by
comparing every table and log line after a 07:30 morning claim and a 14:03 stress claim, with a slow mail refresh).
What still holds with Health Context on: the number of `proactive_claims` rows on a day, and the shared cap itself (a
skipped bedtime or a capped alert next to 2 moment rows), can show that a stress check-in was claimed that day. The
user chose to share health context then.

The claim memory below (`moment_claims`) reports no count anywhere: 0 in the nightly purge line, the Delete All line
and its response, and `/debug` store_counts (its entries are still purged after 24 h and wiped by Delete All).

A resent claim id (the Watch lost the answer) gets the same answer from a RAM memory kept for 24 h (an allowed
morning gets its brief built again for the time of the resend, from the cached digest and with no log line, so it
never says an old time). It is not counted
again, even when the two copies arrive together: the id is taken before anything is awaited. Delete All clears that
memory.

The (now silent) bedtime task is registered with the scheduler from `ctx.state["after_features"]` (bridge.app runs
these once every feature has loaded), so `bridge.moments` may load before or after `bridge.scheduler`.

Time: the Bridge counts and answers in its own TIMEZONE. A Watch in another time zone (travelling) still decides
"morning" by its own clock, and the Bridge may then answer `cap_reached` or skip a day. Not fixed in v1.5.

## The moments

**Heart check-in.** The Watch checks every 5 minutes at most, and never in Low Power. Heart rate must be at least 100 bpm across
10 minutes, with at least 3 samples that cover the window. Steps must be at most 60, active energy at most 25 kcal,
with no workout and not within 30 minutes after one. Then the local gate applies: toggle, quiet hours, a 3-hour
cooldown (Health Context on) or once a local day (Health Context off). Then, with Health Context on, one
`moment_request` goes out; with it off, the Watch shows the check-in itself and nothing goes out (D-49).

The text is fixed, never generated: "Your heart rate has been high for a while and you've been still. Want to breathe
with me for a minute?" Heart rate values never leave the Watch for this. Only "a moment, please" does.

**Morning greeting.** On the first wrist raise in the 4 hours after quiet hours end (05:00 with quiet hours off), the
Watch claims `morning`. The Bridge builds the brief from these parts:
- the time
- last night's sleep (only with Health Context on)
- how many messages need a reply, and the first one
- the first approval

The claim answers at once with the Bridge's template (the digest only, at most 3 s): the slot is spent when it is
claimed, so the answer must not wait on her voice. Opening Morning from the home row asks `GET /moments/morning`
instead, with last night's sleep: on demand, not proactive and not counted, and in Amika's own voice when the live
OpenAmika can `inject` (a `str` reply; at most 6 s, so digest and voice stay under the iPhone's 15 s
`BridgeClient.momentTimeout`, itself under the Watch's 30 s `MomentPolicy.watchWait`). With no Bridge, the Watch says
the time alone. A refused morning is recorded in the Watch's ledger, so it is not asked again on every foreground
(an unreachable one may be). Outside the morning window (the 4 hours after quiet hours end), the opened brief starts
"Hi." and her note asks for a brief "fitting the time of day", never a good morning.

An ask that got no answer (the moment_push was lost, the wrist went down) keeps its id: the next ask of that kind
within its window (morning: the morning window; stress: 30 min) resends it, and the Bridge answers from its memory
without counting again (AmikaCore `MomentAskIds`, saved on the Watch so the ids survive a relaunch of the app; the
Watch's wipe removes them). An old copy of a morning answer (the answer to a request made more than 10 minutes ago: the iPhone sends
back the Watch's own request time in `moment_push.timestamp`, so only the Watch's clock is read)
that turns up while a resend waits is not shown and not taken as the answer: the Watch keeps waiting for the fresh
one (`MomentPolicy.staleAnswer`). A push that arrives after the Watch's 30 s wait is recorded
however late (an answer or a refusal, so the Watch does not ask again under a new id), but shown only in time: a
morning greeting at most 10 minutes after its ask (its text says the time it was claimed), a stress check-in within
30 minutes (`MomentPolicy.handling`). With no Bridge, the Watch's own fallback says good
morning only in the morning window ("Hi. It's 9:05pm." otherwise).

**Bedtime wind-down (D-62).** The device's own local notification, so it comes with the PC asleep or off. One
sender, never both: the Watch when its app is installed, the iPhone only when WCSession reports
no paired Watch with the app (AmikaCore `BedtimeSchedule.sends`). On the iPhone it is one repeating calendar
notification, on the Watch one for a single night, and only a night the iPhone's proactive gate passed (`WindDownWord`,
sent by transferUserInfo): in a care episode, a snooze or a Focus, or with no word, the Watch stays quiet. It is
(`amika-moment-bedtime`) at the hour and minute quiet hours start: "Quiet hours are starting. Want to breathe with me
for a minute before bed?", with the link `amika://moment/bedtime` in `userInfo["deep_link"]` and no category. On the
Watch a tap opens her line and Breathe (`onOpenURL` and the notification delegate in `HourlyScheduler.swift`); on the
iPhone, Amika's tab (the alerts piece's `DeepLink`).

It is planned again whenever it could have changed (AmikaCore `BedtimeSchedule.plan`): on the Watch at launch (once
the user's settings have arrived), on every settings sync and when the app comes to the front; on the iPhone on every
settings save, when WCSession activates and when the Watch's state changes (paired, app installed or removed). A
re-plan removes and adds by name (`BedtimeNotice.allIdentifiers`), never by listing first. Nothing is pending when the
bedtime switch is off, quiet hours are off or empty, or (iPhone) a Watch app appears.

One sender has a cost: with the Watch app installed but the Watch off or not worn, there is no wind-down that night
(the iPhone does not stand in).

No second wind-down the same evening: each device remembers the time it planned and when a notice last fired
(`BedtimeMemory`, key `amika.moments.bedtime`). When quiet hours are moved later after tonight's notice fired and the
new time is within 12 hours of it, tonight is left out: six weekly requests (`amika-moment-bedtime-w1`...`-w7`, all
weekdays but tonight's) stand in for the nightly one until a re-plan on a later day puts it back. If the app does not
run again, that one weekday stays without a wind-down. "Fired" is worked out from the clock (the planned time passed
while the request was pending); the app is not told when the system delivers it.

Delete All removes it and plans it again at once under the defaults (bedtime on, quiet hours 23:00), as the last step
of each wipe (`BedtimePhone.planAfterDeleteAll`, `MomentsWatch.planBedtimeAfterDeleteAll`): Delete All is a fresh
start, not "off". The Watch's `MomentsWatch.wipe()` (Forget moments too) removes the bedtime requests by name without
waiting and plans them again under the settings as they are; its listed removal of the other `amika-moment-*`
requests leaves them out, so a settings sync landing meanwhile cannot lose the new plan.
What a wipe does to tonight: Forget moments keeps `BedtimeMemory`, so a notice that already fired tonight is still
known and no second one comes. Delete All clears it (and on the Watch resets the settings in memory to the defaults
before planning), so after a Delete All late in the evening the default 23:00 notice can come even though one fired
earlier that night. The iPhone, when it is the sender, also re-plans each time the app comes to the front.

Deploy the Bridge and the apps together: a new Bridge with old apps gives no wind-down at all (the Bridge no longer
sends, the old apps do not plan); an old Bridge with new apps gives two.

It takes no slot of the Bridge's shared count and is never sent late: nothing on the Bridge sends it. The Bridge's
built-in task `builtin-heart-bedtime` stays registered, so `/scheduled-tasks` still lists it and "Run now" still
answers `nothing_to_send` for apps that show it, but `bedtime_winddown` always returns None: no claim, no Alert, no
log line. `POST /moments/claim` with `bedtime` still answers `not_now`.

**The day's total.** At most 3 moments a local day: the Bridge's 2 shared slots (morning greeting, a claimed heart
check-in; shared with her other proactive alerts) and the device's bedtime. A heart check-in the Watch shows by itself
(Health Context off, or the Bridge unreachable) is the day's check-in: none is claimed from the Bridge later that
local day (`MomentLedger.recordWatchOwn`), so the count is morning, one check-in from the Watch, bedtime.

## Breathing

One minute: breathe in for 4 s and out for 6 s, 6 breaths. There is a haptic at each phase start (`directionUp` for in,
`directionDown` for out) and `success` at the end.
- The ring grows on the in-breath and shrinks on the out-breath.
- Under Reduce Motion the ring stays still, and the words and haptics guide.
- No voice, so it works with Voice off.
- With the global Haptics switch off, the words alone guide.

A `WKExtendedRuntimeSession` keeps it running with the wrist down. Its type is `mindfulness` (in WKBackgroundModes).
It is invalidated when the session ends, whatever its state.
In UI tests (`-AmikaUITest`) the pattern is 1 s in and 2 s out over 6 s, and no runtime session is started.

## HealthKit (spec 17.8)

Read only. Exactly these types: heart rate, step count, active energy, workouts, sleep analysis. Nothing is written.
Authorization is asked once, never again. HealthKit hides denial: a denied type returns no samples, so it looks like
no data, and nothing crashes. Observer queries on heart rate and workouts use background delivery `.hourly`; each
calls HealthKit's completion once its work is done. They are set up at app launch (`AmikaWatchApp.init`, no prompt)
when Health was asked on an earlier run and a Health toggle is on. The one Health prompt waits until the user's settings have arrived from the
iPhone and a Health toggle is on; turning one on later (a settings sync) starts it without a relaunch. A saved workout always moves the 30-minute block, however late delivery saw it;
only one that ended in the last 15 minutes is sent to the iPhone.

Delete All on the Watch: `MomentsWatch.wipe()` clears the ledger, the disclaimer flag and any ask still out (the saved ask ids too), and
removes the Watch's delivered and pending `amika-moment-*` notifications. The Watch's app-wide Delete All
(`WatchViewModel.wipeThisWatch`) calls it (tested), and Morning > "Forget moments" (after a confirmation) still does.
The moment notification is listed in AmikaCore `DeleteAll.knownStoringCalls`.

`health_update` goes to the iPhone, per `HealthSamplingPolicy`, only with Health Context on. The iPhone sends it on to
`/health-context`. There is no public API for another app's running workout, so `workoutActive` stays false. The stress
rule relies on steps, energy and the 30 minutes after a saved workout instead.

Companion Mode (voice at :00) runs Amika's own HKWorkoutSession only to keep the Watch awake. It is not exercise
(AmikaCore `ExerciseSignal`, tested): `HealthKitManager.companionActive` (set by the voice piece to
`{ CompanionMode.shared.isActive }`, wired at the merge with voice) keeps it from counting as a workout, and a workout saved by Amika herself is
ignored for the 30-minute block (Companion Mode saves none today).

## Wire

- Watch to iPhone, `moment_request`: `{id, kind: morning|stress|bedtime, timestamp, sleep_minutes?, on_demand}`.
- iPhone to Watch, `moment_push`: `{id, kind, allowed, reason, text, timestamp}`.
- Bridge: `POST /moments/claim {id, kind, sleep_minutes?}` returns `{id, kind, allowed, reason, text, status}`.
  `status` (intel-waits): on a morning claim `voiced` (her greeting, rendered ahead) or `template`; `""` otherwise.
  Her greeting is rendered ahead: in the 20 minutes before quiet hours end (`AHEAD_LEAD`; or later in the morning
  window for a Bridge started late) the Bridge asks her for it once, text only and silent, with up to 120 s
  (`AHEAD_TIMEOUT_S`), and holds it in RAM with the claims (Delete All clears it). The claim plays it at once, so on
  a slow Intel brain (a reply takes 7-18 s there) the 07:00 claim is her words, not the template. It does not say
  the clock time, and last night's sleep (the Watch's, sent with the claim) is not in it.
  `GET /moments/morning?sleep_minutes=` returns `{text, time, sleep_minutes, needs_reply_count, first_item,
  first_approval, voiced}`.
- Fixtures: `AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/moment_claim_request.json`, `moment_claim_response.json` and
  `morning_brief.json`.

Reasons: `off`, `quiet_hours`, `focus`, `not_now`, `cooldown`, `cap_reached`, `unreachable`,
`no_scheduler`, `watch_only` (from the iPhone only).

## Not measured

- Device behaviour of everything on the Watch and iPhone: haptic feel, the runtime session, background delivery, and
  battery cost.
- Whether a free Apple ID can sign the HealthKit entitlements. CI builds unsigned.
- The stress rule's thresholds against real heart-rate data.
- Whether encrypted traffic size could tell a claimed stress answer (fixed text) from a morning brief.
- How fresh the morning brief is right after a Bridge restart (it reads only the last digest refresh).
- The review r5 fixes on a device: two check-ins after a Health Context switch, ask ids across a real relaunch, the
  iPhone's queue delivering an old morning answer, a Watch clock set back. Tested as AmikaCore rules only.
- The Watch's wind-down on a device: how soon the iPhone's word reaches it, and how many nights get one.
- The bedtime notice on a device: that the repeating calendar notification fires each night, what it does on the two
  DST nights (a start inside the missing hour, a repeated hour), whether one missed while the device was off is
  dropped, and that `isWatchAppInstalled` flips the sender cleanly. AmikaCore tests cover the plan, not the system. Also not
  measured: the six weekly requests of a left-out night, and the order of remove-then-add by name in the system.
- Nothing calls `disableBackgroundDelivery` when both Health toggles go off; its device effect is not measured.
