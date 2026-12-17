---
title: Notes from branch claude/v15-swiftui-pro
type: branch-notes
branch: claude/v15-swiftui-pro
---
# Notes from branch `claude/v15-swiftui-pro`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-swiftui-pro-3200 An @Observable stored struct re-renders its readers on every mutating call, even with no change; tick a copy and write b
Calling a mutating method on a stored struct property of an @Observable model goes through its modify accessor and notifies every view that reads it, even when the value ends up equal. The Watch's 0.5 s tick (WatchViewModel.event/screensTick: talk, replies, replay), PhoneSetup's 1 s loop (hello) and the approval card's 20 Hz tick redrew their readers on every tick this way. The fix pattern: var next = x; next.mutate(); if next != x { x = next } (TalkMachine made Equatable for it; AmikaCore QuietTickTests). The redraw saving is not measured. Report: docs/reports/swiftui-pro-audit.md.
Why: swiftui-pro audit, read in code; three timers redrew Home this way

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3200 swiftui-pro round 1: timer-driven state is written back only when it changes
Decision: the Watch and phone tick loops (WatchViewModel event and screensTick, PhoneSetup tick, ApprovalCard 20 Hz tick) run on a copy and assign the observed value only when the copy differs. TalkMachine is made Equatable to allow this; SetupHello, ReplyTracker and ReplyReplay are checked by tests (AmikaCore QuietTickTests).
Why: F-swiftui-pro-3200: an @Observable write re-renders its readers even when the value is equal, and the ticks ran twice a second to every second. The redraw saving is not measured.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L394 agent","4d16afd1:L405 agent","4d16afd1:L427 agent","4d16afd1:L429 agent","4d16afd1:L431 agent","4d16afd1:L441 agent","4d16afd1:L660 agent"],"by":["claude-code"]} -->

## D-3201 swiftui-pro round 1: mind download progress kept a tenth of a percent at a time
Decision: the app keeps a download's byte count only when progress moved at least a tenth of a percent, reached the end, or the total is unknown (MindProgressStep in AmikaCore/Sources/AmikaCore/ModelFetch.swift).
Why: the screens that read the count would otherwise redraw on every URLSession callback; the rule is written in the ModelFetch comment.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L549 agent","4d16afd1:L559 agent"],"by":["claude-code"]} -->

## D-3202 Crisis card is announced once per new reply, not on reopened history
Decision: a crisis card is announced to VoiceOver once per NEW reply, keyed by turn id, at queued priority, and never on replayed or cached history. The announcement uses only the card's fixed title.
Why: the lead's cross-session request: 'Announce only once per NEW card (keyed by the turn id, never on replayed history), at queued priority.' It also says the card's title must not be re-read whenever those screens reopen, since that may cut off her reply.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L760 tool","4d16afd1:L814 agent"],"by":["claude-code"]} -->

## F-ci-3200 Compile probe runs iPhone UI tests only
`.github/scripts/compile_probe.py` takes `probe:` names for iPhone UI tests only. The Watch's CrisisUITests and AccessibilityOrderUITests (in AmikaWatchUITests) cannot be probed from a Compile request; the lead's apple-watch job must run them. Found while adding the probe line for swiftui-pro round 1.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L787 agent","4d16afd1:L796 agent","4d16afd1:L797 agent","4d16afd1:L803 agent","4d16afd1:L820 agent"],"by":["claude-code"]} -->

## F-tools-3200 A foreground Bash call over 600 s is moved to the background
A Bash call that runs past 600 s is moved to the background and keeps running (`b0k0csczj`, output under the session's tasks folder). It reports: 'the maximum for a foreground command'. Do not start a second copy while it runs; read its output file.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L822 tool"],"by":["claude-code"]} -->

## D-3203 swiftui-pro round 1: crisis card announced once per reply at queued priority
Decision: the crisis card is announced through CrisisAnnouncer once per reply key, at queued (.low) priority. On iPhone Chat and Home the key is the ChatLine id, so a line seen in both places announces once. On the Watch, lastCare's didSet sets a new key. A card with no key is never announced. Reopening Chat, Home or the Watch screens does not repeat it.
Why: the lead's round 1 review (should-fix: the crisis card was announced again on reopened screens).

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L939 agent","4d16afd1:L960 tool"],"by":["claude-code"]} -->

## D-3204 swiftui-pro round 2: repeating timers get a 10% tolerance
Decision: Watch and iPhone repeating timers that drive no animation or voice get tolerance of 10% of their interval (PhoneModel ticker 0.05, PhoneMind idleTimer 6, PhoneAlwaysListening 0.05, Watch LabView 0.1, HealthKitManager 6, AlwaysListeningEngine 0.05). The approval ring, Live2D and LiteVoice timers stay exact. The Lab's 1 s tick now writes the observed wake value only when it changes.
Why: swiftui-pro round 2 audit: the Lab tick wrote the observed `wake` every second, and the repeating timers had no tolerance.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1006 agent","4d16afd1:L1007 agent","4d16afd1:L1017 agent"],"by":["claude-code"]} -->

## F-ci-3201 Compile 50114728557 on claude/v15-swiftui-pro at 261635cf: apple Probe failed on MindDownloadUITests
Compile 50114728557 on claude/v15-swiftui-pro at 261635c: core-mac success; apple completed failure at the Probe step (failed step: Probe, 'every named test started' also failed). Failed test: AmikaPhoneUITests.MindDownloadUITests testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit (417.786 s). Passed: 6 probe tests (including DynamicTypeUITests testKeyTextsAtAccessibilityXXXL, 499.572 s). xcodebuild reported BUILD SUCCEEDED. Audit lines show AUDIT-DT-STRADDLE on [Chat] (list moved 189 pt) at accessibilityXXXL.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1358 tool","4d16afd1:L1364 tool"],"by":["claude-code"]} -->

## F-tests-3200 swiftui-pro round 2 full gate passed on 261635cf before push
Full gate on the swiftui-pro round 2 merge: 3438 Swift tests in 634 suites passed after 129.169 seconds with 1 known issue; ALL PASSED, exit 0. Round 2 covered 15 fixes (wake-mic race, download and camera hangs, quiet polls, VoiceOver announcements and hints, AX layouts).

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1335 tool","4d16afd1:L1351 agent"],"by":["claude-code"]} -->

## F-general-3200 Contrast failures on named elements vary between runs on the same code
Replaces F-general-97201.

Voice & Listening in dark: 0, 5, 0 named contrast failures across three runs; download screen at the largest size: 2, 2, 0. Each failure placed was text behind the top bar or the Demo Mode banner when audited, because the audit scrolls the page itself. 'Keep downloaded model files' failed at 21:1 while fully in view and was not explained. Again on swiftui-pro runs 50114728557 and 50132019832 (2026-12-17): MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit failed at the largest size on named contrast flags for 'Keep downloaded model files' (measured 21.00:1) and 'Amika's mind is a 2.5 GB download.' (20.24:1). No change on that branch touched the card or the Demo Mode banner.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3205 swiftui-pro round 3: keep the hourly widget reload, reload only on a change
Decision: the complication reloads only when the calendar events' encoded bytes change (sorted keys), and the hourly timeline policy stays as the lead set it.
Why: the audit's A14 cost came from forced reloads with nothing changed. The hourly policy is the lead's spec (17.7), so it was not changed.
Rejected: removing the hourly reload policy.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1677 agent","4d16afd1:L1685 agent","4d16afd1:L1686 tool"],"by":["claude-code"]} -->

## F-ci-3202 compile_probe refuses a class name the file does not declare
A probe line naming AmikaPhoneUITests/PetUITests was refused: "probe refused: names that would run nothing: AmikaPhoneUITests/PetUITests: no XCTestCase class PetUITests in AmikaPhoneUITests (PetUITests.swift declares PhonePetUITests)". The fix was the class name `AmikaPhoneUITests/PhonePetUITests`, which the probe accepted.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L2012 tool","4d16afd1:L2017 tool","4d16afd1:L2021 agent","4d16afd1:L2027 tool"],"by":["claude-code"]} -->

## F-tests-3201 DayContextRelay must check its switch after every await
theRelayChecksItsSwitchAfterEveryAwait in AmikaCore/Tests/AmikaCoreTests/DayContextWipeTests.swift scans AmikaPhone/Services/DayContextRelay.swift. After an await in refreshCalendar, refreshWeather or refreshHome, a write to calendarLine, weatherLine, homeLine, weatherSentAt, watchHasEvents, location or a sendOrQueue( call needs a guard keeps( check first. It failed with: `calendarLine = nil` after an await, with no check. Moving the check ahead of the write fixed it, and the test passes.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1916 tool","4d16afd1:L1925 tool","4d16afd1:L1930 agent","4d16afd1:L1931 tool"],"by":["claude-code"]} -->

## F-tools-3201 update_note takes only id, title and body
Calling update_note with a `reason` key was refused: Input validation error: Unrecognized key: "reason". Only id, title and body are accepted. The update result for F-general-97201 also reported the id F-general-3200 (changed true, version 1), so check the entry after an update.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L2032 agent","4d16afd1:L2048 tool","4d16afd1:L2057 tool"],"by":["claude-code"]} -->
