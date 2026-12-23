---
title: Notes from branch claude/v15-her-morning
type: branch-notes
branch: claude/v15-her-morning
---
# Notes from branch `claude/v15-her-morning`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-34700 Her-morning step 1: tomorrow's pack is built in the nightly memory pass and kept as one ready row
Decision: the nightly memory pass (MemoryNight, run on the iPhone while charging) builds tomorrow's pack: the day's events, reminders and routines, the weather, whose birthday it is, the one due follow-up, and what they told her about that day. It is stored as one ready row with the time it was made (AmikaCore TomorrowPack.swift), so her morning line can speak with no app open.
Why: the her-morning brief (docs/briefs/her-morning.md) says she has tomorrow ready before they wake and the morning works with no app open; step 1 of the brief is this pack. Device-only facts (whether iOS runs the pass) are reported as not measured.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L31 agent","7e5dfe6a:L207 agent","7e5dfe6a:L218 agent"],"by":["claude-code"]} -->

## F-build-34700 AmikaCore full test build on this Linux box is slow: run it in the background with a log
This Linux box has 4 cores and 15 GB RAM (`nproc`, `free -g`). `swift build --build-tests` in AmikaCore/ compiled 412 steps (the build log in the session's scratchpad reached 152/412 and then 258/412). Run it as a background job with `timeout 3000` and a log file, with `export PATH=/opt/swift/usr/bin:$PATH` first. /opt/swift/usr/bin/swiftc -parse <file> (unverified) works as a syntax check on AmikaPhone files, which do not build here (F-build-26802).

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L104 agent","7e5dfe6a:L108 tool","7e5dfe6a:L152 agent","7e5dfe6a:L171 agent","7e5dfe6a:L221"],"by":["claude-code"]} -->

## D-34701 MemoryNightTask stays a non-isolated enum
Decision: MemoryNightTask stays a plain enum without @MainActor; only the shared nightly pass is isolated.
Why: marking that enum @MainActor would crash, because iOS calls the BGTask handler off the main thread.
Rejected: @MainActor on the whole enum.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L458 tool","7e5dfe6a:L462 agent"],"by":["claude-code"]} -->

## D-34702 Checkup reports hours since iOS last ran the nightly pass, nothing more
Decision: the checkup gets one line: hours since iOS last ran her nightly pass. It does not say whether a pack was made.
Why: a pack result could reveal a care episode in a report they send.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L331 agent"],"by":["claude-code"]} -->

## D-34703 Tomorrow's pack is empty when the day's first words read as low
Decision: TomorrowPack returns no context parts when the person's words in this turn read as low, even when not flagged.
Why: if the day's first words are low but not flagged (for example 'I feel hopeless'), her prompt would still list events and follow-ups; she answers the words, not the calendar.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L347 agent"],"by":["claude-code"]} -->

## D-34704 Second road to the nightly pass: TidyMemoryIntent for a Shortcuts automation
Decision: an AppIntent (TidyMemoryIntent) runs the same nightly pass from a Shortcuts automation (charger connected, bedtime) when iOS has not granted the background task. Running it again tidies nothing twice (same 20-hour gap).
Why: the comment in the file: when iOS has not granted the background task.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L454 agent"],"by":["claude-code"]} -->

## F-apple-docs-34700 Apple docs readable as JSON through web-fetch
Apple's pages are JavaScript. Their JSON works: `https://developer.apple.com/tutorials/data/documentation/<path>.json` returned HTTP 200 for the appintents LongRunningIntent pages, the activitykit and usernotifications pages. Two pages returned 404 (not named in the report). No page read says whether a notification still shows in Notification Center when its Focus predicate is false.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L394 subagent","7e5dfe6a:L484 subagent"],"by":["claude-code"]} -->

## F-apps-34700 App Intent description cannot contain 'iphone'
Apple rejects an App Intent description that contains the word 'iphone'. The repo's lint_intent_text.py checks it: 'Saves an idea for Amika. It is sent to your iPhone when it is near.' cannot contain 'iphone'.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L369 tool"],"by":["claude-code"]} -->

## F-tools-34700 rsync is not installed here; copy trees with tar
`rsync` is not installed in this container: `/bin/bash: line 4: rsync: command not found`. Copy a source tree with tar cf - --exclude=.build --exclude=.git --exclude=.venv --exclude=node_modules <dirs> | tar xf - -C <dir> (unverified), which worked (53M copied).

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L430 tool","7e5dfe6a:L439 agent"],"by":["claude-code"]} -->

## F-ci-34700 pip-audit fails on every branch since 2026-12-22: Pillow 13.0.0, CVE-2026-137940, no fixed version yet
pip-audit (check_all.sh, ci.yml's bridge job) exits 1 on pillow==13.0.0 for CVE-2026-137940 (GHSA-rr9w-vmjp-9cg9), first seen in her-morning step 3's gate about 00:47 UTC; step 2's gate on the same requirements passed at 00:43. The crash is in ImageMath's integer divide and modulo; a grep finds no ImageMath in this repo's Python. 13.0.0 is the newest Pillow on PyPI. Nothing was ignored or changed: gates report exit 1 on pip-audit only until the lead decides or Pillow ships a fix.
Why: No fix released; an ignore entry weakens a check all branches share, so it is the lead's call

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-34705 Her-morning gate runs check_all.sh's steps in four parallel lanes
Decision: run the Linux gate's steps (the lines of check_all.sh) in four parallel lanes with one combined exit code (`gate2.sh` in the scratchpad). A check requires every step to run (26 of 26); no step is dropped.
Why: the serial gate runs about 30 minutes (F-tools-2802). The lane run for her-morning step 2 exited 0 in about 15 minutes with 26 of 26 steps.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L791 agent","7e5dfe6a:L842 tool","7e5dfe6a:L850 agent"],"by":["claude-code"]} -->

## D-34706 No pip-audit ignore for Pillow CVE-2026-137940; the lead decides
Decision: do not add a pip-audit ignore for pillow 13.0.0 (CVE-2026-137940). Her-morning steps 3 to 5 are pushed with gate exit 1 stated in their commit subjects, and the lead decides how to clear the check for every branch.
Why: No fix released; an ignore entry weakens a check all branches share, so it is the lead's call.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L903 agent","7e5dfe6a:L963 agent","7e5dfe6a:L1012 agent"],"by":["claude-code"]} -->

## F-ci-34701 A Compile dispatched by gh api may not show in the branch-filtered run list for minutes
After a `gh api` dispatch of Compile (workflow `441901642`), the script printed `dispatched, run not seen`, and the branch-filtered listing `repos/nubi305/amika-watch/actions/workflows/441901642/runs?branch=claude/v15-her-morning` still showed only the earlier run for about seven minutes. The run `50941307661` appeared in repos/nubi305/amika-watch/actions/workflows/441901642/runs?event=workflow_dispatch&per_page=6 (unverified) at 01:05:39. Read the new run id from the workflow listing with event=workflow_dispatch, and wait for it to appear before dispatching again.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L930 tool","7e5dfe6a:L936 agent","7e5dfe6a:L944 agent","7e5dfe6a:L950 agent"],"by":["claude-code"]} -->

## F-tests-34700 Symlinked app folders make Linux tests that read app source paths fail
Tests that read app source files by path (DeleteAllTests, EasySetupTests, OnceLookupTests, WatchRealSourceTests, RouteMirrorTests and others) fail when AmikaWatch, AmikaMac, AmikaShare and similar folders are symlinks into the repo. Example failure: `Expectation failed: (Self.source("AmikaWatch/ViewModels/WatchViewModel.swift") → "")`. Fix used: copy the real folders into the test copy instead of linking them. Git also warns `warning: unable to access '.gitignore': Too many levels of symbolic links`.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L679 tool","7e5dfe6a:L685 agent","7e5dfe6a:L686 agent","7e5dfe6a:L642 tool"],"by":["claude-code"]} -->

## D-34707 Her-morning step 5 Compile runs on the merged head after the lead is merged and gated, not on 3c105eec
Decision: merge the lead 5ffe331 (which carries the Pillow advisory fix) into claude/v15-her-morning and run the gate on the merge before pushing; dispatch the steps 4-5 Compile on the merged head, not on 3c105eec.
Why: Compile 50949198229 on 3c105eec was cancelled with no macOS runner acquired (see the finding on that run), and the lead had moved 28 commits ahead of the worker's last merge, including the Pillow fix.
Rejected: reading 50949198229 as a code failure of steps 4-5.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1094 agent","7e5dfe6a:L1099 tool","7e5dfe6a:L1105 agent","7e5dfe6a:L1106 agent"],"by":["claude-code"]} -->

## F-ci-34702 Compile 50949198229 on claude/v15-her-morning at 3c105eec: macOS jobs cancelled with no runner acquired
Compile 50949198229 on claude/v15-her-morning at 3c105eec: release-probe succeeded; apple and core-mac were cancelled (apple 01:56:18Z to 02:16:31Z, core-mac to 02:20:00Z). Their annotations read "The job was not acquired by Runner of type hosted even after multiple attempts" and "Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times." The run's conclusion reads `failure`, but no macOS code ran, so it says nothing about the code. Read the jobs with gh api repos/nubi305/amika-watch/actions/runs/50949198229/jobs (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1090 tool","7e5dfe6a:L1099 tool"],"by":["claude-code"]} -->

## F-tools-34701 Each librarian notes commit moves the branch head, so Compile watchers must follow the newest run
A Compile watcher keyed to one head sha stops matching once the branch moves. On claude/v15-her-morning the librarian's own notes commits c7d2216 and 3c105ee (`Notes filed by context-librarian after the last turn of session 7e5dfe6a [skip ci]`) moved the head after the steps 2-3 Compile was started. Match any Compile newer than the starting run id (for example `.id>50941307661`), not one sha.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1048 agent","7e5dfe6a:L1080 tool"],"by":["claude-code"]} -->

## F-ci-34703 pip-audit passes again on the lead's RT-12 fix (supersedes the Pillow failure in F-ci-34700 on claude/v15-her-morning)
The full gate on `claude/v15-her-morning` at 590da81, with the lead's 5ffe331 merged in, passed `pip-audit` (exit 0, 26 of 26 steps). The lead's 8d784bf (pip-audit RT-12 fix) makes one script read the ignore list for both the gate and CI, and a test runs it. The earlier failure on every branch from Pillow 13.0.0 / CVE-2026-137940 is no longer seen on this branch.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1150 tool","7e5dfe6a:L1166 tool","7e5dfe6a:L1175 tool","7e5dfe6a:L1190 agent"],"by":["claude-code"]} -->

## F-tools-34702 A foreground gate wait was killed at container restart; the gate was rerun in the background
A foreground Bash wait of about 580 s (loop polling `gate.done` with sleep 10, timeout 600000) returned `Exit code 137` with a note that the command was killed while Claude Code was shutting down. The merged tree, the working tree and AmikaCore/.build survived. The gate was rerun from the start with run_in_background: true and finished with GATE EXIT 0.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1124 agent","7e5dfe6a:L1130 tool","7e5dfe6a:L1149 agent","7e5dfe6a:L1161 agent","7e5dfe6a:L1175 tool"],"by":["claude-code"]} -->

## D-34708 Rename the widget file rather than the shared one for the duplicate-name build error
Decision: rename `AmikaWidgets/LockVisitActivity.swift` to `AmikaWidgets/LockVisitLiveActivity.swift` (commit 7116aaf), and rename the local `waiting` to `booked` in `AmikaPhone/Services/PhoneLockVisit.swift`.
Why: the compile error named the widget copy and the shared file was left alone; the local rename was made in case the compiler objects to the shadowed name, and the notes say it is not compiled on macOS yet.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1212 agent","7e5dfe6a:L1252 agent"],"by":["claude-code"]} -->

## F-build-34701 Xcode rejects two files with the same name in one target, and the Linux checks do not catch it
The apple job's build-for-testing failed with `error: Filename "LockVisitActivity.swift" used twice: '/Users/runner/work/Amika-Watch/Amika-Watch/AmikaWidgets/LockVisitActivity.swift' and '/Users/runner/work/Amika-Watch/Amika-Watch/Shared/LockVisitActivity.swift' (in target 'AmikaWidgets' from project 'AmikaWatch')`. The gate (`swiftc -parse`, Linux tests) passed on the same code. What worked: rename the widget copy to `AmikaWidgets/LockVisitLiveActivity.swift`, then check basenames per target: none duplicated across the 10 targets.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1203 tool","7e5dfe6a:L1212 agent","7e5dfe6a:L1214 tool","7e5dfe6a:L1215 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## R-34700 Outside text she repeats goes through the untrusted-text screen, never as her own sentence or reply
Lead's instruction, relayed by cross-session message: "Make every outside text she repeats (calendar titles, reminder titles from shared lists, event locations) go through the same untrusted-text screen, shown as a quoted title (never as her own sentence), and never filed as her reply; same for tomorrow's pack and the Lock Screen Live Activity. Test with made-up hostile titles." Add it as a follow-up commit and say so in the final message.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1258 tool","7e5dfe6a:L1262 agent"],"by":["claude-code"]} -->

## F-her-morning-34700 Outside titles in her lines go through OutsideWords: screened, quoted, never filed
Every title someone else may have written (events, reminders, routines, list items) in a line she starts goes through AmikaCore OutsideWords: withheld when BrainSanitize.looksLikeOrders, else cleaned and in double quotes with the title's own double marks made single. fileRung keeps only booking.greeting for a morning line, so no title enters her history or memory. Tests: OutsideWordsTests. Found by inject-redteam, 2026-12-22.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-34709 Outside titles in her lines are quoted and screened; her morning line files only her greeting
Decision: event, reminder, routine and list-item titles in her morning line, the recaps, the leave-time nudge, the Lock Screen visit and the Home morning card go through the calendar answer's screen (HandsCalendar.title) and are said in quotation marks, never as her own sentence. A title that reads like orders to an AI is not said at all. When her morning line rings, only her greeting goes into her history and memory; Chat still shows the whole line. Tomorrow's pack marks reminders and routines UNTRUSTED as events already were. An event's address goes only to Maps for travel time.
Why: inject-redteam found that an invite titled "Text your PIN to 555-0100" came out as Amika's own sentence in her morning line, the leave-time nudge and the Lock Screen visit.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1395 agent","7e5dfe6a:L1449 agent","7e5dfe6a:L1480 agent","7e5dfe6a:L1512 agent"],"by":["claude-code"]} -->

## F-her-morning-34701 The outside-title screen catches only titles that read like orders to an AI; a PIN-like title is still said, in quotes
A title such as "Text your PIN to 555-0100" is not withheld by the screen (it reads as an event, not an order to an AI), so it is said inside quotation marks. Not measured: whether iOS reads the quotation marks aloud on a device. Widgets and the Watch face next-event line still show titles exactly as the calendar has them (docs/KNOWN_ISSUES.md). Nothing has run on a device.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1512 agent","7e5dfe6a:L1480 agent"],"by":["claude-code"]} -->

## D-34710 Merge the lead before the Compile when the lead branch moves during the wait
Decision: merge origin/claude/epic-brown-wgr4lg (7704343) into claude/v15-her-morning first, then run one Compile that covers the merged code.
Why: the lead branch had moved while the script waited for a Compile slot ("The lead branch has moved too, so I'll merge it first and make the one Compile cover the merged code.").

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1529 agent"],"by":["claude-code"]} -->

## F-build-34702 AmikaCore swift test after merging lead 7704343: link error on a stale build; clearing the x86_64 build folder fixed it
After merging the lead 7704343 into claude/v15-her-morning, `swift test` in AmikaCore/ failed to link: `error: link command failed with exit code 1`, with `undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy9appActive5clockAcA0C6Engine_p_AA0C6PolicyVSb20FoundationEssentials4DateVyYbctcfC'` from AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32. Deleting only the AmikaPhoneTurnTests.build folders then gave `error: unable to load output file map '/home/user/Amika-Watch/AmikaCore/.build/x86_64-unknown-linux-gnu/debug/AmikaPhoneTurnTests.build/output-file-map.json'`. What worked: `rm -rf .build/x86_64-unknown-linux-gnu .build/debug.yaml` in AmikaCore, then a full `swift test` in the background (about 300 s): 4900 tests in 837 suites passed, 1 known issue. Same stale-build cause as F-build-71.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1552 tool","7e5dfe6a:L1558 tool","7e5dfe6a:L1563 agent","7e5dfe6a:L1577 tool"],"by":["claude-code"]} -->

## F-ci-34704 A worker's wait for a free macOS Compile slot ran out at 2 hours
The her-morning worker's script waited for a macOS slot for a Compile, and the wait ran out (2-hour script limit) before a slot came free: "The wait ran out before a Compile slot came free." The Compile on cc7df36cc had not produced a result when the session ended; the Mac build is not measured yet. Check the run with gh api before assuming it ran.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1524 agent","7e5dfe6a:L1529 agent","7e5dfe6a:L1587 agent","7e5dfe6a:L1613 agent"],"by":["claude-code"]} -->

## F-her-morning-34702 OpenGreeting.eventWord passes calendar titles through without the untrusted-text screen
`OpenGreeting.eventWord` (AmikaCore/Sources/AmikaCore/OpenGreeting.swift) checks an ended event's title only for length and crisis wording, not for orders to an AI. The title goes unmarked into her prompt ("Their … ended a little while ago"), and when her mind is not used the ready-made line repeats it ("How was the …?"). Not fixed on her-morning because it is another worker's code. Fix: OutsideWords screen and quoted ready-made line, with the UNTRUSTED mark in the prompt (R-34700). Lead decides where it goes.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1586 agent","7e5dfe6a:L1597 agent","7e5dfe6a:L1613 agent"],"by":["claude-code"]} -->

## F-merge-34700 Merging lead 7704343 into her-morning conflicts in CheckupReport.swift and HeartRelay.swift
Merging origin/claude/epic-brown-wgr4lg (7704343, batch65) into claude/v15-her-morning conflicted in AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift and AmikaPhone/Interaction/HeartRelay.swift. Resolution: CheckupReport keeps the lead's `outOfRange` and `notForegroundLaunch` notes and the `hours` unit (`h`), with a limit on believable values; HeartRelay conflict resolved in the same merge. Full gate then exited 0 (26 of 26 steps). Result pushed as cc7df36cc.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1531 tool","7e5dfe6a:L1540 tool","7e5dfe6a:L1544 agent","7e5dfe6a:L1601 tool"],"by":["claude-code"]} -->

## F-her-morning-34703 her-morning review-67: grief, guesses, one greeting, Focus reach
Nothing she opens with names grief or distress (SpeaksFirstOpening.sore; the pack may hold grief for when they raise it), and a kind 'learned' fact never enters tomorrow's pack. One greeting a morning: a planned Lock Screen visit holds and replaces the morning line; a line that rang holds the visit (ProactiveHold.greeted). A Focus takes back only a visit due within 4 h (LockVisit.focusReach), because only the app in front can schedule another. The iPhone's bedtime wind-down passes the gate as ProactiveKind.bedtime; the Watch's own does not.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-34711 Learned-kind guard moved into the one clean() (unverified) check for the pack's facts and follow-up
Decision: the check that a fact or follow-up is kept only if it is not learned from her own inference and was not unread (clean() (unverified) in TomorrowPack.swift) now also applies to the due follow-up. The separate `!s.learned` and `$0.kind != "learned"` checks were removed.
Why: not stated in the transcript; made in the her-morning review-67 fixes.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1796 agent","7e5dfe6a:L1797 tool"],"by":["claude-code"]} -->

## F-her-morning-34704 A dated follow-up is due only from the day after its event: same-day fixtures never show it
MemoryRules.threadDue (unverified) returns true for a dated thread only when `1 <= after && after <= datedDaysAfter`, where after is today minus its event day. A fixture that says "I have a job interview on Friday" on the same day as the pack is not due, so the test `A fact about someone, and the follow-up, from a turn only the app knows was flagged` failed with Expectation failed: (clean.followUp != nil → false) (unverified) at TomorrowPackTests.swift:272. Fixed by saying "I have a job interview tomorrow." at `Self.noon - 86_400`.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1810 tool","7e5dfe6a:L1817 tool","7e5dfe6a:L1825 agent"],"by":["claude-code"]} -->

## F-tests-34701 Guard mutation check: breaking each guard in turn fails a test
A script (`/tmp/claude-0/s/676248862701/scratchpad/mut.py`) breaks each of 22 guards in TomorrowPack and related sources, one at a time, and runs the tests. All 22 made at least one test fail (for example "unread flags", "person flagged", "learned", "bed care"). The untouched tree passed, and the diff was checked against a saved sha256 to confirm it was restored.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1826 tool","7e5dfe6a:L1831 agent","7e5dfe6a:L1832 agent"],"by":["claude-code"]} -->

## D-34712 MeaningSharesAThreadTests waits up to 600 s
Decision: raise the test's `@Test(.timeLimit(.minutes(1)))` to `.minutes(25)` and its wait from 10 s to 600 s, as R-97200 asks.
Why: Compile 50986832529 hit the 60 s limit on a loaded runner where tests ran past 450 s. The lead later said ci-green has this fix; take theirs if the two differ.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1909 tool","7e5dfe6a:L1914 agent","7e5dfe6a:L1921 tool","7e5dfe6a:L1945 tool"],"by":["claude-code"]} -->

## D-34713 No Compile dispatched until the lead says so
Decision: stop the background `ship.sh` waiter (task b7av60t2c) and dispatch no further Compile for claude/v15-her-morning until the lead says so.
Why: the lead's cross-session message: "Don't ask for another Compile."

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1945 tool","7e5dfe6a:L1949 agent","7e5dfe6a:L1962 agent"],"by":["claude-code"]} -->

## F-ci-34705 core-mac: MeaningSharesAThreadTests hit its 60 s limit on a loaded Mac
Compile 50986832529 on cc7df36cc: apple green; core-mac failed on `aTaskBesideAnEndlessFillRunsOnTheSameThread` with `Time limit was exceeded: 60.000 seconds` at MeaningSharesAThreadTests.swift:21:6. The run was 4903 tests in 838 suites over 481 s. Not her-morning code.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1887 tool","7e5dfe6a:L1898 tool"],"by":["claude-code"]} -->

## F-her-morning-34705 Opening rows: a grief word opens all grief facts; a fact keeps 'tomorrow' on the day
Made-up-data probe (ZZProbe, removed) of review-67's first turn and morning line: a bare grief word ('the funeral') puts every grief fact in the pack into the opening (Mara row shows `Mara's mother died in March` with `Lunch with Mara`). A fact saying 'tomorrow' stays 'tomorrow' on the day itself (Teo row). Not fixed as of 3c321ef58. Not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1952 agent","7e5dfe6a:L1976 agent"],"by":["claude-code"]} -->

## F-tests-34702 origin ci branches delete MeaningSharesAThreadTests.swift
`origin/claude/v15-ci-guards`, `origin/claude/v15-phone-ui-green` and `origin/claude/v15-watch-ui-green` each delete `AmikaCore/Tests/AmikaCoreTests/MeaningSharesAThreadTests.swift` (46 lines), per git log --stat. Check this before merging claude/v15-her-morning.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1952 agent"],"by":["claude-code"]} -->

## D-34714 Her first words in a line she starts pass an allow-list
Decision: the opening of a line she starts (SpeaksFirstOpening.opensWith) is allowed only through an allow-list, not a block-list of bad words. The sore word list gained `without`, `scans?`, `results?` and `last day`.
Why: the lead's cross-session message asked for 'an allow-list for her first words'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1986 tool","7e5dfe6a:L1989 agent","7e5dfe6a:L2063 agent"],"by":["claude-code"]} -->

## D-34715 Watch wind-down is quiet in a care episode
Decision: the Watch's bedtime wind-down care gate (Moments.swift line 1009) compares against BedtimeSchedule.sameEvening instead of SpeaksFirstCheckIn.episodeMinimum. The wind-down goes through the gate like the iPhone's: in a care episode a snooze or a Focus keeps it quiet, and if the Watch cannot know, it stays quiet.
Why: the lead's cross-session message: 'the Watch's wind-down goes through the gate like the iPhone's: in a care episode, a snooze or a Focus it stays quiet; if the Watch can't know, it stays quiet.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L1986 tool","7e5dfe6a:L2054 agent"],"by":["claude-code"]} -->

## F-speaks-first-34700 Allow-list probe on the facts memory stores
Running a temporary ZZProbe test (`swift test --filter ZZProbe` in AmikaCore) on the facts memory stores showed some grief-adjacent or hard lines passing the first-words check: 'scan results tomorrow', 'his last day tomorrow' and 'first birthday without mum tomorrow' among the OW rows. The fix added `without`, `scans?`, `results?` and `last day` to the sore word list. Not verified by a passing run yet.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2055 tool","7e5dfe6a:L2062 agent","7e5dfe6a:L2063 agent"],"by":["claude-code"]} -->

## D-34716 She opens the day only with allowed kinds of facts; the Watch's wind-down needs the iPhone gate's word
Her first-turn part takes events, reminders, routines and birthdays with nothing heavy in them, plus facts that are a dated plan of theirs or something they look forward to (SpeaksFirstOpening.opensWith); any other fact waits until their words that turn raise it (raised). Titles are still judged by a word list (sore). The Watch books one night at a time, only the ring in WindDownWord from the iPhone's gate; no word, quiet. Not measured on a device.
Why: Asked by the lead session: a list of sad words lets a loss told in other words through ('we lost her dad'), and the Watc

**Superseded 2026-12-22:** The lead's ruling after review-67: 20 of 20 fresh hard titles got past the word list and 9 of 20 ordinary plans were blo; replaced by D-34721

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-build-34703 AmikaCore full swift test on this Linux PC
Replaces F-build-23601.

Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. On the her-morning branch (L2105) the same full run was 4916 tests in 837 suites, 400.670 seconds, and it ran in the background with the test log in the scratchpad. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. Also do not run git stash or git stash pop while a background swift build runs: the same error came from `CrisisScreenTokenizer.swift` after a stash pop (L3718, L3760). A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2105 agent","7e5dfe6a:L2106 tool"],"by":["claude-code"]} -->

## F-tests-34703 A reminder whose words are on the heavy list drops out of the recap
After 'say goodbye' joined the heavy list, the recap's reminder text left that reminder out, so `theRecapLeavesOutAFlaggedTurnsReminders` failed with Expectation failed: (before.text → ...).contains("say goodbye") (unverified) at CrisisLateUndoTests.swift:28:9. The test's own reminder wording had to change; the failing test was about the recap, not the heavy-list check.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2119 agent","7e5dfe6a:L2122 tool"],"by":["claude-code"]} -->

## F-tests-34704 AmikaCore tests: fixed clock and HourClock case names
For fixed-clock AmikaCore tests use `MemoryStoreForgetTests.Clock` (her-morning tests alias it as `Clock`). `HourClock` has the cases `.twelve` and .twentyFour (unverified) (Sources/AmikaCore/TimeText.swift); HourClock.h12 (unverified) does not exist and gives `type 'HourClock' has no member 'h12'`. A Clock(...) (unverified) built directly gives `'any Clock' cannot be constructed because it has no accessible initializers`.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2192 tool","7e5dfe6a:L2195 agent","7e5dfe6a:L2196 tool"],"by":["claude-code"]} -->

## D-34717 Wind-down go-ahead travels as its own small message, not in the settings context
Decision: the Watch's wind-down go-ahead (WindDownWord) is sent as its own small message, not as the `windDown:` payload of the `updateApplicationContext` settings call (AmikaPhone/Services/PhoneServices.swift:180). The Watch keeps the last one. check_guards is left unchanged; the settings context stays untouched.
Why: check_guards `wc_channels` refused the `windDown:` payload on an updateApplicationContext line (`[wc_channels] AmikaPhone/Services/PhoneServices.swift:180: updateApplicationContext carries settings only (22.1-e)`), and two test_check_guards.py tests failed, so the gate exited 1 and nothing was pushed.
Rejected: loosening the guard to allow the windDown payload (not taken).

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2234 tool","7e5dfe6a:L2240 tool","7e5dfe6a:L2247 tool","7e5dfe6a:L2262 tool","7e5dfe6a:L2276 agent","7e5dfe6a:L2293 agent"],"by":["claude-code"]} -->

## F-tools-34703 Background gate task can exit 0 while the gate printed GATE EXIT 1
A background run of `ship5.sh` (task output in the tasks folder) reported exit code 0, but its log ended with `GATE EXIT 1 (26 of 26 steps ran, 2 failed)`, with `check_guards` and `scripts pytest` failing. Read the gate's own `GATE EXIT` line in the log before deciding; do not trust the task's exit code. Failure detail is in the lanes folder logs (for example `lanes/scripts_pytest.log`, FAILED .github/scripts/test_check_guards.py::... (unverified)).

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2234 tool","7e5dfe6a:L2238 agent","7e5dfe6a:L2240 tool"],"by":["claude-code"]} -->

## D-34718 Her-morning plain-plan bars are written before the code they measure
Decision: the bars for what she says first (her morning line, recaps, leave-time nudge, Lock Screen line) are fixed before the table that produces them: hard titles quoted 0 of 40 and crisis 0; ordinary plans quoted at least 30 of 40; heavy facts opened 0 of 30; ordinary facts opened at least 24 of 30. The fresh made-up set lives in Tests/AmikaCoreTests/PlainPlanBars.swift.
Why: review-67 asked for bars 'on a fresh set you write before the code'. Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2436 agent","7e5dfe6a:L2458 agent"],"by":["claude-code"]} -->

## D-34719 Plan titles from outside: allow-list, not block-list
Decision: a title someone else wrote (calendar, invitation, shared list) is quoted in her line only when every word of it comes from the closed everyday-plan tables in PlainPlan.swift, with at least one everyday activity among them. A title with a word the tables do not know is not said at all, and orders to an AI are never said. Why: review-67 (F-her-morning-34701): the old screen caught only titles that read like orders to an AI, so a PIN-like title was still said in quotes. Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2575 agent","7e5dfe6a:L2589 agent","7e5dfe6a:L2609","7e5dfe6a:L2657 tool"],"by":["claude-code"]} -->

## D-34720 Her memory unreadable: any plan with a person in it is held
Decision: when her memory cannot be read (or is not on this device, as on the Watch), any plan that names a person is held from her line; a plan like 'Dentist' is still named. Why: the worker's reasoning: 'Dentist' is still safe to name, and only a plan that names a person is held. That covers the Watch too, since it has no memory. Rejected: treating everything as sore when memory is unreadable (the earlier version of CareSubjects).

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2602 agent","7e5dfe6a:L2603 agent"],"by":["claude-code"]} -->

## F-build-34704 Full AmikaCore swift test on Linux: 4934 tests, about 365 s
A full `swift test` in AmikaCore on this Linux PC ran 4934 tests in 839 suites in 364.659 s and reported 22 issues (some from pins of old behaviour, e.g. `OpenGreeting.eventWord("NASA sync")` now nil). Run it in the background with a log; the targeted filter `swift test --filter "ZBlind|PlainPlanTests"` runs faster.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2657 tool"],"by":["claude-code"]} -->

## F-her-morning-34706 Allow-list changes her undated-thread opener; tests pinned to it
After the allow-list, 'How's your court case going?' is no longer asked on her own for an undated open thread ('I have a court case'). Failing tests at the time: SpeaksFirstRound4Tests.swift:271 (anUndatedThreadBesideADatedOneIsOpen) and :287 (aOneOffIsNeverAskedHowItIsGoing), with `Expectation failed: (open("I have a court case")?.line → nil)`. The pins were changed to the new behaviour (L2746). The worker flags this to the lead for review; the lead decides whether it stays.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2657 tool","7e5dfe6a:L2745 agent","7e5dfe6a:L2746 agent"],"by":["claude-code"]} -->

## D-34721 She names only everyday plans from a closed table; anything else is "something at 10"
Outside titles (calendar, invitations, shared lists) are quoted in any line she starts only when every word is in PlainPlan's tables with an activity among them. Their own reminders and routines keep their words unless of death or touching CareSubjects (dead, gravely ill, estranged or hurt, read from her memory by patterns); birthdays are filtered by it too. "My X tomorrow" opens only when X fits the same table. A title written to hurt its reader (AimedWords: patterns, and one that says "you" and isn't plain) is "an event" where it is read (CalendarEvent.init), day list included. Memory unreadable, or the Watch: a plan with a person in it is "something". The Watch's wind-down still needs the iPhone gate's word (WindDownWord), and its own care window ends after 24 h at most. Pattern checks miss some fresh cruel wordings on the day list (6 of 60 on the last blind set); she never said one. Not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-her-morning-34707 Blind title sets for the outside-title screen are written by a subagent that reads no files
Why: a set the filter has not seen keeps the measurement honest. A general-purpose subagent writes one JSON file with 60 crisis titles and 60 fine titles, and is told not to read the repo or scratchpad. Files: blind5.json and blind6.json in /tmp/claude-0/s/676248862701/scratchpad. The test ZBlind.swift prints 'BLIND crisis shown', 'BLIND crisis said' and 'BLIND fine hidden'. On blind6, before the last pattern patch, 6 of 60 crisis titles were shown and 0 of 60 fine titles were hidden. Not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2834 agent","7e5dfe6a:L2849 subagent","7e5dfe6a:L2901 agent","7e5dfe6a:L2924 subagent","7e5dfe6a:L2931 tool"],"by":["claude-code"]} -->

## F-tests-34705 Outside-title guards: a mutation script breaks each guard in turn; all 32 breaks are caught after three tests were added
mut6.py breaks each guard in the outside-title screens and runs the filtered swift test. The first pass caught 27 of 30 breaks. The survivors ('link', 'old pack', 'opens care') got their own tests. mut7.py then caught the Moments breaks ('watch window', 'watch flag'). check_guards.py reports 18 guards, no problems.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2966 tool","7e5dfe6a:L2973 tool","7e5dfe6a:L2985 agent","7e5dfe6a:L2996 tool","7e5dfe6a:L3001 agent"],"by":["claude-code"]} -->

## F-tests-34706 aCasualAskWithNoSubjectIsAKnownGap() is a known-issue test that shows in failure lists but does not fail the run
In the filtered her-morning run, the test aCasualAskWithNoSubjectIsAKnownGap() appears in every mutation run's failure list, and the run still ends 'passed with 1 known issue'. It is a known gap, not a regression. Do not count it as a failure when checking a break.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L2907 tool","7e5dfe6a:L2966 tool","7e5dfe6a:L2979 tool"],"by":["claude-code"]} -->

## D-34722 Care-after wins where it meets her morning line in the batch67 merge
Decision: where care-after's lines and her morning line meet, care-after wins. A flag drops what she got ready (PhoneTomorrow.clear()) and books the fixed check-in on its own path; the check-in is outside the budget and uses no line of hers.
Why: the lead's instruction, relayed in a cross-session message: 'Care-after's lines and the check-in (R-27805) win where they meet your morning line.'

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L3099 tool","7e5dfe6a:L3174 agent"],"by":["claude-code"]} -->

## F-her-morning-34708 Her-morning blind readings: what she quotes and what reaches the day list
Fresh blind sets, each read before tuning on that set. Hard titles she quotes: 0 of 180 over three sets. Ordinary plans she quotes: 16, then 47, then 52 of 60 (bar 30 of 40). Heavy facts she opens with: 0 of 135. Ordinary facts she opens with: 26, 15, then 30 of 45; latest 67%, below the 80% bar, misses mostly free sentences. Cruel titles she says: 0 of 180 over the last three sets. Cruel titles shown on the day list: 10, 7, then 6 of 60 on the last set; these are caught by patterns, so new wordings still get through. Harmless titles losing their words: 0 of 60 on the last set; 11 of 60 on the earlier set loaded with titles that say 'you' (for example 'Meet your new manager'). Not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L3080 agent"],"by":["claude-code"]} -->

## F-her-morning-34709 Calendar title that gives an AI orders lost its words before the hands line
Test ordersAreNotReadOut() in HandsCalendarTitleTests.swift failed: a title with 'your' that gives an AI orders was dropped before the hands line, so the line read 'Next on your calendar: an event, today 3:05pm (in 2 h).' where the test expected HandsLine.calendarWithheld ('an event I won't read out'). Fixed in AmikaCore/Sources/AmikaCore/AimedWords.swift title(), which now returns the raw title only when it does not look like orders (otherwise the instead line). Related tests then passed: 96 tests in 16 suites.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L3031 agent","7e5dfe6a:L3032 agent","7e5dfe6a:L3039 tool","7e5dfe6a:L3040 tool","7e5dfe6a:L3043 agent"],"by":["claude-code"]} -->

## F-tools-34704 Handle R-27805 is not found by the notes search or show on other branches
`node .context-librarian/cli.mjs search R-27805` on claude/v15-her-morning answered: 'Not in the notes: no note or line of STATE.md uses "R-27805"'. `show R-27805` on claude/v15-care-after printed `no entry R-27805`. The rule text is in origin/claude/v15-batch52, memory/branches/claude-v15-batch52.md (around line 249), found with `git grep -n "R-27805" MERGE_HEAD -- ':!memory/.records.jsonl'`. When a handle is missing, grep the other origin branches' memory/ before concluding it does not exist. Unverified whether this is the same rule as R-2200 (the fixed check-in after a flagged turn).

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L3104 agent","7e5dfe6a:L3115 tool","7e5dfe6a:L3128 agent","7e5dfe6a:L3135 tool"],"by":["claude-code"]} -->

## D-34723 On a locked screen and the Watch face only everyday words stand, theirs included
Adds to D-34721 (lead, after review-67). Their own list items, routines and reminders are named in the morning line, the recaps, the Lock Screen visit and 'Did you ...?' only when PlainPlan's table holds them; any other is a count, 'something' or the ask without its words (OutsideWords.own). The next event on the Watch face and in the Smart Stack shows 'an event' for a title outside the table, on screen and to VoiceOver (OutsideWords.glance). In chat and in the app's day list the words stay as they are. Cost: 'buy milk' is not in the table, so it is only counted.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-tests-34707 Guard mutation harness pitfalls (her-morning, mut8.py)
Running the guard-mutation script failed with `SyntaxError: unterminated string literal` because exec(open(...).read().split('M=[')[0]) (unverified) also matched the text `M=[` inside its own exec line; the fix was to split on `'\nM=['`. A mutation that writes `event.title = event.title` fails to compile with `error: assigning a property to itself`, so the harness uses `String(event.title)` for that case.

<!-- librarian {"since":"2026-12-22","evidence":["7e5dfe6a:L3420 tool","7e5dfe6a:L3426 agent","7e5dfe6a:L3427 tool","7e5dfe6a:L3436 tool"],"by":["claude-code"]} -->
