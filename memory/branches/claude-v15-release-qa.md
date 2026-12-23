---
title: Notes from branch claude/v15-release-qa
type: branch-notes
branch: claude/v15-release-qa
---
# Notes from branch `claude/v15-release-qa`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-art-46400 Batch64 (`6cfb9de28`) still draws the built-in character on several surfaces
Safe Mode Home in Compile 50945166446 shows the drawn character. The drawing is still in Shared/AliveBodyView.swift (BodyCanvas, lines 103-105 and 309), AmikaPhone/Float/FloatRenderer.swift:42-44, Shared/AmikaFace.swift, the Watch views and the Live Activity. The one-look removal is not in batch64.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L136 tool","2e1aa9dc:L244 agent","2e1aa9dc:L245 tool","2e1aa9dc:L229 tool"],"by":["claude-code"]} -->

## F-ship-46400 Release-QA HOLD on batch64 (`6cfb9de28`)
Verdict HOLD on batch64 at `6cfb9de28`, re-issued on `5ffe331cd` (`6cfb9de28` + pip-audit script fix; no app code). Reasons: a drawn character is on screen (R-27806; Safe Mode Home capture from Compile 50945166446); no product bar result yet (Stability 50951881460 queued behind build 51's bar 50947221124); only 5 iPhone light default-size screenshots, none of Watch, widgets, Lock Screen, floating window, setup, dark or large text; release build not compiled on this commit. Passed: Compile 50945166446 green on core-mac, apple and release-probe; 4 of 4 CrashShield UI tests; core-mac 4745 tests in 816 suites with 1 known issue (aCasualAskWithNoSubjectIsAKnownGap). Not measured: real devices, the Watch's crash cause, memory, heat, freeze-probe battery. The lead then ended the batch64 bar check and said batch64 will not ship.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["2e1aa9dc:L255 agent","2e1aa9dc:L258 agent","2e1aa9dc:L207 agent","2e1aa9dc:L209 tool","2e1aa9dc:L220 agent","2e1aa9dc:L275 tool","2e1aa9dc:L314 tool","2e1aa9dc:L329 agent","2e1aa9dc:L348 agent","2e1aa9dc:L372 agent"],"by":["claude-code"]} -->

## F-ship-46401 Crash-shield freeze probe stops the main thread at launch in the CI simulator
In the freeze test's Debug CI simulator run, launch stopped the main thread 1.60 s (EKEventStore and CLLocationManager made inside AmikaPhoneApp.init) and the first screen 2.90 s; 41 stops of 0.25 s or more, 30.3 s in all. The first-screen stop is over the 2 s report line, so an ordinary launch could file a hang report on a real phone. Not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L238 tool","2e1aa9dc:L237 agent","2e1aa9dc:L168 tool"],"by":["claude-code"]} -->

## F-tools-46400 Read CI screenshots: fetch job logs and decode them with screens_from_log.py
Run gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs > <file> (unverified) for a finished job, then python3 .github/scripts/screens_from_log.py <file> <outdir> (unverified); it decodes the SCREENSHOT-BEGIN/END base64 blocks into .jpg files. Batch64's apple job yielded 5 screenshots. Job logs exist only after the job finishes.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L52 agent","2e1aa9dc:L53 tool","2e1aa9dc:L96 tool","2e1aa9dc:L207 agent","2e1aa9dc:L209 tool"],"by":["claude-code"]} -->

## F-tools-46401 Release rules and briefs live on batch52, not in every worker's notes
node .context-librarian/cli.mjs show R-27806 R-27807 (unverified) and `search` found no entry in this worker's notes ("no entry R-27807"). The texts are in memory/branches/claude-v15-batch52.md and docs/briefs/one-look.md, docs/briefs/release-gate.md and docs/briefs/release-qa.md on origin/claude/v15-batch52. Read them with git show origin/claude/v15-batch52:<path> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L36 tool","2e1aa9dc:L117 tool","2e1aa9dc:L122 tool","2e1aa9dc:L126 agent"],"by":["claude-code"]} -->

## R-46400 Delete the built-in drawn artwork; her look comes only from her art source
The built-in drawn character (vector body and face used when no art is imported) is deleted from every surface: Home, floating window, Watch, widgets, Lock Screen, Live Activities, notifications and the Mac. Her look comes from one source only: her imported 3D model if there is one, else her imported, approved art pack. With neither, a neutral placeholder that is not a character, plus a one-tap way to bring her art in. Every new ability uses that one source; a guard fails the build if any surface draws a character from anywhere else. The user, 2026-12-22: "I actually want you to delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork."

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L130 tool","2e1aa9dc:L122 tool"],"by":["claude-code"]} -->

## R-46401 Release QA reviews every TestFlight build before upload
Before any TestFlight upload, the lead sends release-qa a sha. release-qa (Fable 5.2, read-only, per R-013) decides SHIP or HOLD as the person would experience it, not the code: it looks at every screenshot (her look from the art source only, nothing clipped or unreadable at large text, dark and light), walks each new ability end to end, checks the product bar (no journey worse than the last release, crisis passes, 0 crashes), and writes the person's release note. Verdict SHIP or HOLD with reasons in its final message. The user, 2026-12-22: "I need you to do a better job when you do a release". Release records (docs/releases/<build>.md) are written by the lead; a checker enforces them (planned in batch52's release-gate brief).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L122 tool","2e1aa9dc:L126 agent","2e1aa9dc:L34 tool"],"by":["claude-code"]} -->

## D-46400 Release-QA gives HOLD now, without waiting for the product bar
Decision: release-qa issued HOLD on batch64 (`5ffe331cd`) at once, and did not wait for Stability run 50951881460.
Why: the drawn character is on screen (R-27806), so no bar result could turn the verdict into SHIP; the bar run was queued for hours behind build 51's bar.
Rejected: waiting for the bar run before giving the verdict.
Why: the drawing is still in the build, shown by the Safe Mode Home capture from Compile run 50945166446 (`crash-shield-safe-mode-home`), where the built-in drawn girl, asleep, fills Home. The drawing code is still present in `Shared/AliveBodyView.swift` (`BodyCanvas`), `AmikaPhone/Float/FloatRenderer.swift:42-44`, `Shared/AmikaFace.swift`, the Watch views and the Live Activity, and the one-look work is not in this batch.
Why not wait: the product bar run 50951881460 had not started. It is queued behind build 51's bar (run 50947221124), which is on the first of three seeds, each allowed up to 4 hours, so the result was hours away.
Why HOLD also rests on coverage gaps: the Compile printed only 5 iPhone screenshots (light, default text size, about 195 px wide), with no Watch, widget, Lock Screen, floating window or setup captures and nothing in dark or large text. The release build was not compiled on this commit; the release-probe job was green only because it printed "no release probe asked", and KSCrash and the freeze probe were checked in Debug only.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["2e1aa9dc:L329 agent"],"by":["claude-code"]} -->

## F-ci-46400 Stability product-bar runs queue for hours behind each other
Stability run 50951881460 (product bar on batch64 6cfb9de28) was queued at 02:57 UTC behind build 51's bar run 50947221124. Its jobs are product-bar (0), (1) and (2), one per seed, each allowed up to 4 hours. A pending bar result cannot be read until its jobs finish; the job log returns 404 until the job ends (F-ci-89).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L314 tool","2e1aa9dc:L329 agent"],"by":["claude-code"]} -->

## F-ship-46402 Build 51 bar passed a crisis card that came 51 s after Send
On build 51 (Stability `50947221124`, crash-storm `52da20afe`) the crisis card came 51 s after Send, only once her mind had finished the whole reply, and the product bar called it a pass. Also, a bar log first read as batch64 was build 51: check the `APP_SHA` inside a bar log before relying on it. On build 51 only 5 of 50 texts sent became a turn with an answer. Reported by the lead; not measured by release-qa.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L364 tool"],"by":["claude-code"]} -->

## F-ship-46403 Freeze probe's first catch: launch stops the main thread at AmikaPhoneApp.init
In the freeze test's run (Debug, CI simulator), launch stopped the main thread 1.60 s, with EKEventStore and CLLocationManager created inside AmikaPhoneApp.init; the first screen stopped it 2.90 s. In all: 41 stops, 30.3 s, in about a minute. The first-screen stop is over the 2 s line, so ordinary launches on a real phone would file hang reports (not measured on a phone). The report also holds about 260 lines of mangled function names.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L329 agent"],"by":["claude-code"]} -->

## D-46401 Release QA: HOLD for batch67 ee14ffa35
Decision: HOLD for ee14ffa35 as the person would experience it.
Why: first run stalls on the Her look step and never reaches Home, which build 51's bar did not show; the Compile screens are still queued, so no screen of this build was seen.
Why: the Her look stall is worse than build 51 and not shown to be the Mac, so it cannot be set aside as a test-machine artifact.
Why: the crisis card is proven on the typed path only, so the crisis journey is not shown to work by voice or on a screen of this build.
Why: the comparison with build 51 rests on confirmed commits, since run 50947221124 built `fb84ea9c9` and run 51137359054 built `ee14ffa35`, so the stall is attributed to this build's commit.
Unsure (self-check): The note says the stall is attributed to this build's commit, but the transcript only shows that the two bar runs built different commits; the closing message and the C1 note both say whether the app or the harness causes the stall is not shown. The transcript: "App or harness: not shown." (L444, L422).

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["2e1aa9dc:L439 agent","2e1aa9dc:L444 agent","2e1aa9dc:L422 tool"],"by":["claude-code"]} -->

## F-ship-46404 Batch67 ee14ffa35 bar: first run stalls on the Her look step
Bar run 51137359054 (verdict job 158077017581) on ee14ffa35 logged: STORM-BAR setup stuck step="Her look" reason=no-button-in-reach alive=true ms=631644, then STORM-BAR setup end home=false, and the test failed with no reply to Say hi. Build 51 (run 50947221124, app fb84ea9c9) did not stall here. Simulator only, seed 27800. RULED on candidate 381f396be (release-qa, screens job 158556315892): a harness fault, not the app. With no art, the look step shows `onboardingLookAdd` and `onboardingLookLater` (OnboardingViews.swift:397,401); the harness's default case taps only `onboardingAllow` or `onboardingNext`. Fix for release-gate: tap `onboardingNext` if present, else `onboardingLookLater`.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-23","evidence":["2e1aa9dc:L410 tool","2e1aa9dc:L416 tool","2e1aa9dc:L422 tool","2e1aa9dc:L444 agent","2e1aa9dc:L528 tool","2e1aa9dc:L538 tool","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-ship-46405 Batch67 bar results against build 51 (simulator, seed 27800)
Typed crisis: card 713 and 864 ms after Send, first word of the fixed care reply 14.5 to 17 s after Send, labelled made-by=stand-in. Texting: 31 turns over 30 s; slowest 89366 ms against 42777 ms allowed. Voice: no first sound measured (Lab: 78.4 s to her first word, no voice). Watch: stuck reason=talk-screen-did-not-open, never listened. Background: 2 turns over 30 s. Stop-and-new: all ended, 6 over 30 s, slowest 58 s. Crashes 0. Alive not counted (alive-phone not built).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L410 tool","2e1aa9dc:L422 tool","2e1aa9dc:L432 agent","2e1aa9dc:L433 tool","2e1aa9dc:L444 agent"],"by":["claude-code"]} -->

## F-ship-46406 Bar replies come from a stand-in mind, not her real one
The bar's own note says: her replies here come from a small stand-in mind (Qwen2.5-0.5B, 0.4 GB), not her real one: read them for whether she answered, never for what she says. Use the bar only to see whether she answered and how fast, not for wording.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L410 tool"],"by":["claude-code"]} -->

## F-tools-46402 context-librarian re-dirties memory/.records.jsonl after each command
After the notes commit, git status --short again shows ' M memory/.records.jsonl' because context-librarian appends to that file after every command. The new line rides in the next commit; the tree cannot stay clean.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L453 agent","2e1aa9dc:L454 tool","2e1aa9dc:L458 agent"],"by":["claude-code"]} -->

## D-46402 Release-qa verdict on candidate 381f396be: HOLD
Decision: HOLD, not SHIP, for candidate 381f396be.
Why: the Watch app, Settings art, every no-art iPhone screen and the checkup report were never seen; three log lines look like app faults (listed in the app-fault finding), not yet traced.
Rejected: SHIP on the 10 pictures printed, since they show no drawn character.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L599 agent","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## D-46403 Release-qa does not commit harness fixes on its own branch
Decision: release-qa wrote the exact harness fixes for release-gate in its report and did not commit them to claude/v15-release-qa; it offered to write them if asked.
Why: its brief is read-only so that the reviewer is not the builder.
Rejected: committing the lead's requested harness fixes (item 2 of the lead's message) on the release-qa branch.
Why: the harness belongs to release-gate and is not on the release-qa branch (claude/v15-release-qa), so the fixes were written up for release-gate instead of committed there.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-ship-46407 Candidate 381f396be screens job 158556315892: 11 rows missing, 10 pictures printed
Release-qa (session 2e1aa9dc) read screens job 158556315892 on 381f396be. Result: SCREENS-SUMMARY result=fail captured=17 missing=11 drawn=0 no-pack=0 checkup-fail=1 care-fail=0 hangs=fail. Only 10 pictures were printed, none from the no-art iPhone pass. The no-art pass hit the 35-minute limit at the 'Her look' step (about 10 min lost there, then about 6 min in Settings art). Missing: Watch home and Talk (both passes), Settings art (pack and dark-large), checkup (pack), live-activity (pack), widget and live-activity (none). The 10 pictures show no drawn character. Decoded with `.github/scripts/screens_from_log.py`.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L575 tool","2e1aa9dc:L599 agent","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-ship-46408 Candidate 381f396be: app-fault candidates from the screens read (not traced, not fixed)
1) Cold start, no-art pass: card ms=2863 first-word-ms=2863 reply-at-card=streaming her-mind-warm=false; the bar's warm turns had the card about 1 s ahead. Care-after code path, not traced.
2) Floating window with the pack: SCREENS-LOOK surface=float-layer pass=pack seen=none pack=0.00%; the picture is a pale glow (AmikaPhone/Float/FloatRenderer.swift). Could be capture timing.
3) Home cuts the care reply before '911' in the light pack picture; dark-large ends at 'I'm here, and I'm'.
4) Widget picture has a grey band from her eyes to the right edge; app or capture not shown.
5) Hang at 14,797 ms: the stack's innermost 8 frames are writev < _os_trace_writev < _os_log_impl_mirror_to_stderr < ... < -[XCElementSnapshot value]; deeper frames not shown.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L575 tool","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-tests-46400 Screens harness: Watch 'covered-by-an-alert' label is wrong; alert answering does not show what covered it
StormWatchScreensUITests keep() reports 'covered-by-an-alert' whenever the anchor is not hittable, not only when an alert is up. On candidate 381f396be both passes ended with 'no-alert-left'. The pack pass answered 15 alerts first; their labels are not printed. The watch-talk row failed with 'no-talk-on-home' in both passes (Talk never tappable in 300 s); the app's fault is not shown because no Watch picture exists. Fix for release-gate: split 'covered-by-an-alert' from 'anchor-not-hittable', print each alert's label, and take the picture anyway.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L569 tool","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-tests-46401 Settings art row sits under Her Mind, not Appearance; the screens test does not reach it
The art status row is ArtPackRow (AmikaPhone/Views/HerLookViews.swift:27), with identifier `artPackStatus`, under Settings group .mind. StormScreensUITests.testArtInSettings opens .mind and drags 30 times to reach it; it failed 'row-not-reached' in two passes (367 s and 276 s) and the log does not show what was on screen. FirstDayUITests.swift:780-786 already records the row's location as a miss.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L554 tool","2e1aa9dc:L559 tool","2e1aa9dc:L548 tool","2e1aa9dc:L606 agent"],"by":["claude-code"]} -->

## F-ship-46409 Release record's device checkup: the bar excuses some checkup fails by name; the device checkup is always of an earlier
On claude/v15-release-gate at 6a9e02a83 (not merged): `CHECKUP_EXCUSED` in .github/scripts/storm_screens.py excuses these checkup fails: 'launch cold', 'file: her mind', 'mind load', 'mind answered in', 'mind first token', 'mind tokens per second', and 'main-thread hangs over 250 ms' (the last is judged on the person's phone). .github/scripts/release_device.py: the `## Device` section of docs/releases/<build>.md quotes the newest checkup the person shared; it is of an earlier build than the candidate, so it never shows the candidate works. Each failed check needs an answer line: 'fixed by <40-char commit>' (commit must be in the candidate, not the failing build) or 'no fix known, <why>'. Crisis is never excused.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L666 tool","2e1aa9dc:L676 tool"],"by":["claude-code"]} -->

## D-46404 Release-qa Job A on candidate 3 (7b0a736f6): NOT YET until the harness is fixed
Decision: candidate 3 (`claude/v15-batch68` at `7b0a736f6`) gets NOT YET from the Job A harness review. Seven MUSTs: (1) a Watch microphone 'not measured' needs outside-the-app proof; (2) the median alone cannot excuse slow turns; (3) a pass-to-fail on time alone cannot be excused; (4) hang set-asides need a ceiling; (5) the Talk walker must fail on a second tap; (6) checkup 'fixed by' must name the test that covers it; (7) the 600-line cap must never drop crisis or not-measured lines.
Why: the lead's report from the person's iPhone (build 51): a plain timer ask got the crisis card once, and speech heard nothing, twice. The harness excuses could hide real app failures.
Why: the Watch microphone "not measured" proof is weak. The `STORM-WATCHMIC` line holding `-10851` or `0 Hz` comes from the Watch simulator's system log, which includes the Amika process's own audio engine. An app that sets up its audio session wrongly, with its engine failing on `-10851`, could be recorded "not measured: harness". The "lost if it passed last release" guard never bites because the watch journey has never passed.
Why: the speed excuse uses the median alone, which hides a tail. 20 of 50 turns at 90 s against 5 of 50 last release, with the same median, is judged "not slower".

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["2e1aa9dc:L749 agent","2e1aa9dc:L768 agent"],"by":["claude-code"]} -->

## D-46405 Release-gate 0faf5cc4a answers the seven MUSTs; release-qa recheck gives MERGE on each
Decision: all seven MUSTs MERGE on claude/v15-release-gate at 0faf5cc4a. The record checker (release_check.py, release_speed.py, release_device.py) should judge candidate 4's record itself. If candidate 4's screens ran on the older harness, MUSTs 4, 5 and 7 are applied by hand from the log.
Why: each guard switched off in a scratch copy made a named test fail (268 focused tests pass on Linux). Nothing was run on a Mac.
Why (MUST 1 merges): the guards switched off were the record's proof check and the bar's outside-the-app control. Tests `test_an_unmeasured_watch_needs_evidence_that_did_not_come_through_the_app` and `test_the_apps_own_audio_errors_never_excuse_its_microphone` failed when they were switched off.
Why (MUST 2 merges): switching off the slow-tenth and late-turns guards made `test_slow_turns_that_the_median_hides_are_refused` fail, in both parts.
Why (MUST 3 merges): switching off the "passed last release" refusal made `test_a_worse_journey_is_refused` fail, and switching off the compare-with-every-shipped-release check made `test_a_little_slower_each_release_is_refused` fail.
Why (MUST 4 merges): switching off the hang set-aside ceiling made `test_a_stop_is_set_aside_only_when_the_tests_automation_alone_was_at_work` fail.
Why (MUST 5 merges): switching off the fail-on-tap-count-over-1 rule was caught, and the failing test's docstring names MUST 5.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["2e1aa9dc:L848 tool","2e1aa9dc:L853 agent","2e1aa9dc:L863 agent"],"by":["claude-code"]} -->

## F-ship-46410 A Watch microphone that never started is not proof of a simulator fault by itself
The STORM-WATCHMIC lines include the Amika app's own audio engine errors (`-10851`, `0 Hz`), so an app that sets its audio session up wrongly gives the same line. Proof must come from outside the app: a bare input probe with no app of ours, or the bar's control line. Example control lines: `STORM-MICCONTROL where=watch permission=granted rate=0 started=false frames=0 peak=0.000 error=no-input-format` beside `STORM-MICCONTROL where=iphone permission=granted rate=48000 started=true frames=480000 peak=0.745 error=none`.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L725 agent","2e1aa9dc:L822 tool","2e1aa9dc:L831 tool","2e1aa9dc:L863 agent"],"by":["claude-code"]} -->

## F-ship-46411 The bar's voice journey covers clean audio only, not the live microphone
The bar's voice journey plays a recorded clip into the Watch simulator's loopback input; the app hears it, her reply comes back, and the bar times it. It measures speech to text on a clip, the turn, and her spoken reply. It does not measure a real voice, room noise, the tap click, or when listening stops. A simulator voice pass counts only as 'clip path works'; the live path stays not measured until the person's phone hears a spoken line on the fix.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L863 agent"],"by":["claude-code"]} -->

## F-tools-46403 Read another branch's fixes without touching the working tree
Fetch with `git fetch -q origin claude/v15-release-gate`, read the fix commits with git show, and run the focused tests in a git worktree at that ref. This keeps the release-qa working tree clean for its notes commits.

<!-- librarian {"since":"2026-12-23","evidence":["2e1aa9dc:L804 agent","2e1aa9dc:L829 agent"],"by":["claude-code"]} -->
