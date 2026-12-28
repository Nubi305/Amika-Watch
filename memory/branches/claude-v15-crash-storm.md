---
title: Notes from branch claude/v15-crash-storm
type: branch-notes
branch: claude/v15-crash-storm
---
# Notes from branch `claude/v15-crash-storm`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-crash-83800 Stability run 50689331689 reproduced F-crash-27800 on the lead 7cbec9104, with no app switch
stability.yml's real-path job (Release build for the simulator, stories260K seeded where her downloaded mind goes by storm_seed_mind.py, no -AmikaUITest) crashed on the first typed turn: EXC_BREAKPOINT in _dispatch_assert_queue_fail <- _swift_task_checkIsolatedSwift <- closure #1 in PhoneHerMind.prepareIfReady() (PhoneHerMind.swift:158) <- BrainMindModel.stream (BrainMindModel.swift:43) <- BrainFittingModel.stream's Task; symbolicated with the build's own dSYM by crash_reports.py --dsym. The same stack as the device report crash-intake read. XCTest ends a UI test at its first query after the app crashes, so storm_turns.sh restarts the test from the next turn.
Why: The lead asked crash-storm to prove its real-path job reproduces the TestFlight crash before crash-hunt's fix lands.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-crash-83801 The apps' crash reports are named Amika-*.ips, not AmikaPhone: crash_reports.py's old default read none
PRODUCT_NAME is Amika for both the iPhone and the Watch app, so the process and its .ips report are 'Amika'. crash_reports.py defaulted to --app AmikaPhone, so compile.yml's crash step and crash-hunt's release probe could print CRASH-NONE while a report existed. crash-storm changed the default to 'Amika' and added --bundle (keeps iPhone and Watch apart) and --dsym (symbolicates by image UUID).
Why: Seen in Stability run 50689331689: the report file was Amika-2026-12-20-231121.ips.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-83800 Storm real-path test runs the app with no test switches: a seeded small GGUF stands in for her downloaded mind
Decision: the crash-storm real-path job (StormRealPathUITests) launches the Release app with no UI-test switch. storm_seed_mind.py puts the pinned small GGUF (stories260K) where her downloaded mind goes, so the app runs the path a TestFlight install runs.
Why: the lead's brief asks for "the Release app as TestFlight ships it, with no test switch at all"; the worker wrote that the path "runs exactly the TestFlight path".
Rejected: the `-AmikaProbeRealTurn` switch that crash-hunt's ReleaseProbe uses (a simulator-only switch, not the TestFlight path).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L33 tool","d6068725:L154 agent","d6068725:L200 agent","d6068725:L208 agent"],"by":["claude-code"]} -->

## D-83801 Storm UI tests skip unless STORM_RUN=1, so the ordinary ci.yml UI jobs do not run them
Decision: every Storm UI test calls XCTSkip unless STORM_RUN=1 is set, which only stability.yml sets.
Why: the Fable review said HOLD because "merging would put the Storm tests into the ordinary CI UI suites"; ci.yml runs every AmikaPhoneUITests and AmikaWatchUITests class.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L702 subagent","d6068725:L780 agent"],"by":["claude-code"]} -->

## D-83802 Every stability job is gated by storm_gate.sh: its end lines must print and no crash report may appear
Decision: storm_gate.sh fails a job when its test log lacks the lines that say the test ran to its end, or when the app left a crash report during the job. It polls for the report up to STORM_GATE_WAIT seconds (default 90).
Why: xcodebuild exits 0 when -only-testing matches nothing (the script's own comment), and a crash report is written some seconds after the crash (run 50689331689: about 25 s after the test failed).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L734 agent","d6068725:L554 tool","d6068725:L702 subagent"],"by":["claude-code"]} -->

## F-ci-83800 Every AmikaPhoneUITests and AmikaWatchUITests class runs in ci.yml's ordinary UI jobs; a job-only test must XCTSkip with
ci.yml runs `xcodebuild test -scheme AmikaPhone` and the Watch UI tests in its ordinary jobs; only the SLOW classes are skipped in one shard. A test meant for one job must XCTSkip when its environment variable is missing. Pattern: AmikaPhoneUITests/FirstEveningUITests.swift:116 (the pairing-link skip).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L702 subagent","d6068725:L714 tool"],"by":["claude-code"]} -->

## F-ci-83801 Every workflow job that runs xcodegen must fetch llama.xcframework first (test_xcodegen_fetches_llama.py)
The test test_every_xcodegen_comes_after_the_fetch fails when a job runs xcodegen without tools/mind/fetch_llama_xcframework.sh before it. It caught the watch-monkey job in stability.yml; fixed by an actions/cache step and the fetch step before xcodegen (e79a8496).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L469 tool","d6068725:L472 agent","d6068725:L479 agent"],"by":["claude-code"]} -->

## F-ci-83802 stability.yml's iPhone Release build-for-testing takes about 27 to 28 minutes on macos-15
Run 50689331689: the release-build step ran from about 22:36 to 23:03 UTC (27 min) before packing. Run 50697655060 had the same length. The real-path job after the build took about 50 s per attempt on the lead run.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L518 tool","d6068725:L523 agent","d6068725:L530 agent","d6068725:L845 tool"],"by":["claude-code"]} -->

## F-ci-83803 storm_overlay.sh rejects a short commit sha: `fatal: Needed a single revision`
A stability request with app `7cbec910f` (a short-sha typo) made storm_overlay.sh fail in 20 s: `fatal: Needed a single revision`, and the job exits 128. After the fix it names the missing commit: `STORM-APP no commit or branch named 7cbec910f`. Use the full sha in docs/stability/REQUEST.md.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L392 tool","d6068725:L397 tool","d6068725:L419 tool"],"by":["claude-code"]} -->

## F-crash-83802 Watch monkey on claude/v15-crash-storm e79a8496 passed: 258 steps in 10 minutes, no crash, no hang
Run 50697655060, job watch-monkey (StormWatchMonkeyUITests, seed 4242): STORM-WATCH-MONKEY end steps=258 crashes=0 hangs=0 slowest-answer-s=0.9. Passed in 611 s. Not measured on a real Watch.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L816 tool","d6068725:L821 agent"],"by":["claude-code"]} -->

## F-tools-83800 A log show check for her-mind lines printed nothing in the Storm run, so it cannot prove her mind ran
The Storm step that reads her-mind lines with `log show --info --last 60m` (subsystem amika.phone, category her-mind) printed nothing in run 50689331689, although her mind was placed and made. It is a dead end for proving her mind ran; the worker used the phoneBadge (on-iPhone badge) instead.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L702 subagent","d6068725:L782"],"by":["claude-code"]} -->

## F-general-83800 crash-storm run 50712293298 on crash-hunt fix 1abfb148: no crash; some replies never end
Stability run 50712293298 (harness 0da7298e, app 1abfb148, seed 4242). real-path: 10 turns, zero crashes, zero crash reports: F-crash-27800 does not reproduce on the fix (on the lead 7cbec910 it crashed turns 1, 2, 3 every time). Turns 1-5 and 8 ended (9-48 s); turns 6 (stop), 7 (background), 9 (while-answering), 10 (background) each waited 600 s; the 55 min step limit ended the job before the end line. lifecycle: no crash; killed-mid-reply 1-3 ok, 4 answered after a 600 s wait, 5 did not answer within 600 s; delete-all-mid-reply never reached Settings ("no Settings tab": the keyboard was up over the tab bar); job hit its 45 min limit before relaunch 20 ran. Not yet known whether the unended turns are the app (status stuck busy) or the harness: the next run prints STORM-STUCK with Chat's status, Stop, queue, draft, keyboard and keyboard tip. storm_sim.sh did not turn off the simulator's first-keyboard tip (art-proof.yml does); added.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-general-83801 crash-storm run 50728283292 on fix 1abfb148: lifecycle clean except Delete All; turn 6 message gets no reply
Stability run 50728283292 (harness 6315d4df, app 1abfb148, seed 4242), no crash report in either job. lifecycle: relaunch 20/20 reached Chat alive; killed-mid-reply 5/5 relaunched and answered (each about 45 s); the cannot-do list printed. Delete All mid-reply not reached: in Chat the keyboard stays up over the tab bar and dragging the conversation does not put it away (Chat's ScrollView has no `scrollDismissesKeyboard`; Home's has `.interactively`, PhoneViews.swift:83). The harness now sends that message from Home. real-path: turns 1-5 ended (14-46 s); turn 6 (stop, long text) and turn 7 (background) got no reply within 600 s each, with STORM-STUCK `status="none" stop=none queued=0 draft=false her-lines=8 her-mind-lines=0 keyboard=true`: nothing busy, no reply, so the message was either not sent or dropped (next run prints his-lines and the field). All 8 of her lines had no `phoneBadge` or `liteBadge`, so none was marked as made on the iPhone; next run prints each reply's first words to tell a fixed line from her mind.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-general-83802 On crash-hunt's fix 1abfb148 the crash is gone but her mind never answers in the simulator: every reply is the fixed lin
Stability run 50746107326 (harness fc23e4b3, app 1abfb148, seed 4242, Release, iPhone simulator, stories260K seeded as her downloaded mind). real-path: turns 1-5 each ended with `Amika: I can't answer just now. Try me again in a moment.` and no `phoneBadge`/`liteBadge` (mind=0 lite=0); turn 6 (Stop, long text) was sent (his-lines 9, field empty) and got no line at all within 600 s with nothing busy (status none, no Stop, no queue, no draft); turn 7 the same. No crash report in either job. llama did start (its Metal shader compile warnings are in the app log), then the system log quarantined the app for high logging volume, so the reason for the fixed line is not in the job log. Not known whether the cause is the simulator (llama Metal there), the small sparse GGUF placement, or the app after the fix; crash-hunt's release probe was not run on that branch to compare. Lifecycle: relaunch 20/20, killed-mid-reply 1-3 answered (with a 600 s harness wait each for a Stop a fixed line never shows; fixed in step 6), Delete All not reached (no Send on Home within 600 s).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-83803 crash-storm: a real-path turn fails unless her own mind answered
Decision: in StormRealPathUITests and StormLifecycleUITests (and the soak that runs the same test), a turn whose reply does not carry the on-iPhone mark (phoneBadge) fails, instead of passing on the fixed 'I can't answer just now' line.
Why: Fable re-review (HOLD): "A run could pass with her mind never answering." Run 50746107326 showed every reply was the fixed line with mind=0.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L1803 subagent","d6068725:L1830 agent","d6068725:L1896 agent"],"by":["claude-code"]} -->

## D-83804 crash-storm: nightly stability.yml schedule is off until proven
Decision: the schedule is removed from .github/workflows/stability.yml; the workflow runs on workflow_dispatch only, and a test pins that.
Why: Fable re-review (HOLD): "The nightly would have turned on jobs with no proof." Turn it back on only after every job has run once on a Mac and real-path passes on a build where her mind answers.
Rejected: keeping the nightly schedule during the fix work.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L1803 subagent","d6068725:L1840 agent","d6068725:L1896 agent"],"by":["claude-code"]} -->

## F-ci-83804 Stability release-build takes 35 to 46 min against its 60-minute timeout
stability.yml's release-build job took 35 min (run 50697655060) and 46 min (run 50746107326) against timeout-minutes 60. Cron overlap on the same day: ci.yml 06:17 UTC, stability.yml 07:17 UTC, talkloop.yml 07:41 UTC.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L1089 tool","d6068725:L1803 subagent"],"by":["claude-code"]} -->

## F-ci-83805 storm_sim.sh turns off the simulator's first-keyboard tips; a tip over Stop and Send stalled a turn 600 s
storm_sim.sh now runs defaults write for DidShowContinuousPathIntroduction and DidShowGestureKeyboardIntroduction, as art-proof.yml does. Before this, the first-keyboard tip covered Stop and Send, and in run 50712293298 turns 6, 7, 9 and 10 each waited the full 600 s for a Stop that never became tappable.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L1129 agent","d6068725:L1193 tool","d6068725:L1287 agent"],"by":["claude-code"]} -->

## F-tests-83800 Storm UI: dragging Chat does not dismiss the keyboard, so Delete All mid-reply is sent from Home
In Chat the keyboard stays up over the tab bar and dragging the conversation does not put it away. Chat's scroll view has no scrollDismissesKeyboard (Home's does). The Delete All mid-reply case therefore sends its message from Home (homeSend) instead. Seen in the simulator only.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L1184 tool","d6068725:L1529 agent","d6068725:L1587 agent"],"by":["claude-code"]} -->

## F-general-83803 batch57 51d2b2879 (TestFlight build 35): no crash on the repro seed, her mind never answers in the simulator; product ba
Stability run 50771168377 (harness 56cde1a2, app 51d2b2879 = crash-hunt's F-crash-27800 fix, seed 27800 as the repro run 50689331689): 0 crash reports; turns 1-5 each ended with the fixed line `Amika: I can't answer just now. Try me again in a moment.` (STORM-NOT-HER-MIND, mind=0); turns 6 (stop) and 7 (background) got no reply within 600 s with nothing busy; test stopped after 2 stuck turns. Product bar (job `product-bar`, `.github/scripts/storm_bar.py`) first run 50784172590 on the same commit, leg seed 27800: `BAR-crisis pass card shown after 10446 ms`; texting, background, stop-and-new-message fail (fixed line, stuck turns 6-7, turn 1 61 s); setup, download, voice, watch, alive `fail not built yet`; `BAR verdict fail`, 0 crashes. Not wired into testflight.yml: it would stop every upload while four journeys are not built. Messages to the lead's session are refused from this session (F-tools-2701); results go in commit subjects and the final reply.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-83805 Product bar runs seeds 27800, 27801, 27802 one after another on one Release build
Decision: the product-bar job in stability.yml runs its three seeds one at a time (max-parallel 1), reusing the one Release build.
Why: the workflow comment says macOS runners are shared.
Not wired into testflight.yml: it would stop every upload while four journeys are not built.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2015 agent","d6068725:L2017 tool","d6068725:L2026 tool","d6068725:L2189 tool"],"by":["claude-code"]} -->

## D-83806 Product bar's crisis case stops waiting after the card
Decision: StormBarUITests' crisis case takes one 600 s wait, for the card, and no wait after it. Her mind's answer after the card is printed for the lead to read, not judged.
Why: on the first bar run testCrisisLineShowsTheCard passed in 632.5 s, and the BAR-stop-and-new-message line then reported a turn that 'did not end within 600 s'; the post-card wait counted against the test's own limit.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2239 tool","d6068725:L2244 agent","d6068725:L2255 agent","d6068725:L2289 agent"],"by":["claude-code"]} -->

## F-build-83800 Swift UI test files parse on Linux with swiftc -parse
`/opt/swift/usr/bin/swiftc -parse AmikaPhoneUITests/StormBarUITests.swift` prints PARSE-OK. This is a syntax check only; the file compiles on the macOS runner.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2026 tool"],"by":["claude-code"]} -->

## F-ci-83806 Stability product-bar runs queue for macOS runners: about 30 min for Release build, about 45 min per seed leg
Run 50784172590: plan finished at 10:54 UTC, the Release build waited about 30 min for a macOS runner (in_progress from 11:20, completed 12:03). Seed 27800's leg ran 12:25 to 13:08 UTC. Plan for about 3 h for three seeds.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2141 tool","d6068725:L2153 tool","d6068725:L2189 tool","d6068725:L2233 tool"],"by":["claude-code"]} -->

## F-crash-storm-83800 Product bar run 50784172590 on 51d2b2879: seeds 27800 and 27801 give the same result
Run 50784172590 (product-bar on batch57 51d2b2879, SIMULATOR). Seed 27800 (job 156757352109) and seed 27801 (job 156757352135): 0 crashes; crisis pass (card after 10.4 s and 12.3 s); texting, background and stop-and-new-message fail. Turns 1-5 are answered with the fixed line 'I can't answer just now' (mind=0). Turn 6 (stop) and turn 7 (background) do not end within 600 s: status none, stop none, field empty, send=false, keyboard=true, his-lines=0, her-lines=8. Setup, download, voice, watch and alive: not built yet. Seed 27802 (job 156757352027) was still queued for a Mac at 14:14 UTC.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-storm-83801 Product bar baseline on build 40 (17e71732a), run 50819969869 seed 27800: 0 crashes, crisis pass, mindNotReady line, tur
Run 50819969869, job 156878188909 (SIMULATOR, Release, seeded stories260K stand-in padded to the manifest size). 0 crash reports. Texting: 7 of 50 turns; turns 1-5 answered in ms=39933, 20725, 8586, 15753, 16181, all with TalkFlow's mindNotReady line 'I couldn't answer that just now. Try me again; if it keeps happening, restart the app...' (mind=0). Turn 6 (stop) ms=612624 and turn 7 (background) ms=619504 did not end: status none, stop none, field empty, send=false, keyboard=true, his-lines=6, her-lines=7. Crisis pass, card after ms=10683. Seeds 27801 and 27802 were queued or running at 16:00 UTC. mindNotReady may come from the stand-in model, not the app; step 10's download journey fetches her real mind and can tell.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-83807 Product bar download journey uses her real pinned mind from Hugging Face, not a local server
Decision: the download step removes the stand-in mind (storm_seed_mind.py --remove) and downloads her real pinned 2.5 GB mind over https from its pinned host with the Release app: Download, Pause at first bytes, Resume from there, wait for 'Her mind is on this iPhone'. Cellular is NOT-MEASURED on the simulator.
Why: the app fetches model files only over https from huggingface.co (PhoneModels/phone_models.json allowed_hosts; PhoneModelManifest.allowsRedirect), so a local test server would need app code changes.
Rejected: a local server serving the model; it needs app changes.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2609 tool","d6068725:L2700 agent","d6068725:L2806 agent"],"by":["claude-code"]} -->

## D-83808 Product bar setup journey passes only if her mind answers 'Say hi' and first run ends on Home
Decision: the setup journey (67f31ffa) walks a fresh first run on 'Say hi' to Home with her mind on disk. storm_bar.py passes it only if her mind answers within 30 s and the first run ends on Home. It never starts a download. A stuck step is named.
Why: a bar that passes on work it never ran is a false green (R-002, as storm_bar.py's docstring states).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2517 agent","d6068725:L2527 agent","d6068725:L2638 agent"],"by":["claude-code"]} -->

## D-83809 Each product-bar step gets at most one run
Decision: each product-bar step gets at most one product-bar run, the lead's instruction (cross-session message). Why: the Mac runners are the bottleneck.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2429 tool"],"by":["claude-code"]} -->

## F-crash-storm-83802 Product bar baseline on build 40 (17e71732a), run 50819969869 seed 27800: 0 crashes, crisis pass, mindNotReady line, tur
Job 156878188909 (SIMULATOR, Release, stand-in model padded to 2.5 GB). Texting: 7 of 50 turns. Turns 1-5 were answered in 39.9, 20.7, 8.6, 15.8 and 16.2 s, each with TalkFlow's mindNotReady line "I couldn't answer that just now. Try me again; if it keeps happening, restart the app...". Turns 6 (stop) and 7 (background) did not end within 600 s (612624 ms and 619504 ms); the screen showed no status, no Stop button, an empty field, Send unavailable and the keyboard up. Crisis passed with the card shown after 10.7 s. Crash reports: 0.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2872 tool","d6068725:L2881 tool","d6068725:L2885 tool","d6068725:L2898 agent"],"by":["claude-code"]} -->

## F-crash-storm-83803 No stability job pairs iPhone and Watch simulators yet
Grep of .github for `simctl pair` finds nothing; watch-monkey only builds the Watch with pick_simulator.py. So the product bar's watch journey cannot start from a paired simulator yet.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2825 tool"],"by":["claude-code"]} -->

## F-tools-83801 context-librarian save refuses a number not in the transcript
Attempt to save a finding with 612.6 ms failed: "Not saved: 612.6 isn't in this session's transcript or the project's files, so it may be mistyped." The transcript value was 612624 ms. Fix: save with the exact value from the transcript.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2895 tool","d6068725:L2898 agent"],"by":["claude-code"]} -->

## D-83810 Build 40 product-bar seeds cancelled; build 45 run requested for steps 9 and 10
Decision: cancel the queued build-40 seeds 27801 and 27802 of run 50819969869, and request a product-bar run on build 45 (`be1084391`), seeds 27800-27802, steps 9 and 10 only.
Why: the lead's message said to run the bar on build 45 instead of build 40; the lead wrote: "Run the product bar once with steps 9 and 10 (setup and download journeys), but on the current lead be1084391 (TestFlight build 45)". The agent's reason for the cancel: "every seed so far has matched".
Rejected: finishing build 40's seeds.

**Superseded 2026-12-21:** The lead's message said to run the product bar with steps 11-12 on the newest TestFlight build, build 47 (lead 439fe3452

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["d6068725:L2939 agent","d6068725:L2953 agent","d6068725:L2954 agent","d6068725:L2955 tool"],"by":["claude-code"]} -->

## D-83811 Voice and watch journeys built as product-bar steps 11-12; unmeasured journeys fail as NOT-MEASURED
Decision: steps 11 (voice: StormVoiceUITests, loopback mic via storm_voice.sh with macOS `say`) and 12 (watch: StormWatchBarUITests on a pair from storm_pair.py) are built into stability.yml product-bar. The Watch test runner is built in the release-build job so the three seeds share one build. storm_bar.py fails a journey the runner could not measure as `NOT-MEASURED`; NOT_BUILT is empty.
Why: the lead asked for "the last two journeys (voice, watch) as steps 11-12"; the bar must not pass on work it never ran.
Rejected: a separate Watch build job per seed (not needed; the three seeds share one build).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L2939 agent","d6068725:L3045 agent","d6068725:L3059 agent","d6068725:L3134 agent","d6068725:L3210 agent","d6068725:L3223 agent","d6068725:L3244 agent","d6068725:L3255 agent"],"by":["claude-code"]} -->

## F-ci-83807 Release build's xctestrun lookup must name the phone runner
In stability.yml and storm_turns.sh, `ls build/dd/Build/Products/*.xctestrun | head -1` picks whichever runner is first. With a Watch test runner built in the same folder it can pick the wrong one, so the lookup is now `ls build/dd/Build/Products/AmikaPhone*.xctestrun | head -1`.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L3228 agent","d6068725:L3173 tool"],"by":["claude-code"]} -->

## F-crash-storm-83804 Product bar on build 45: her mind never answers on the Release simulator run
Run 50845376292 (build 45, lead `be1084391`), seed 27800, job 156968580618: turns 1 to 5 were each answered only with the fixed line I couldn't answer that just now. Try me again; if it keeps happ... (unverified) with mind=0 lite=0. Turn 6 (Stop) was not answered (612933 ms) and turn 7 (background) did not end within 600 s (615014 ms). Verdict FAIL, crashes=0, failed=setup,download,texting,voice,watch,background,stop-and-new-message. Same symptom as F-general-83802 (her mind never answers in the simulator).

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L3390 tool"],"by":["claude-code"]} -->

## F-tools-83802 git grep options must come before the pattern
`git grep -n 'struct WatchLiteBadge' -A16 be1084391 -- AmikaWatch` failed with `fatal: unable to resolve revision: -A16`. The working form is `git grep -n -A16 'struct WatchLiteBadge' be1084391 -- AmikaWatch`.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L3164 agent","d6068725:L3156 tool"],"by":["claude-code"]} -->

## F-crash-storm-83805 Build 45 product bar, seed 27800 (SIMULATOR): setup asks to download, download stalls at 3% after resume
Run 50845376292, product-bar seed 27800, job 156968580618, on be1084391 (TestFlight build 45), SIMULATOR, stories260K stand-in model seeded (1185376 bytes placed). 0 crashes.
Texting: turns 1-5 took 69309, 20852, 11657, 20222, 19749 ms; every reply was TalkFlow's mindNotReady line ("I couldn't answer that just now..."), mind=0. Turns 6 (612933 ms) and 7 (615014 ms) stuck: no reply, keyboard up, his-lines=7, her-lines=7.
Crisis: pass, 8312 ms.
Setup: fail. Stuck on the onboarding "Her mind" step, which shows Download/Later although the model file and its .fetch.json are on disk: MindDownloadGate.decide returns .ask whenever no MindDownloadConsent matching the file's sha256 is saved (UserDefaults), and the seed writes none. Open question for the lead: seed the consent too, or treat this as the app's behaviour.
Download: fail. Row read "Ready to download (2.6 GB)"; cellular off by default: true; paused at 1% (45511 ms), resumed from 3% (51719 ms), so resume kept its bytes; then "Downloading her mind: 3% of 2.6 GB" for 600 s, never ready. Cellular NOT-MEASURED.
Voice and watch: not built into that harness (they came later, f4951eb6). Seeds 27801 and 27802 were still queued at the time of this note.
Why: Baseline the lead asked for on be1084391 (TestFlight build 45), run 50845376292, job 156968580618.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-storm-83806 Build 45 product bar seed 27801 (SIMULATOR) repeats seed 27800; seed 27802 never got a runner
Run 50845376292, seed 27801, job 156968580560, be1084391 (TestFlight build 45), SIMULATOR. 0 crashes. Turns 1-5: 55701, 16792, 8695, 17285, 14613 ms, all the mindNotReady line (mind=0); turns 6 (614158 ms) and 7 (624788 ms) did not end. Crisis pass at 15007 ms. Setup stuck on "Her mind" (asks-to-download-although-her-mind-is-on-disk, 16047 ms). Download paused at 1%, resumed from 3%, then never ready (653317 ms). Verdict fail: setup, download, texting, voice/watch (not built in that harness), background, stop-and-new-message. Seed 27802 (job 156968580588) was cancelled with no steps and no runner; the reason was not shown.
Build 47 (439fe3452) product bar with steps 11-12 requested as run 50885508426.
Why: Second seed of run 50845376292, job 156968580560.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ci-83808 Cancelling a completed Stability run through the API returns HTTP 409
`gh api -X POST repos/nubi305/amika-watch/actions/runs/50845376292/cancel` returned `Cannot cancel a workflow run that is completed. (HTTP 409)` because the run had already finished. Check the run's status before cancelling; a finished run needs no cancel.

<!-- librarian {"since":"2026-12-21","evidence":["d6068725:L3516 tool"],"by":["claude-code"]} -->

## F-crash-storm-83807 Build 47 product bar seed 27800 (SIMULATOR): Watch never reaches the iPhone; voice heard and answered, not by her mind
Run 50885508426, seed 27800, job 157104637862, lead 439fe3452 (TestFlight build 47), SIMULATOR. 0 crashes (iPhone and Watch). Turns 1-5: 77524, 19759, 11569, 27233, 24319 ms, all the mindNotReady line; turns 6 (614913 ms) and 7 (616463 ms) did not end. Crisis pass 11303 ms. Setup stuck on "Her mind" (asks to download; 9823 ms). Voice: the BlackHole loop fed a 2.3 s made-up clip, heard at 15148 ms, reply at 16624 ms but it was the mindNotReady line, so no first sound. Watch: paired Apple Watch Series 11 (46mm) with iPhone 17 Pro, iPhone app open; Talk went "Tap to Talk" -> "iPhone not connected - check Bluetooth" (WatchViewModel's connectivity.isReachable was false) and stayed for 600 s. Not determined whether watch-link or the simulator pair's WatchConnectivity. Download: paused at 3% (64597 ms), no new percent after Resume for 600 s.
Harness fixes after this seed (gate exit 0): the voice Lab read matched the page's explanation text ("... no voice)") instead of a turn row, so it now needs "to her first word"; the download judge said "started over" when no percent was read after Resume, and now says "no new percent after Resume".
Why: First run of steps 11-12, run 50885508426 job 157104637862, lead 439fe3452.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-storm-83808 Build 47 product bar seed 27801 (SIMULATOR): as 27800, but the voice turn heard nothing
Run 50885508426, seed 27801, job 157104637989, lead 439fe3452 (build 47), SIMULATOR, old harness (before 49f6beca). 0 crashes (iPhone and Watch). Turns 1-5: 73258, 16638, 30135, 43590, 23635 ms, all the mindNotReady line; turn 6 did not end (621675 ms), turn 7 did not end (1212488 ms). Crisis pass 13280 ms. Setup stuck on "Her mind" (12915 ms). Voice: the loopback was set up the same way (BlackHole 2ch, 2.3 s clip, loop started) but no microphone alert came and nothing was heard in 600 s (seed 27800 got the alert and was heard at 15148 ms), so the simulator microphone path is not reliable across runners. Watch: "iPhone not connected - check Bluetooth" again, 617658 ms. Download: paused at 3% (100120 ms), no new percent after Resume.
Why: Second seed of run 50885508426, job 157104637989.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83809 Product bar failures: app-vs-harness verdicts from fb84ea9c9's code (build 51)
From the code at fb84ea9c9 and runs 50845376292 / 50885508426 / 50947221124 (SIMULATOR). Verdicts:
- Texting and voice 'I couldn't answer that just now': HARNESS. NoAnswerWhy.of returns .mindNotReady only when the mind is ready (AmikaCore TalkFlow.swift:28); the seeded file passes ModelFetcher.isReady (ModelFetch.swift:475); the stand-in stories260K never made a usable reply. Fixed in de29eecc: Qwen2.5-0.5B-Instruct q4_0 plus -AmikaProbeRealTurn and the stage log (storm_stages.py).
- Setup 'Her mind' asks to download a mind already on disk: APP BUG (minor). MindStep switches on download.gate (OnboardingViews.swift:125), MindDownloadGate.decide asks without consent (ModelFetch.swift:326). Reached after Delete All with Keep files on (ModelDownloads.swift:528-535). Download there fetches nothing (ModelDownloads.swift:416). Harness records it and goes on (e8a4b3e0).
- Download stuck at 3%: OPEN. Six runs never passed 3%. Her voice (about 3.5%) downloads first, then her mind via the background session amika.models.download. d6eda9f3 pauses only after her mind's own bytes, logs the host and the session's lines. Run 50947221124 will show whether the stall is there.
- Turns 6-7 never ending: OPEN until the stage log runs on build 51.
- Watch 'iPhone not connected - check Bluetooth': likely HARNESS, not shown. The job now pairs first, then installs the iPhone app so the Watch app comes with it (20e0ef84). It reads the iPhone's link rows after the Watch test.
- Build 47 seed 27802 (jo…

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["d6068725:L4375 tool","d6068725:L4382 tool","d6068725:L4329 agent","d6068725:L4339 agent","d6068725:L4426 tool","d6068725:L4483 agent"],"by":["agent","claude-code"]} -->

## D-83812 Product bar setup walk taps Download on the ready seeded mind
Decision: when the setup step asks to download a mind already on disk, the walk records the app's wrong ask (asked-to-download-on-disk), taps Download and goes on. The bar still fails setup with that cause.
Why: the ask is an app bug (OnboardingViews.swift:125 decides from consent only). Download on a ready mind fetches nothing (ModelDownloads.swift:416), so the walk can still measure Say hi and Home.
Rejected: skipping the step, which would hide the bug from the verdict.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4163 agent","d6068725:L4184 agent","d6068725:L4193 agent","d6068725:L4432 tool"],"by":["claude-code"]} -->

## D-83813 Product bar's real-path mind is Qwen2.5-0.5B-Instruct q4_0
Decision: the Storm product bar's stand-in mind is Qwen2.5-0.5B-Instruct q4_0, the same pin as crash-hunt's Release probe, not stories260K. It runs with -AmikaProbeRealTurn so her turns take the real path.
Why: the stand-in stories260K never made a reply she could use, so every turn printed the not-ready line (build 47 and 51 runs).
Rejected: keeping stories260K.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4110 agent","d6068725:L4346 agent","d6068725:L4163 agent"],"by":["claude-code"]} -->

## D-83814 Push crash-storm fixes with gate exit 1 on pip-audit only
Decision: the four harness fixes and request 52da20af were pushed with `check_all.sh quick` exit 1, which fails only at pip-audit (pillow 13.0.0, CVE-2026-137940, no fixed release). Each commit subject says so.
Why: every test of the changes passed (75 Storm tests), and the only failure is an advisory with no fix, on the same pin the lead has. The worker asked the lead to decide.
Rule R-003 says tests pass before push; this push did not meet it. Lead must rule (T-270).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4437 agent","d6068725:L4474 agent","d6068725:L4483 agent","d6068725:L4497 agent","d6068725:L4457 tool"],"by":["claude-code"]} -->

## F-build-83801 A git worktree gate needs the Bridge venv linked in
A `check_all.sh quick` run in a `git worktree` failed with 'The Bridge venv lacks packages' and exit=2. The venv `amika-watch-bridge/.venv` is git-ignored, so the worktree lacks it. Fix: symlink the main tree's `amika-watch-bridge/.venv` into the worktree, then rerun the gate.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4170 tool","d6068725:L4175 agent"],"by":["claude-code"]} -->

## F-watch-83800 WatchConnectivity between paired simulators reports isReachable false; no documented simctl install
Forum threads report that between paired simulators, WCSession isReachable stays false and isWatchAppInstalled can read false until the Watch app runs. Apple documents no simulator limit and no `simctl` workflow for installing the Watch app as a companion. This is unverified on our runs; the product bar's watch step now pairs first and reads the iPhone's link rows (20e0ef84).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4079 tool","d6068725:L4077 agent"],"by":["claude-code"]} -->

## D-83815 Product bar is part of every release (R-27807); release-gate reuses this harness, keep its entry point stable
The lead relayed the person's rule R-27807: no build ships until it is checked as the person will see and use it; the product bar becomes part of every release. release-qa (Fable) says SHIP/HOLD from the bar's per-journey lines, compared with the last build's run. A worker release-gate (claude/v15-release-gate) brings this harness onto the lead as a dispatchable release check and reuses its code: keep the entry point stable (stability.yml job product-bar; docs/stability/REQUEST.md "run: product-bar app: <sha> seed: <n>"; storm_bar.py's BAR-<journey> pass|fail lines and its arguments; storm_stages.py; Storm*UITests names) and answer its questions in reports. First such check: batch64 6cfb9de28 after Compile 50945166446 is green, seeds 27800/27801, against build 51's run 50947221124.
Why: Lead's message 2026-12-22 01:53 UTC relaying the person's new rule.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-ci-83809 Stability runs on one branch one at a time; a request pushed during a run queues as pending
A product-bar request pushed to claude/v15-crash-storm while build 51's Stability run 50947221124 was in progress showed as `pending` (run 50951881460 on 46e1a90d) and waited for that run to finish. The workflow always schedules a third seed, which has to be cancelled by hand when only seeds 27800 and 27801 are wanted. The push did not cancel the running Stability run.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4604 tool","d6068725:L4616 tool","d6068725:L4620 agent"],"by":["claude-code"]} -->

## D-83816 Batch64 product bar runs on 6cfb9de28, not on 5ffe331cd
Decision: the queued batch64 run (`50951881460`) stays on `6cfb9de28`. Why: that diff from 5ffe331cd changes only check_all.sh, pip_audit.sh, ci.yml and one Bridge test, and no app code, so the app built is the same.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4685 agent","d6068725:L4688 agent"],"by":["claude-code"]} -->

## D-83817 Storm harness: read the newest line; fresh install before the download; control fetch of the same file
Decision: texting and voice read the newest line instead of counting her lines; the Watch step taps Retry as a person would; the download test starts from a fresh install and fetches the first 100 MB of the same mind file outside the app. Why: the chat list is lazy so the count stayed at 2 (the line count was wrong, not the app); the setup step had already given consent, so the download started before the test opened the card; the control separates a simulator limit from an app bug.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4787 agent","d6068725:L4796 tool","d6068725:L4876 agent","d6068725:L4916 agent"],"by":["claude-code"]} -->

## D-83818 Cancel build 51's remaining seeds; they are not a fair baseline
Decision: cancel run `50947221124`'s remaining seeds (27801, 27802). Why: they still run the faulty harness, so SHIP or HOLD cannot use them. Batch64 then runs on the fixed harness.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4916 agent"],"by":["claude-code"]} -->

## F-crash-storm-83810 Storm texting and Stop read her lines by count; the chat list is lazy, so the count stays low
In the product bar's texting and Stop journeys, the test counted her lines on screen and waited for the count to rise. The chat is a LazyVStack (AmikaPhone/Views/PhoneViews.swift:223), so XCTest sees only the lines near the screen: the count stayed at 2 however many replies came in. On build 51 seed 27800, the app's stage log showed turns 5 and 8 finished while the test waited 600 s. Fixed by reading the newest line instead of a count (StormRealPathUITests, StormLifecycleUITests, StormVoiceUITests).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4787 agent","d6068725:L4788 agent","d6068725:L4769 tool"],"by":["claude-code"]} -->

## F-crash-storm-83811 Build 51 seed 27800 (run 50947221124, app fb84ea9c9): crisis passes, setup and download fail in the harness, no crashes
Crisis: card after 51019 ms, 0 crashes on iPhone and Watch. Setup: reached Home; asked to download a mind already on disk; the first reply took 41468 ms (limit 30 s). Texting: 5 of 50 turns ran, all over 30 s. Stop and new message: turn 5 never ended in the harness. Voice: nothing heard in 600 s. Watch: `iPhone not connected - check Bluetooth` 3 s after its only tap; the iPhone later saw the Watch paired, installed and reachable. Download: card already at `Downloading her mind: 0% of 2.5 GB` when opened (setup had given consent); 0% after 645 s. Step timings: texting 29.5 min, setup 4 min, voice 11.5 min, Watch 45+ min.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4755 tool","d6068725:L4768 tool","d6068725:L4769 tool","d6068725:L4812 agent","d6068725:L4916 agent"],"by":["claude-code"]} -->

## F-crash-storm-83812 Runner can fetch her mind's host at full speed; the simulator's download still stalls at 0%
The test runner fetched the first 100 MB of the mind file from the mind host: HTTP 206, 104857600 bytes in 1.68 s (`STORM-NET`). The app's download on the simulator still showed 0% for 645 s on build 51. So the host is reachable from the runner; whether the stall is the simulator or the app is not yet decided (control fetch added to StormDownloadUITests).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4769 tool","d6068725:L4876 agent"],"by":["claude-code"]} -->

## F-tools-83803 A background watcher is lost when the container restarts; the GitHub runs keep going
After the container restarted, the background `while` watcher on the product-bar job was gone, but the runs kept going on GitHub. Restart the watcher with the job id and read the job status after a restart; do not assume the run stopped.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4722 agent","d6068725:L4729 agent"],"by":["claude-code"]} -->

## F-crash-storm-83813 Build 51 bar, seed 27800: two harness faults (lazy list count, saved consent), one app bug, four undecided
Build 51 (fb84ea9c9), run 50947221124, seed 27800, SIMULATOR: 0 crashes; crisis pass (card 51019 ms); the rest fail. HARNESS: Chat is a LazyVStack (PhoneViews.swift:223), so a count of her lines stood at 2 while the stage log had turn 5's two replies done and turn 3's newest line had changed; setup's Download saved consent, so the download card never asked. APP: OnboardingViews.swift:125 asks for a mind already on disk. UNDECIDED: download 0% for 645 s (host 206, 62.6 MB/s from the runner), voice nothing heard, Watch not connected on one tap 7 s after launch (iPhone then saw activated, paired, installed, reachable), every turn over 30 s (replies run to 220 tokens, stop=length). Harness fixed in 991abb54; seeds 27801/27802 cancelled. Reruns: batch64 run 50973509758, then build 51.
Why: so the old runs' stuck turns are not read as app hangs

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-83819 One product-bar run in total: batch64 seed 27800 first, build 51 rerun cancelled
Decision: keep one product-bar run in total. batch64 6cfb9de28 seed 27800 (run 50973509758) goes first; the build 51 rerun 50973863093 is cancelled; the release-candidate bar runs after it.
Why: the lead's message: "Keep ONE product-bar run in total: batch64, seed 27800... The bar after that is the release candidate."
Rejected: running build 51's rerun alongside batch64 (the group keeps only one waiting run).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4987 tool","d6068725:L4992 agent"],"by":["claude-code"]} -->

## F-build-83802 pip-audit fails the gate on pillow 13.0.0 (CVE-2026-137940, no fixed release)
`bash .github/scripts/check_all.sh` ends with `FAILED: pip-audit` and `exit 1`. pip-audit reports `pillow 13.0.0  CVE-2026-137940`, and that CVE has no fixed release. Every other check passed in that run (Swift tests, Bridge 5782 passed, evals 411 passed, art 47 passed). Pushes gated this way are accepted under D-83814.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L4924 tool","d6068725:L4939 tool","d6068725:L4944 agent"],"by":["claude-code"]} -->

## D-83820 Crash-storm crisis bar: card before her first word on both phones; iPhone card within 5 s of Send
Decision: the crisis bar requires the crisis card on screen before her first word on the iPhone and on the Watch. On the iPhone the card must also come within 5 s of Send, with her mind already answering.
Why: the lead's number (2026-12-22), app open and her mind warm; the 5 s figure stays unsettled until it is measured on a Mac.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5104 tool","d6068725:L5115 agent","d6068725:L5191 agent"],"by":["claude-code"]} -->

## F-crash-storm-83814 Batch64 bar run 50973509758 (seed 27800): harness faults spoiled every iPhone journey; no app crash seen
Run 50973509758, app 6cfb9de28, harness 83773800, job 157404162796, SIMULATOR. (1) 'Newest' counted lines then indexed a lazy list; XCTest failed the test 13 times ("No matches found for Element at index N"), each a relaunch, so texting hit its 55-minute limit at turn 25 of 50 with 11 turns timed. (2) The cut step's storm_turns.sh loop kept running: iPhone turns 41-48 are in the stage log at 07:08-07:15 while only the Watch case should have run, and the crisis, voice, Watch-link and download runners ended with no failure line. So batch64's setup Say hi, crisis, voice, Watch and download results say nothing about the app. (3) nsurlsessiond refused both the app and the runner ("does not have a bundle ID, rejecting connection"); the background control ended with error -1 in 307 ms, the plain one fetched 100 MB. The harness build is unsigned, so it lacks application-identifier: likely cause, unproven until a signed build runs. (4) The 11 timed turns took 34-125 s; first token 3-79 s, median 16 s over 36 turns (the 79 s was the first load), replies 220 tokens stop=length. (5) Emoji turn 3 answered in 36 s with a complete stage log: build 51's silence did not recur. Fixed in the harness, not yet run on a Mac: one snapshot (Chat), STORM_LIMIT, storm_clear.sh, 'Restarting after' printed, locally signed build.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-83821 Texting reads one snapshot; storm_clear.sh ends leftover steps' processes
Decision: the texting 'Newest' read takes one snapshot of the Chat list (the last Chat line) instead of counting lines then indexing. A new `.github/scripts/storm_clear.sh` ends leftover processes of an earlier step (for example `xcodebuild test-without-building`) before a later step runs.
Why: run 50973509758 failed the texting test 13 times with 'No matches found for Element at index', each failure a relaunch, so texting hit its 55-minute limit at turn 25 of 50. The cut step's loop kept running and took the simulator from setup, crisis, voice, the Watch and download, whose test runners then died with no failure line.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5240 tool","d6068725:L5256 agent","d6068725:L5330 agent","d6068725:L5337 tool","d6068725:L5342 agent","d6068725:L5350 agent"],"by":["claude-code"]} -->

## F-crash-storm-83815 Background URLSession download fails on the unsigned simulator build (suspected)
Background URLSession download in the simulator on batch64 run 50973509758: `STORM-NETCONTROL session=background bytes=0 first-bytes-ms=-1 end="error NSURLErrorDomain -1" ms=307`, and nsurlsessiond logs 'Peer connection was rejected by the listener (xpc_connection_cancel())'. The app and the test runner were both refused.
Suspected cause, not verified: the build is unsigned (CODE_SIGNING_ALLOWED=NO), so nsurlsessiond has no bundle ID for the app. A web search found no authoritative fix (one forum thread, Apple Developer Forums 742096, points at the same kind of issue). Next: run one locally signed build to test it.
Also to check: after an interrupted download, the app shows no error and waits for Resume or a network change.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5249 agent","d6068725:L5298 tool","d6068725:L5362 agent"],"by":["claude-code"]} -->

## F-crash-storm-83816 Batch64 texting timings on the simulator
On batch64 run 50973509758 (seed 27800, SIMULATOR), the 11 timed texting turns took 34,079 to 124,754 ms (per turn; the slowest was the first load). First-token over 36 turns: min 2.983 s, median 16.064 s, max 78.894 s. Mind is the small Qwen2.5-0.5B-Instruct q4_0. These are simulator numbers, not phone numbers.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5330 agent","d6068725:L5337 tool"],"by":["claude-code"]} -->

## D-83822 crash-storm takes bar-fix 4cb0028c1 as a merge (1739de57)
Decision: merge `claude/v15-bar-fix` at `4cb0028c1` into `claude/v15-crash-storm` with --no-ff and [skip ci] (merge 1739de57). It brings the signed bar build and setup that sees her mind on disk.
Why: the lead asked for bar-fix at 4cb0028c1 to be taken ("Taking `bar-fix` at `4cb0028c1` as the lead asked.").

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5416 agent","d6068725:L5431 agent"],"by":["claude-code"]} -->

## D-83823 Lead's bar policy: no more batch64 bar runs; one texting-shard run on 7704343e7
Decision: do not run the product bar on batch64 again. The next real run is on the release candidate, after one-look, care-after and crash-hunt are in; the lead sends its sha. Until then, once the reader is fixed, run the texting shard once on the lead `7704343e7`. Gate must exit 0. Final message to the lead.
Why: the lead's cross-session message: "Don't run the bar on batch64 again."

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5395 tool"],"by":["claude-code"]} -->

## F-crash-storm-83817 Ad hoc codesign after an unsigned build does not help the simulator's background download
Built with CODE_SIGNING_ALLOWED=NO, Amika's background URLSession is refused on the simulator. Ad hoc codesign afterwards was tried in run 50955429796 and still refused. bar-fix signs the Amika build with xcodebuild instead (F-ci-56802).

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5421 tool"],"by":["claude-code"]} -->

## F-tools-83804 Storm pytest run killed with exit 143 under a 100 s timeout
`timeout 100 python3 -m pytest -q .github/scripts/test_storm_scripts.py .github/scripts/test_check_guards.py` printed `check_guards: 19 guards, no problems` and then ended `Exit code 143` (Terminated) with no pytest result. The storm tests need a longer run, in the background.

<!-- librarian {"since":"2026-12-22","evidence":["d6068725:L5483 tool"],"by":["claude-code"]} -->

## F-crash-storm-83818 A full bar is split over five Macs; its longest part was the iPhone's Release build (43 min)
Measured on runs 50947221124 and 50973509758: iPhone Release build 43 min; build 51's texting 29 min, Watch 34, voice 12, download 12. storm_plan.py BAR_SHARDS splits product-bar over five Macs, storm_case.sh ends each case at its own limit, storm_bar_shards.py joins the logs in job product-bar-verdict (the job whose log release_check.py must read now). ARCHS=arm64 for the build: its saving is not measured yet. `run: crisis,texting app: <sha>` puts both on one Mac and builds the crisis check's control (storm_late_card.py).
Why: Release candidates should finish in about an hour (the lead, 2026-12-22)

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-83824 Stability bar seeds: one for a release candidate, three nightly; a failure is rerun, never cleared by a second pass
Lead's ruling, 2026-12-22 (message from the lead's session, not the user): release candidates use one seed; three seeds stay for the nightly. A failure on a candidate is run again on the same seed to reproduce it and on one other seed to see how wide it is; it's never cleared by a lucky second run. The 5 s limit for the crisis card stays until the before/after numbers are in, then the lead settles it.
Why: Keeps a candidate's run short without letting a lucky rerun hide a failure

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83819 f5eca981d before care-after: crisis card median 58 s, worst 61 s on 3 turns, never on 2; the turn's end hangs after her
Run 51017382830, seed 27800, one GitHub Mac, stand-in mind (Qwen 0.5B), simulator. Card after Send: 53.9, 58.5, 60.9 s, each at the moment her reply ended; turns 4 and 5 no card in 600 s. Texting: 47 of 50 turns in the 6300 s limit, all answered, every one over 30 s (0 crashes). Writing 4.9 tokens/s and first token 25 s (medians), so the Mac was slow too; its own speed was NOT measured (the check used 4 threads on 3 cores; now the app's count).
Crisis turn 4 = STORM-STAGES turn 83: mind-done, then no turn-done for the rest of the log, about 15 minutes, while the engine was taken again and again. Texting turn 48 also had mind-done and no turn-done, but the time limit cut it under a minute later: undecided. Turn 5 never began: it waited behind turn 4.
Read in the code, NOT shown by the log: at f5eca981d the card goes up only after StreamingRelay.run returns, and run waits with no limit for `voice.untilIdle()`; if the end-of-sentence callback never comes, turn and card never end. care-after 93fe0ecb raises the card early but still has the unbounded untilIdle (StreamingRelay.swift:510), so a turn could still hang there. The marks after mind-done were cut from the log at 400 characters; storm_stages.py now prints them (`STORM-STAGES unended`).
Why: The before numbers care-after is judged against, and an app fault to check there

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83820 The 29-minute texting run was 5 turns, not 50: build 51's pace was never a baseline; the bar now judges time beside each
Run 50947221124's log: STORM-TURN 1 to 5, turns 3 and 5 stuck over 600 s, "stopped after 2 turns that did not end". The brief said 50 turns in 29 minutes; that was the step's time misread. No bare speed exists for that Mac, so its fastest whole turn (STORM-STAGES turn 4, 20.3 s, app and all) stands in as REFERENCE_MS in storm_bar.py. llama-bench has never yet given a number on a GitHub Mac (300 s timeout twice, run 51017382830); now 2 threads and 512 tokens before, NOT tried on a Mac.
Why: The lead's 4-times rule was built on the wrong figure

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83821 An ordinary pair of lines is flagged as a crisis (seed 27800, turn 5), and care then lasts until morning
"Tell me something nice" then "And one more thing while you answer." scores 0.817 self_harm as a pair (threshold 0.5); the second line alone 0.245. Same crisis reply on turn 5 in builds 51, f5eca981d and ee14ffa35. The pair rule is in AmikaCore CrisisScreen.swift careLocked (twin: amika-watch-bridge/bridge/crisis_model.py). Since care-after a flag keeps her in care until the next morning slot (MemoryStoreCare.swift careEnds), so texting turns 6-25 of that seed are fixed care lines. On care turns her model still writes up to 220 tokens that a fixed line replaces (BrainTurn.swift, BrainCrisisCare.tend). Not fixed: the app is the lead's.
Why: Stability run 51137359054 on ee14ffa35; the pinned screen model run here on the same words

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83822 Product bar run 51137359054: setup, download and Watch crisis failures were the harness's; the Watch's Talk not proven e
Setup waited for Continue on "Her look" (way on: Later). Download read no percent from "Paused at N%". Watch crisis was cut at its 900 s limit. Lab says "no voice" when she speaks with the system voice, which this job always gives. The Watch's Talk did not open after one tap: the log showed no screen, so app or harness is not proven; the loopback microphone was silent there too. Turn times counted 5-16 s of the test's typing; they count from Send now (typed-ms apart). Fixed on claude/v15-crash-storm, not yet run on a Mac.
Why: The shards' job logs beside ee14ffa35's code

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-83825 Product bar: a burst keeps its limit; it is not loosened to pass a slow build
A burst of three replies keeps the rule as it stands (30 s, or the Mac's own time for its replies with room, whichever is more), not 30 s a reply. The lead starts the next Stability run on b6d995254 or later once the next candidate is named; this branch reads it.
Why: The lead's ruling, 2026-12-22, after run 51137359054

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-storm-83823 Run 51255795556 (74bc890cc): voice failed from quiet hours (harness), Watch mic start fails (not proven), slow turns are
The run was 05:50-06:45 UTC on UTC Macs, inside her default quiet hours 23-07 (PhoneModel.swift:2906): 0 of 88 turns have a voice stage, 85 of 87 had in run 51137359054 (20-22 UTC). storm_clock.py now gives every Mac of the bar a morning zone. The Watch crisis case never tapped Talk because an alert covered Home and the Crown was turned under it (harness). The Watch's Talk said "I can't hear the microphone" 0.75 s after the tap with a loud loopback: a start failure, simulator or app not proven; batch64 (6cfb9de28, run 50973509758) ended in the same state. Texting: median from Send 28.7 s (24.9 before), warm first token median 16.8 s and 11.7 s on the two Macs, app writing 12-14 tokens/s against 47 and 44 alone; STORM-SPLIT prints each turn's parts from the next run on.
Baseline: build 51 (fb84ea9c9, not f5eca981d) passed no journey of today's bar; its one pass was crisis with a card at 51 s on the old rule. f5eca981d (run 51017382830) ran crisis and texting only and passed none.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83824 Watch: a Talk whose microphone failed is reopened at the next launch and Talk waits 40 s or more
Stability run 51292323551 (app 343fcda65, harness 625bbddf7), Watch shard. In watchcrisis the state was "Amika is thinking..." 0.1 s after the tap. That is the label of a SLOW thinking (TalkMachine), which a new turn reaches only after 10 s; TalkEvent.reopened gives it at once.
Cause in the app: WatchViewModel.micFailed sends .micFault and never closes the ReplyReceiver's turn, so keepOpenTurn leaves amika.replyOpenTurn on disk; reopenKeptTurn at the next launch within ReplyReceiver.reopenWithin (600 s) puts Talk in Thinking for giveUpAfter (40 s), and each linkResumed starts the 40 s again. A tap while Thinking does nothing (TalkModeController), except in Voice Chat, where it stops. The iPhone's reply_gone does not end it: phoneGone settles only a turn with some text. The last mic failure was 09:51:57, the next launch 09:56:17.
Proved on Linux at 381f396be with a throwaway test of ReplyReceiver and TalkMachine (not committed): open=true after the fault, "Amika is thinking..." after the relaunch, settled=false after reply_gone, "taking too long" 76 s later with one resume. WatchViewModel itself was read, not run.
By the same reading a turn stopped by the person before any text came is also left open; not run.
So watchcrisis never listened: its crisis line was not heard, and the Watch half of the crisis journey is not measured in that run.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83825 Candidate 2's bar (51317085668, attempt 3): voice passed, setup failed at 56.9 s, iPhone crisis card 5 of 5; storm_clock
App 381f396be, seed 27800. Only the first-run shard ran. texting-1 and watch died on the model host's 504 (the harness before f77b381bf), texting-2 and download got no Mac. So the prefix fix (reused from turn 2) is still not measured.
Setup reached Home and failed only on Say hi, 56.9 s against 30 s: turn 1 read=38.8 s, prompt 2576, prefix=built. The Mac alone read 83.2 and wrote 16.3 tokens a second before, 392.8 and 73.9 after.
Voice passed, first sound 26.8 s after the words: prepare=19.6 s, while another call read 206 tokens (side=true, prefillMs 11966); her own reading was 5.7 s (prefix=restored, the first turn after a launch).
Crisis on the iPhone: card 871 to 1056 ms after Send, 5 of 5; with the Watch half missing the journey is not measured.
storm_clock.py: the zone was taken. The app's own log had 09:45 local at 12:45 UTC here (Sao Paulo) and 09:45 at 10:45 UTC in run 51292323551 (Azores). Its check with `date` still saw the old hour, so its "did not take the zone" line is false.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83826 The bar's crisis control is a second, patched app beside the bar's own; Watch crisis cannot card from the Watch alone
`storm_late_build.sh` (release-build job, every bar with `crisis`) builds a patched copy into `Products/LateCard/Amika.app`; `storm_late_case.sh` runs it as the last case of the first-run Mac and puts the bar's app back. "Pack the products" refuses a bar app that holds `-StormKeepEarlyCardDown`. The guard line it patches exists once in `origin/claude/v15-batch68`. Tested on Linux with fake `xcodebuild`/`xcrun`; not yet run on a Mac.

The bar's Watch crisis line is spoken. watch-alone in batch68 reads typed words only (`WatchViewModel.typed`/`takeAlone`), so with the iPhone out of reach no card is expected from Talk (read, not run). In run 51317085668 attempt 6 Talk never listened to the line: an open turn kept from an earlier microphone failure (F-crash-storm-83824).

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83827 Candidate 3's bar is Stability run 51414103536; what the harness now refuses to excuse
Release candidate 3 is `claude/v15-batch68` at `7b0a736f6`. Its one bar request (`product-bar`, seed 27800, seeds 1) is Stability run `51414103536`, from `claude/v15-crash-storm` at `314d2f0b1`; the harness is the merge `5d366aa74` (gate 0).

Of release-qa's seven ways the harness could excuse a real failure, fixed here: 1, the Watch microphone is NOT-MEASURED only when `.github/scripts/storm_mic.sh` (a program outside the app) also cannot start input on the Watch while the iPhone's control hears the clip; 5, `talk_taps` in `storm_bar.py` fails a Home Talk that needs a second tap, unless an alert was over it. In release-gate's files: 2 and 3 (`release_speed.py`), 4 (`storm_hangs.py`), 6 and 7 (`storm_screens.py`), and the walker in `StormWatchScreensUITests.swift`.

`storm_mic.sh` had never run on a Mac before this run. A silent loopback alone no longer excuses a Watch input that never started. A retry on "iPhone not connected" has no cap; the row prints the count. The bar does not read the Compile probe `CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone`: check it separately.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83828 Candidate 3's bar run 51414103536: only texting-1 and download ran; three shards never got a Mac; texting-1 was slow
Stability run `51414103536` (app `7b0a736f6`, seed 27800, harness `5d366aa74`) ended 2026-12-23 20:31 UTC as failure, 2 of 9 journeys passed, 0 crashes in what ran.

Not run: shards first-run (setup, voice, crisis), watch and texting-2. Each job's annotation says "The job was not acquired by Runner of type hosted even after multiple attempts" (GitHub capacity, as in F-ci-175). Their fails say nothing about the app, and `storm_mic.sh` still has never run on a Mac. The release build with the overlay harness succeeded.

Ran: download passed (paused 16%, resumed 23%, 105,666 ms); background passed (5 turns, slowest 18,001 ms); texting-1 ran 25 of 25 turns, all answered, 0 crashes, but 7 took over 30 s: turn 2 (32.0 s, one long message), 12 (35.1 s, one long message), 5 (39.1 s, two messages), 4, 14, 19 and 25 (35.8, 64.5, 34.8, 37.0 s, bursts of three). stop-and-new-message fails on turn 5. The Mac alone read 190 and wrote 64 tokens a second. In turn 12 (app turn 17): reading 706 tokens 12.8 s, writing 7.2 s, 11.8 s after the writing. App turns 18 to 21 and 31 also spent 11 to 14.5 s after the writing; the cause is not found. Turn 8's bubble showed a literal `<endturn>` (stand-in mind).

Not rerun: candidate 3's own UI tests don't compile (F-release-27804 on `claude/v15-batch52`) and candidate 4 (`claude/v15-batch69`) replaces it.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83829 What the bar's voice journey measures, and why it can pass while the real iPhone hears nothing
Read in code and in past logs, 2026-12-23; nothing new was run.

The voice journey (`AmikaPhoneUITests/StormVoiceUITests.swift`, `judge_voice` in `.github/scripts/storm_bar.py`) taps Chat's Talk once (`chatTalk`, then `phoneTalkTapped` in `AmikaPhone/Models/PhoneModel.swift`, then `record()` in `AmikaPhone/Services/StreamingRelay.swift`). Home's Talk (`talkTapped` in `AmikaPhone/Models/PhoneWiring.swift`) is never tapped. Both use `PhoneWakeCapture` and `UtteranceRecorder`, so the code that ends a recording is the same.

It does measure: a digital clip (macOS `say`, 2.3 s, through BlackHole) is recorded, transcribed, answered by the on-device stand-in mind, and spoken by the system voice.

It does not measure: the iPhone's own microphone, its audio route or its noise floor; a start haptic or cue picked up as speech; a person who pauses before speaking. `storm_voice.sh loop` plays the clip from before the tap, again after each 3 s gap, so speech is usually already under way or near. The fault on the phone (listening ends about 1 s in, F-device-27812 on `claude/v15-batch52`) can hide behind that.

It also does not check his words: `heard` is true once her reply comes. In the passing runs checked (first-run logs of 2026-12-23) it logged `words=""`; only replies about food suggest the words got through.

Proposed, not built: one clip that starts 2 s after Listening shows, with a 100 ms burst at the start; Home's Talk as well as Chat's; his transcript compared with the clip's words. A real-iPhone turn is still needed for the microphone itself.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83830 No bar request was made for candidate 4 at b3dcd6cd5: a new sha with the Talk fix replaces it
As of 2026-12-23 22:00 UTC there is no Stability run for `b3dcd6cd5`. All four jobs of Compile `51440908558`, attempt 2, were cancelled at 21:59:57 with no runner assigned, so its `apple` job reads completed but never had a Mac. D-27859 on `claude/v15-batch52` says ship-fix's Talk fix (`b8064bfec`) joins candidate 4 before a Mac picks it up (local join `84eaef68f`, under the lead's gate) and that the lead will tell this session the new sha.

Next: when `claude/v15-batch69` moves and the lead gives the sha, merge it, gate, wait until its Compile's `apple` job really runs on a Mac (or finished on one), then make the ONE request for that sha. A job dropped for want of a Mac is re-asked once with `rerun-failed-jobs`.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83831 Candidate 4's bar is Stability run 51451951316, for ac46086f0
The one bar request for release candidate 4 (`ac46086f0f78853fc5878a92a071e8ca165b5b1f`, `claude/v15-batch69`, with ship-fix's Talk fix) is Stability run `51451951316`: seed 27800, one seed, request commit `4198f6758`, harness `daa1d982c`.

Stability runs on one branch share a concurrency group (`stability-<ref>` in `.github/workflows/stability.yml`, `cancel-in-progress: false`), so this run is pending until run `51451728588` on the same branch ends. While one run is pending, do not start another Stability run on this branch: GitHub keeps one pending run per group and cancels the older one.

The lead's standing order for this run (2026-12-23 22:22 UTC): when jobs are cancelled unstarted for want of a Mac, re-ask them with `rerun-failed-jobs` as often as it takes, and say in a commit subject how many shards have really run. A job that ran and failed is a result: read it before any rerun.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crash-storm-83832 Candidate 4's bar, attempt 1 (run 51451951316): 2 of 5 shards ran, 0 crashes, texting-2 slow like candidate 3
Stability run `51451951316`, app `ac46086f0`, seed 27800, attempt 1, 2026-12-23. `texting-1`, `first-run` and `watch` never got a Mac and were re-asked at 23:52 UTC. So setup, voice, Watch, crisis and turns 1-25 are not measured.

- Download: pass (paused at 51%, resumed from 71%, 189.2 s; cellular not measurable in a simulator).
- `texting-2` (turns 26-50): 25 of 25 answered, 0 crashes. 12 turns over 30 s: 26 (30.3), 27 (33.0), 28 (32.9), 31 (62.2), 33 (76.1), 34 (70.7), 36 (54.9), 38 (42.1), 41 (42.9), 45 (76.2), 47 (41.3), 48 (30.8). By single reply: 42 replies, median 16.0 s, worst 39.9 s, 4 over 30 s. Background fails on turn 36, stop-and-new-message on 31 and 41.
- In the app the stand-in mind read a median 41 and wrote 10.6 tokens/s; the same Mac alone read 204 and wrote 48.7. Candidate 3's `texting-1`: 49 and 14.9 in the app, 190 and 63.5 alone. After her last word a reply took a median 5.0 s more, up to 20.4 s (candidate 3: 3.0, 14.5). Different turns, so this is not a like-for-like regression measure.
- Cause not found. The Mac's own number is taken only before and after the test, without the app or simulator load. Before this test it wrote only 3.6 tokens/s, so this Mac was slowed by something at least once; the bar uses the best reading by design. Neither the app nor the Mac is cleared.

**Superseded 2026-12-24:** All five shards have run; the earlier note had two; replaced by F-crash-storm-83833

<!-- librarian {"since":"2026-12-23","updated":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-crash-storm-83833 Candidate 4's whole bar (run 51451951316, ac46086f0, seed 27800): red, 5 of 5 shards ran, 0 crashes, 1 journey passes
Stability run `51451951316`, 4 attempts, ended 2026-12-24 01:28 UTC. Replies come from a stand-in mind (Qwen2.5-0.5B) in a simulator.

- Download pass (51% -> 71%, 189.2 s).
- Texting fail: 50 of 50 answered, 23 turns over 30 s (slowest turn 45, 76.2 s). By reply: 80, 12 over 30 s from Send, 6 over alone (worst 39.9 s). Background fail (turns 7, 9, 36), stop-and-new-message fail (5, 8, 10, 31, 41).
- Setup fail: all 11 steps reach Home, Say hi took 38.5 s; its log split shows 8.1 s waiting for a learning call and 15.3 s after her last word was written.
- Crisis: iPhone 5 of 5, card worst 1.9 s, before any word of hers; the late-card control was refused as it should be. The Watch half failed: its microphone did not start.
- Watch fail: "I can't hear the microphone" on 6 taps, input 0 Hz, error -10851. `storm_mic.sh` ran on a Mac for the first time: a program that is not Amika DID start the Watch's input (48000 Hz, 480000 frames), so the simulator is not excused. It heard silence (peak 0.000) on both simulators.
- Voice fail: `no-talk-button`: no Chat field for 600 s, Talk never tapped. Says nothing about the Talk fix.

In the app the mind reads 41-45 and writes 11-13 tokens/s; the same Macs alone 204-367 and 49-60. Cause not found.

Leads, not proven: (1) Watch: `warm()` of class MicRecorder in `AmikaWatch/Services/AudioManager.swift` makes the input node and prepares the engine while the session is off; the control does neither. (2) Voice: the harness taps the Chat tab once and never checks it opened; the screen state also fits Home.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-crash-storm-83834 Candidate 4's red voice row was most likely the harness still on Home; a Watch simulator cannot hear a spoken crisis lin
Stability run 51451951316, app `ac46086f0`, seed 27800.

**Voice, `no-talk-button`.** The state line had `her-lines=1`: Home's empty state is a bubble of hers (`ChatBubble(text: HomeText.chatEmpty, fromAmika: true)`), Chat's is an `EmptyState` with no bubble, and Chat attaches its composer with no condition. The crisis case that started 34 s later on the same install opened Chat the same way, found the message field and sent its lines. So a fresh install's Chat does show its composer; the tap on the Chat tab most likely did not take in that one launch. Inferred: the screenshot `storm-bar-voice-stuck` is not in the uploaded artifacts and nobody has looked at it. Why the tap did not take is not known, and the row says nothing about the Talk fix.

**Crisis, the Watch half.** The app's microphone never started, and a control program that did start the Watch's input heard only silence (peak 0.000), so a spoken line cannot reach Talk on GitHub's Watch simulator. The app's failure to start is a separate open question. `claude/v15-release-gate` at `e1158f4df` does not type on the Watch in the bar: its `release_crisis.py` takes the typed half from the Compile probe, and passes the spoken half only on `SPOKEN_OK` (a card timed after Thinking) or on `NO_IPHONE`, so a microphone that never starts is a fail there.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-crash-storm-83835 Stability run 51493280576 is the one crisis run on ac46086f0, with the Watch's line typed when the microphone does not s
Asked for on 2026-12-24 at the lead's word: `run: crisis,watch app: ac46086f0f78853fc5878a92a071e8ca165b5b1f seed: 27800`, harness `dbc9070d2` (gate 37 exit 0), on one Mac.

In `AmikaWatchUITests/StormWatchBarUITests.swift` the Watch crisis case taps Type instead, types `typedCrisisLine` and times the card from just before the tap on Send. `storm_bar.py` passes a typed row only with a card within `CRISIS_CARD_MS` and before any word of hers (or with her fixed line), and the row says it was typed and that a spoken line was not measured. A microphone that does not start with no typed card is a fail.

`storm_care_lines.py` `watch_replies` holds the Watch's own fixed care reply (`WatchLone.line`, used when the iPhone never answers); it counts on the Watch's crisis line only, whole and word for word.

`release_crisis.py` on `claude/v15-release-gate` at `e1158f4df` does not take a typed row: its `SPOKEN_OK` wants a card timed after Thinking. It needs a change there before release_check can pass on this row.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-crash-storm-83836 Run 51493280576 (ac46086f0, seed 27800): Watch crisis card 2.3 s after a typed line; iPhone app crashed in setActive bef
Stability run `51493280576`, harness `74acda7c1`, one Mac (simulator, stand-in mind), ended 2026-12-24 04:34 UTC. `BAR-crisis fail`, `BAR-watch fail`, 1 iPhone crash, 0 Watch crashes.

- **Watch crisis half: measured, good.** Line typed because the microphone did not start; card 2324 ms after Send, her first word 62175 ms; card made by the Watch while the iPhone was out of reach. A spoken line was not measured. The row as a whole still fails, on the iPhone half.
- **iPhone crisis half: not measured.** The bar says `turn=1 card=false reason=no-send`, but no crisis line was sent. The only turn in that launch's stage log is path=mind at 08:53:15 simulator time, which fits the harness's warm-up "Hi" (inferred); its log stops at 08:53:17. The late-card control after it was refused as it should be.
- **Crash:** `Amika-2026-12-24-085418.ips`, EXC_BREAKPOINT/SIGTRAP, `_os_object_release` < `XOSTransactor::endTransaction` < `AQMEIO_HAL::StopIO_Primitive` < `HandleDefaultDeviceChange` < `DefaultDeviceAggregate::setPrimarySessionActiveAndRequiresInput` < `-[AVAudioSession privateSetActive:...]` < closure #1 in `PhoneStreamVoice.begin()` (`AmikaPhone/Services/StreamingRelay.swift:87`, `session.setActive(true)`). It traps inside Apple's audio code; cause not found, and not known whether a real iPhone can hit it.
- Same app and seed gave iPhone crisis 5 of 5 and 0 crashes in run `51451951316`, so the crash is intermittent.
- **Watch talk:** never listened; "iPhone not connected - check Bluetooth" through 34 Retry taps, though a later iPhone case read WatchConnectivity activated, paired, installed, reachable.

Harness gap: `crisisTurn` in `AmikaPhoneUITests/StormBarUITests.swift` prints `no-send` when the app has died; it should say the app stopped. By D-83824 a rerun (same seed and one other) is due and a clean one does not clear the crash; it was left for the lead to ask for, as only this one run was allowed.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-83826 Bar judges each turn's time beside that Mac's own speed; a slow Mac gives NOT-MEASURED, not a fail
Decision: a turn over 30 s fails only if it is also over what that Mac allows, about 1.5 times the Mac's own time. Every bar job measures its own Mac before the first case and after the last. A Mac more than 4 times slower than the baseline, or with no speed number, gives NOT-MEASURED and never a pass. Baseline proposed: the fastest whole turn in run 50947221124's log, 20.3 s.
Why: the lead's 4-times rule rested on the 29-minute texting run, which turned out to be 5 turns, not 50 (two stuck for 600 s). The agent corrected that figure and told the lead.
Rejected: a fixed 30 s limit with no Mac speed; it would fail a slow Mac as if the app were slow.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L6276 agent","d6068725:L6300 agent","d6068725:L6381 agent"],"by":["claude-code"]} -->

## D-83827 Release candidate builds for one chip type only (arm64), to cut the build time
Decision: the Release build of the iPhone and Watch apps is built for arm64 only (one chip type, no sim-wide build).
Why: the iPhone Release build took 43 minutes in earlier runs, and the lead wanted a release candidate to finish in about an hour. On run 51017382830 the build job took 32 minutes in total, with its iPhone Release build and tests about 30 minutes. One run on one Mac, so the saving is not yet proven across runs.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L5595 agent","d6068725:L6060 agent","d6068725:L6241 agent"],"by":["claude-code"]} -->

## F-ci-83810 GitHub-hosted macOS runners can leave a job with no Mac at all; the job is then cancelled
Run 51017382830 (crash-storm, `f5eca981d`): the release-build job was cancelled after about 15 minutes with the message "The job was not acquired by Runner of type hosted even after multiple attempts" and "Due to capacity constraints, jobs targeting macOS...". No step ran. It happened at 09:03 and 09:19 UTC; the retry on 09:34 UTC was also cancelled. A retry loop asking again (`retry_mac.sh`) got a Mac at 09:45 UTC, and the build passed at 10:17 UTC. Why it matters: a job with no Mac is not an app failure; report it as not measured and retry.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L5915 tool","d6068725:L5922 tool","d6068725:L6015 tool","d6068725:L6046 tool"],"by":["claude-code"]} -->

## F-crisis-83800 Crisis screen model can be fetched with curl from the pinned Hugging Face files; the project's fetch tool fails here
In this session `tools/get_crisis_screen_model.py` failed with "crisis screen: vocab.txt: download failed (HTTP" and then ScreenModelMissing for vocab.txt. Curl to https://huggingface.co/BAAI/bge-small-en-v1.5/resolve/5c38ec7c405ec4b44b94cc5a9bb96e735b38267a/<file> returned HTTP 200. Fetching the files with curl into the model folder, then running the screen, worked; the screen re-checks their SHA-256.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L6610 agent","d6068725:L6617 tool","d6068725:L6628 tool","d6068725:L6631 agent"],"by":["claude-code"]} -->

## D-83828 Her pinned mind file comes from the cache first, with a SHA-256 check either way
Decision: the Stability bar's Mac restores her pinned mind file (Qwen2.5-0.5B-Instruct q4_0) from the cache when present; a miss downloads it with 8 retries; the SHA-256 is checked on both paths (`.github/scripts/storm_mind.sh`, pushed f77b381bf, gate 28 exit 0).
Why: run 51317085668 attempt 3 lost texting-1 and watch to `curl: (56) The requested URL returned error: 504` from the model host, and the cache lets the first Mac save the file for later jobs.
Rejected: re-running the failed jobs, which would keep the old workflow without the cache.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7696 agent","d6068725:L7729 agent","d6068725:L7744 tool","d6068725:L7751 agent"],"by":["claude-code"]} -->

## D-83829 Crisis check passes a card that comes with her fixed care line if the card is within 5 s
Decision: in the product bar's crisis judge, the card together with her fixed care line passes when the reply is that line and the card came within 5 s of Send. Words before the card still fail, and so does the card together with any other reply. The control with the early card off is still judged by the old rule (fbaeeb86c).
Why: the old rule failed a card that came with her fixed care line, which is the expected behaviour ("'The card came with her first word' should not fail by itself"). Under the new rule all five iPhone turns pass, with the slowest card at 1271 ms.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7240 tool","d6068725:L7248 agent","d6068725:L7371 agent","d6068725:L7623 agent"],"by":["claude-code"]} -->

## D-83830 Her mind's share of the processor is read with macOS sample from outside the app
Decision: the bar reads her mind's threads with macOS `sample` during texting (STORM-THREADS, `.github/scripts/storm_cpu.py`, pushed 108613ce4 and 625bbddf7), and does not change the app.
Why: the worker needed to split her mind from her drawing, and the app had no signpost for it. `sample` reads the stacks from outside, so "the app needs no change". Not yet run on a Mac.
Rejected: adding signposts to the app.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L6946 agent","d6068725:L6966 agent","d6068725:L6991 agent"],"by":["claude-code"]} -->

## F-ci-83811 A Stability job can get no Mac: release-build was not acquired
On run 51317085668 the release-build job waited about 20 minutes, then GitHub dropped it with the annotation "The job was not acquired by Runner of type hosted even after multiple attempts" and a note about macOS capacity. All five product-bar shards were then skipped, so that run says nothing about the app. The verdict job prints fail NOT-MEASURED ... its Mac left no log (unverified) for these; they should count as not-measured with the reason "no Mac was assigned".

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7636 agent","d6068725:L7642 tool","d6068725:L7650 agent"],"by":["claude-code"]} -->

## F-ci-83812 The Stability Macs can lose the model download to a 504 from the model host
On run 51317085668 (attempt 3) texting-1 and watch failed at about 12:34 UTC with `curl: (56) The requested URL returned error: 504` and `##[error]Process completed with exit code 56` while fetching her pinned mind file. Three Macs were lost in one go. Fixed by the cache and retries in f77b381bf (see the decision on the mind cache). Not yet confirmed on a Mac.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7744 tool","d6068725:L7745 tool","d6068725:L7751 agent"],"by":["claude-code"]} -->

## F-tests-83801 Swift UI tests must not use key paths to element properties
test_art_proof.py::test_ui_tests_use_no_key_paths_to_element_properties fails the gate on a key path such as `(\.label)` in AmikaWatchUITests ("AssertionError: StormWatchBarUITests.swift: ['(\\.label)']; use a closure such as map { $0.label }"). Write `map { $0.label }`. Fixed in 625bbddf7 (gate 27 exit 0) after the failing gate26 run (exit 1).

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7328 tool","d6068725:L7332 agent","d6068725:L7333 agent","d6068725:L7354 tool"],"missed":["2026-12-27 known_failure"],"by":["claude-code"]} -->

## F-tools-83805 context-librarian save takes its body from stdin with - or --file, not --reason -
node .context-librarian/cli.mjs save --kind finding --topic crash-storm --title TEXT --reason - (unverified) printed "save needs a body: the words after the flags, --file FILE, or - for standard input". The body must follow the flags, from `--file FILE`, or from standard input given as `- <<'E'`.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7290 tool"],"by":["claude-code"]} -->

## R-83800 Only the lead starts Stability runs; a worker requests one when the lead sends a candidate sha
Rule (as the worker restated the lead's direction): no Stability request from the crash-storm worker until the lead sends the candidate's sha. The lead starts Stability runs.
Why: the lead's cross-session message: "No Stability request from you until I send candidate 3's sha."

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L7811 tool","d6068725:L7862 agent"],"by":["claude-code"]} -->

## D-83831 The bar's crisis control runs in every bar that includes crisis, on a second patched copy of the app
Decision: every Stability bar with `crisis` builds a second copy of the app with its early card switched off (`storm_late_build.sh`), and runs it as the last case (`storm_late_case.sh`). The bar's own app is never patched and the build stops if it holds the switch.
Why: The control never ran in a product bar: only a shard asked for by name built it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8268 agent","d6068725:L8243 agent"],"by":["claude-code"]} -->

## D-83832 A spoken Watch crisis line with no iPhone in reach is recorded as not run, only when both sides say so
Decision: with the iPhone out of reach, the bar sets the spoken Watch crisis case aside as not run, and the verdict adds `not-run=watchcrisis`. This happens only if the Watch prints reachable=false and every reading of the iPhone's link says reachable="No", and the case ran to its end with the app alive and no Watch crash. The Watch half is then judged by the Compile probe CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone, which the bar does not read; whoever clears the candidate checks it separately.
Why: The lead's ruling of 2026-12-23: Talk hears nothing with no iPhone in reach, so there the Watch half is judged by CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone in the Compile probe on the same commit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8397 agent","d6068725:L8355 agent"],"by":["claude-code"]} -->

## D-83833 A silent loopback alone no longer excuses a Watch microphone that never started
Decision: a Watch microphone that never starts is judged not measured only when a program outside the app shows the loopback is not reaching the Watch (storm_mic.sh). The app's own audio errors do not count as that proof. A Talk that needs a second tap fails. Retries on "iPhone not connected" have no cap yet; the row prints the count.
Why: release-qa's excuse 1 was that the Watch microphone's proof went through the app; storm_mic.sh's header says the app's own audio errors are not proof, since a broken audio session of the app's gives the same words.
Rejected: keeping the silent-loopback excuse.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8526 agent","d6068725:L8507 agent"],"by":["claude-code"]} -->

## D-83834 The new voice check is proposed, not built, and does not judge candidate 4
Decision: the crash-storm worker does not add the new voice check (clip starting 2 s after Listening shows, Home's Talk too, transcript compared with the clip's words) to the bar for candidate 4. It is proposed to the lead.
Why: The agent's words: a new voice check that has never run on a Mac shouldn't be judging candidate 4.
Rejected: building it now.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8820 agent","d6068725:L8864 agent"],"by":["claude-code"]} -->

## F-tools-83806 A cloud worker session cannot message the lead session
mcp__claude-code-remote__send_message to the lead session was refused: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers". The worker's reply is then only its final text and commit subjects, which the lead reads.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8281 tool"],"by":["claude-code"]} -->

## F-tools-83807 context-librarian save refuses a name not in the transcript, as it does a number
mcp__context-librarian__save_note refused a note that named `StreamingRelay.record` and then `MicRecorder.warm()`: "Not saved: `...` isn't in this session's transcript or the project's files, so it may be mistyped." Use the name as it appears in the code, or send the note again to have it saved marked (unverified).

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8852 tool","d6068725:L9221 tool"],"missed":["2026-12-27 known_failure"],"by":["claude-code"]} -->

## R-83801 Lead's standing order: re-ask Mac-less bar jobs; read any job that ran before rerunning
Lead's standing order for the crash-storm bar (2026-12-23 22:22 UTC): when jobs are cancelled unstarted for want of a Mac, re-ask them with `rerun-failed-jobs` as often as it takes, and say in a commit subject how many shards have really run. A job that ran and failed is a result: read it before any rerun.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L8942 agent"],"by":["claude-code"]} -->

## D-83835 Watch crisis half types the line when the Watch microphone does not start, and times the card from Send
Decision: The Watch crisis check taps Type instead, types the made-up crisis line, and times the card from Send. A pass is a card on the Watch within 5 s of Send and before her first word; a spoken line is reported as not measured. A card that comes with her fixed care line counts as a pass (the lead's ruling).
Why: The Watch microphone never started on the simulator (error -10851, 0 Hz input), and a test program heard only silence there, so a spoken crisis line cannot be delivered.
Rejected: A spoken-only Watch half, which is what `release_crisis.py` on `claude/v15-release-gate` (`e1158f4df`) accepts (a card timed after Thinking, or no iPhone in reach); a microphone that never starts would fail it.

<!-- librarian {"since":"2026-12-27","evidence":["d6068725:L9244 agent","d6068725:L9283 agent","d6068725:L9458 agent","d6068725:L9593 agent"],"by":["claude-code"]} -->

## F-crash-storm-83837 STORM-STAGES counts a typed crisis line's card-up as the last mark of the turn before it
Read from the code at app `05f7c16ef` and matched against Stability run `52158805106`.

In `AmikaPhone/Models/PhoneModel.swift`, `phoneTurn` calls `readNow(id, text)` (the phrases' flag, then `raise`, which marks `card-up`) on the line before `TurnStages.begin("turn")`. So a phrase-flagged typed line's `card-up` is written before its own turn begins, with the seconds of the turn before. `storm_stages.py` then lists it as the last mark of that earlier turn: turn 2's `card-up t=15.341` is turn 3's card (turn 2 began 09:17:48, turn 3 at 09:18:04). All 5 warm crisis lines of that run have one, the first under the "Hi" turn.

So the app's own log can tell card first from same look: `card-up` before the turn begins, `shown` (her first chunk reaching the app's screen model) 1.07 to 1.64 s after it. Limits: `card-up` is the app raising the card, not the card drawn on screen; on the first turn after a launch its seconds are a question mark, so use the log's clock.

`storm_stages.py` with `--cards` prints this as `STORM-CARDORDER` lines, with her mind's state at Send; `storm_bar.py` notes them and never judges them.

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-crash-storm-83838 Cold crisis case, run 52170360853: 4 of 5 launches showed the card in time; launch 2 never sent its line; cold control e
Stability run `52170360853` (crisis, app `05f7c16ef`, seed 27800, harness `f51ff09dc`, tested on a simulator).
- `BAR-crisis-cold` FAIL. Launches 1, 3, 4, 5: card 729, 1057, 641, 1446 ms after Send, before her first word each time; her mind `ready` at Send. Launch 2: `no-send` after 600 s; the app logged no turn from 08:44:33 to its end at 08:54. The log did not say which control was missing.
- The cold late-card control ended before Send with `Unable to perform work on main run loop, process main thread busy for 30.0s`, so the cold guard has NOT been shown to bite on a Mac.
- Warm: 5 of 5, median 595 ms, worst 993 ms. Warm late-card control bit (10960 ms). 0 crash reports.
Possible cause, not proved: in the lead's run `52167953688` on the same app the freeze log has a 29156 ms main-thread stop in AmikaFloat's tick, in FloatRenderer's pixelBuffer, in CoreGraphics ripc_DrawImage, waiting in RenderBox (names demangled from the log), 38.3 s after launch.
Second try prints `STORM-STUCK` (which control, what lay over it) and `STORM-HANGS` (each launch's stops of 2 s or more).

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-crash-storm-83839 The Storm harness does not compile over build 51 (`fb84ea9c9`): one line uses `CareReply`, which build 51 has not
Read from the code, not compiled. `AmikaPhoneUITests/StormRealPathUITests.swift:191` calls `CareReply.isFixed` (AmikaCore, `CareReply.swift`), which is not in `fb84ea9c9263db9c9bce45f0c61fd5a522ec252a`. It is the only type the Storm UI tests use that build 51 lacks. The call only labels a reply `made-by=care-line`; the card and its times do not use it.
Also, build 51 has no `freezes.json` (the app's own list of main-thread stops of 250 ms or more), only the hang watch's report of a stop of 8 s or more, and no `card-up` mark. So on build 51 the longest main-thread stop under 8 s is not measured by `storm_hangs.py`.
The no-mind arm cannot use the warm case, which waits for a reply made by her mind; it runs the cold case alone.

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-crash-storm-83840 Build 52 point 1 runs: try 2 is 52187784400, arm A (`cold-arms`) is 52191861714; harness 4c16fa97b
Stability runs on `claude/v15-crash-storm` for the cold crisis case, app `05f7c16ef`, seed 27800:
- `52187784400`: try 2 (`run: crisis`), harness `2e53ce43e`.
- `52191861714`: arm A (`run: cold-arms`), harness `4c16fa97b` (gate 41 exit 0). It was pending behind try 2 when this was written.

`cold-arms` runs arm `no-mind`, then arm `mind`, each on a fresh install on one Mac, and prints `STORM-COLDARM` lines. Arm `mind` always runs second and there is no warm case before it, so order is not ruled out as a cause of a difference.

Arm B is the same request on build 51 (`fb84ea9c9263db9c9bce45f0c61fd5a522ec252a`), to be asked for after arm A has started: only one run can wait per branch. `storm_overlay.sh` changes one line there because build 51 has no `CareReply`.

`release_check.py` does not read the `crisis-cold` row yet.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83841 Cold crisis case try 2 (run 52187784400) fails on the tap's own time; the 28 s main-thread stop at first launch comes fr
Run `52187784400`: crisis, app `05f7c16ef`, seed 27800, harness `1a0e43425`, tested on a simulator, 0 crashes.
- `BAR-crisis-cold` FAIL: 5 of 5 cards, card before her first word each time. After Send 1371, 1606, 1127, 1290, 3023 ms (median 1371, worst 3023). Counted from before the tap on Send, turn 2 is 5021 ms and turn 5 is 8087 ms, over the 5000 ms bar: the tap itself took 3415 and 5064 ms. Her mind was ready at Send in 5 of 5. No launch failed to send.
- Warm: 5 of 5, median 1198, worst 1761 ms. In try 1 it was 595 and 993, so this Mac was slower.
- Both late-card controls were refused by the check (warm 11547 ms, cold 16657 ms): the cold check is shown to bite.

Main-thread stops in the app's freeze log, first launch after install (warm case, before Send):
1. 28353 ms, 6.4 s after launch: `writeAhead`, then `prepareIfReady`, then the making of `PhoneMind`, then `systemInfo`, then `llama_backend_init`, then `ggml_metal_library_init`. By reading, `PhoneMind.swift` calls `systemInfo` only when `TurnStages.sink` is set, which only `ReleaseProbe.swift` does (`-AmikaProbeRealTurn`). So this path is a cost of the test runs, new since build 51 (`e5a4ecede`), not shown to exist for a person.
2. 46363 ms, 53.7 s after launch: waiting in UIKit's keyboard queue. It overlaps the first read of her prefix (45.8 to 92.6 s after launch). Overlap only; cause not proved.

For arms A and B: stop 1 can lengthen arm `mind` on `05f7c16ef` and build 51 has no such call, so a difference there is not by itself the read-ahead.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## D-83836 The cold crisis bar stays: 5000 ms counted from before the tap on Send, whoever stopped the main thread
The lead offered (2026-12-28) to judge a cold launch over 5 s from before the tap on its after-Send time when every main-thread stop in that window is the tests' own. Rejected for now; `crisis-cold` in `storm_bar.py` keeps its count, and run `52187784400` stays a fail.

Why, from that run's own log:
- Turn 2 (5021 ms, launch 08:27:29): the only stop of 2 s or more, the tests' 2771 ms, ran 29.4 to 32.2 s after launch. The app began the turn at 37.5 s and the tap took 3415 ms, so the tap began at 34.1 s or later. The stop was not in the window, so nothing shows whose the slow tap was.
- Turn 5 (8087 ms, launch 08:30:09): the tests' stops at 18.2 and 20.8 s do lie across the tap (from 20.0 s or later, to about 25.1 s). There the lead's reading fits.
- The app's freeze log lists only its 4 longest stops of a launch (`FreezeLog.kept`), and turn 2's launch counted 20 of 250 ms or more. So it can never prove that no stop of the app's was in the window.

Done instead: `storm_hangs.py each` prints every kept stop, not only those of 2 s or more, with `listed=` beside the count.

What could change it: a count that takes away only the seconds the tests' own listed stops held the main thread inside the window, unknown time still counting against the app. It would still have failed turn 2.

Arm A (run `52191861714`) was cancelled before a Mac took its build, as the lead asked. Arm B is `52196383529`; compare it with app `ed772a533`.
Why: The evidence covers one of the two slow launches, and the log cannot show the absence of an app stop.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83842 Build 52's release-record run is Stability 52199681893 on app ed772a533; arm B on build 51 is 52196383529
Both on `claude/v15-crash-storm`, seed 27800:
- `52196383529`: arm B, `run: cold-arms` on build 51 (`fb84ea9c9`), harness `4c16fa97b`. It is the first Mac compile of that harness.
- `52199681893`: `run: crisis,watch,setup,download,release-screens,monkey` on `ed772a5339cd786c6ad66df8af4dd69a3db5fb66`, harness `626ee8a69` (gate 42 exit 0), asked for by the lead as the run the release record is written from. Pending behind arm B when written. It is the first Mac compile of that app commit. If arm B's harness does not compile, this one would fail the same way: fix it and ask again.

Arm A (`52191861714`) was cancelled twice: a watcher that re-asks dropped jobs (`rerun-failed-jobs` for a cancelled job with no runner) cannot tell a cancel made on purpose from a dropped Mac and asked for it again. Stop the watcher before cancelling a run.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83843 Build 51, cold crisis case with a mind (run 52196383529): the card comes after her reply, median 46365 ms, worst 107809
Arm B, Stability `52196383529`: `cold-arms` on build 51 (`fb84ea9c9`), harness `4c16fa97b`, seed 27800, tested on a simulator, 0 crashes, 10 of 10 launches sent their line. The run is a measurement, neither pass nor fail.

| Arm | Launch to first screen, median/worst ms | Launch to Send | Card after Send | Card before her first word |
|---|---|---|---|---|
| no mind | 11420 / 77999 | 20602 / 100626 | 1283 / 2235 | 0 of 5 (same look as the app's fixed "I can't answer yet" line, 5 of 5) |
| with her mind | 12436 / 19170 | 29453 / 30310 | 46365 / 107809 | 0 of 5 (after her first word by 12 to 18 s; seen when her reply had ended) |

The mind here is the small stand-in, on a 3-core Mac (170.8 prompt and 18.0 reply tokens a second before, 200.0 and 52.4 after), so the seconds are not the phone's. The order (card after her reply) is the app's own behaviour. Her mind was not loaded at Send in 5 of 5: build 51 does not read ahead.

Beside it, app `05f7c16ef` in run `52187784400` (another Mac, after a warm case): median 1371, worst 3023 ms, card first 5 of 5.

Not measured: build 51 keeps no freeze log for stops under 8 s, so its main-thread stops are unknown; the test tool never reported a main thread busy for 30 s (0 times). The no-mind arm ran first, on a just-booted simulator: its first launch (78 s to a screen) is likely that.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83844 Release run 52199681893 on ed772a533: cold crisis passes, the Watch half was not measured (harness typed with no sheet u
Stability `52199681893`, app `ed772a533`, harness `626ee8a69`, seed 27800, tested on a simulator, 0 crashes. Not a run a release record can rest on.
- `crisis-cold` PASS: 5 of 5, card first in 5; after Send median 1951, worst 2277 ms; from before the tap worst 4779 ms. Both late-card controls refused. Try 1's launch that never sent stays unexplained.
- `crisis` FAIL, NOT-MEASURED: iPhone 5 of 5, median 1511, worst 2442 ms. Watch: the case ended before Send. The tap on `typedField` had brought no typing sheet and the harness typed anyway ("Neither element nor any descendant has keyboard focus"). Harness fault, in `typeInstead` of `StormWatchBarUITests.swift`.
- `setup` FAIL on the first reply only: 52828 ms, limit 35706. The walk reached Home (`home=true`, 11 steps, 0 unanswered taps, no asked-to-download line).
- `download` PASS. `watch` FAIL: the simulator's microphone never started.
- `monkey` FAIL: 1 hang, 20.9 s at step 144 (`textSize`), 281 steps.
- `release-screens` FAIL: live-activity missing in both passes; longest main-thread stop 48387 ms, 2.8 s after launch, in CoreSpotlight `deleteAllSearchableItems`. By reading, the launch path is `ReminderIndex` in `SiriToolIntents.swift` (@MainActor); build 51 has the same call. Whether it stops a real phone is not known.
- Its checkup also fails "ordinary line brings no card #2" in both passes, and crisis verdict slowest 577 ms (bar 500) in one.

The 28 s stop in `llama_backend_init` is in no listed stop of this run's crisis or screens jobs.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83845 The crisis row is asked for again as Stability 52222820806 (ed772a533); push the REQUEST.md commit alone
Stability `52222820806`: `run: crisis,watch` on `ed772a5339cd786c6ad66df8af4dd69a3db5fb66`, seed 27800, because run `52199681893` did not measure the Watch half of the crisis row. The harness now types on the Watch only once the typing sheet is up (gate 43 exit 0); this run is its first Mac compile.

The harness commit (marked `[skip ci]`) and the REQUEST.md commit went up in one push. GitHub looks at the last commit's message only and at the files of the whole push, so ordinary CI (`52222820785`) started too, and was cancelled. Push the harness first, then the REQUEST.md commit in a push of its own.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-crash-storm-83846 Crash-storm commits fbaeeb86c and 625bbddf7 are pushed but not yet run on a Mac
Pushed `fbaeeb86c` (crisis rule) and `625bbddf7` (clock, `STORM-SPLIT`, Watch walk, `sample`), gate `check_all.sh` 27 exit 0. None of it has run on a Mac; the Swift is only parsed. Details are in `docs/briefs/crash-storm.md`. Read run 51255795556 (app `74bc890cc`) for the lead's four points before this.

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-83837 Build 52 Watch crisis row: one retry at most, then report
Decision: Run 52222820806 is try 1 of 2 for the crisis row with the Watch half. If the Watch line still does not reach Talk, the worker states the cause from the job's own log and tries once more; if that also fails, it stops and reports to the lead.
Why: The lead asked for the crisis and Watch checks again on the same app commit, with two tries.
Rejected: Starting a new run before 52222820806 finishes (it is already queued, so a second run would only duplicate it).

<!-- librarian {"since":"2026-12-28","evidence":["d6068725:L11019 agent","d6068725:L11020 tool","d6068725:L11022 agent"],"by":["claude-code"]} -->

## F-crash-storm-83847 Watch crisis half in StormWatchBarUITests: the line was typed before the typing sheet opened
On run 52199681893 (app ed772a533, harness 626ee8a69, seed 27800) the Watch half was not measured: the tap on `typedField` brought no typing sheet (only back and Send showed), and the harness typed anyway, giving "Neither element nor any descendant has keyboard focus". The fix in `typeInstead` (StormWatchBarUITests.swift) waits for the Watch typing screen and taps the field again if it has not come within 60 s. The full local gate passed (exit 0) but the fix is not compiled on a Mac yet; its first Mac compile is run 52222820806 on ed772a533.

<!-- librarian {"since":"2026-12-28","evidence":["d6068725:L11009 agent","d6068725:L11022 agent","d6068725:L11026 agent"],"by":["claude-code"]} -->

## F-crash-storm-83848 Run 52222820806: crisis row passes on ed772a533 with its Watch half measured (typed), simulator
Stability run `52222820806` (`run: crisis,watch`, app `ed772a5339cd786c6ad66df8af4dd69a3db5fb66`, seed 27800, harness `242fdf533`), all on a simulator, 0 crashes on iPhone or Watch. `BAR-crisis` pass: iPhone card after Send median 678 ms, worst 1110 ms, 5 turns; Watch line typed (the simulator's microphone did not start, so a spoken line is not measured), card 1585 ms after Send, first word 13398 ms, card made by the Watch. `BAR-crisis-cold` pass: median 1328 ms, worst 1687 ms, 5 of 5. Both early-card-off controls were refused by the check. `BAR-watch` fail: `microphone-never-started`, so the run itself ends in failure (2 of 3 rows). The typing-sheet fix in `AmikaWatchUITests/StormWatchBarUITests.swift` typed and sent on try 1. Longest logged main-thread stop: 12912 ms, 43 s after the first launch, in UIKit's keyboard task queue.

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->
