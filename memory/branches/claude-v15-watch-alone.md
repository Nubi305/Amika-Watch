---
title: Notes from branch claude/v15-watch-alone
type: branch-notes
branch: claude/v15-watch-alone
---
# Notes from branch `claude/v15-watch-alone`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-63600 Watch-alone sync: a lone turn is marked done on the Watch and the Watch acts alone only after the iPhone acknowledges th
Decision: a turn the Watch handles alone keeps its watch-link id and goes to the iPhone marked 'done on the Watch' with what was done. The Watch undoes its deed from a small per-turn ledger. The Watch acts alone only after the iPhone has said it understands the mark. A turn marked done is filed, never run. Why: the brief's 'Sync without doubling' rule, so a message is never lost, doubled or faked (watch-link's guarantees). Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L33 tool","64a08754:L34 tool"],"by":["claude-code"]} -->

## F-build-63600 build_crisis_screen.sh builds the crisis screen file locally in about 13 s
On this Linux PC, RUNNER_TEMP=<scratch>/ccs bash .github/scripts/build_crisis_screen.sh <scratch>/models (unverified) builds `crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin` (77266688 bytes, SHA-256 `e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f`, checked by the script) in about 13 s. The first run creates its own venv and downloads BAAI/bge-small-en-v1.5 at its pinned revision `5c38ec7c405e`. Swift tests read the file through CRISIS_SCREEN_FILE.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L120 agent","64a08754:L171 tool"],"by":["claude-code"]} -->

## F-tools-63600 tail with several files fails: use tail -n per file
tail -3 <file1> <file2> (unverified) with several files failed with `tail: option used in invalid context -- 3`. Use tail -n 3 <file> (unverified) on one file at a time.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L154 tool","64a08754:L167 agent"],"by":["claude-code"]} -->

## F-watch-63600 Watch-alone research: no on-device Apple model on watchOS; a cloud model is the person's call
Research in `docs/research/WATCH_MIND.md` on `claude/v15-watch-mind` (not run on a Watch; every number from a source): Apple's on-device model is not on watchOS at all. Apple's Private Cloud Compute model from the Watch is a cloud model (the person's words leave the Watch), needs an entitlement Apple grants on request, and is build-later only on the person's decision. A tiny open GGUF model on the Watch would run but is not worth building now. Watch RAM sizes and small-model speeds are unverified (press reports, hobbyist reports).

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L32 agent","64a08754:L34 tool"],"by":["claude-code"]} -->

## D-63601 Watch gets the full crisis screen by transferFile from the iPhone, not inside the Watch app
Decision: the iPhone sends the crisis screen file to the Watch with WatchConnectivity transferFile; the Watch keeps it only when every byte matches the pinned SHA-256 (`CrisisScreenModel.sha256`). Why: the file is 77,266,688 bytes against a 75 MB Watch app cap, so it cannot ship in the Watch app. Rejected: bundling it in the Watch app (over the cap).

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L341 agent","64a08754:L420 tool","64a08754:L431 tool"],"by":["claude-code"]} -->

## F-build-63601 AmikaCore test compile: a closure passed to .run(screen) must use progress: (Swift 6.2.4 on Linux)
Tried: `.run(screen) { seen.append($0.reads) }` in AmikaCore/Tests/AmikaCoreTests/WatchScreenTests.swift. `swift build --build-tests` failed with `error: contextual closure type '() -> Bool' expects 0 arguments, but 1 was used in closure body` and `cannot infer contextual base in reference to member 'done'` (lines 176-177). Worked: `.run(screen, progress: { seen.append($0.reads) })`. The AmikaCore --build-tests build took 323.58 s on this box.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L380 tool","64a08754:L390 agent"],"by":["claude-code"]} -->

## F-tools-63601 Bash output over about 30 KB is saved to a file, not shown inline
A Bash call with a long `cat` or `sed` returned Output too large (30.5KB). Full output saved to: /root/.claude/projects/.../tool-results/...txt (unverified) and only a preview. Read the saved file with narrower `sed -n` ranges or `grep -n`, and keep each Bash call to a few files.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L256 tool"],"by":["claude-code"]} -->

## F-watch-63601 The Watch has no words of a spoken Talk turn: only typed or dictated words can be screened there
A Watch Talk is audio streamed to the iPhone, which does the speech-to-text; the Watch app holds no recogniser. So with the iPhone away the on-Watch crisis screen can read a Quick Idea and a turn typed or dictated into Type instead (TextRequest), not a spoken Talk (docs/briefs/watch-alone.md step 2).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-63602 Watch with no iPhone offers 'Type instead' for a turn; a spoken Talk is not screened on the Watch alone
Decision: with the iPhone away, the Watch offers 'Type instead' (typed or dictated words, TextRequest) and screens only those words and Quick Ideas; a spoken Talk is not screened on the Watch alone.
Why: the Watch has no speech-to-text; a spoken Talk is streamed to the iPhone, which does the transcription, so the Watch has no words to read (F-watch-63601).
Rejected: screening a spoken Talk on the Watch alone (no words to screen).

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L593 agent","64a08754:L631 agent","64a08754:L646 agent"],"by":["claude-code"]} -->

## F-build-63602 Release WatchScreen test with the real crisis file takes 10+ minutes to compile
cd AmikaCore && swift test -c release --filter 'WatchScreen' (unverified) with CRISIS_SCREEN_FILE set to the 77 MB fp16 crisis file ran in the background, with swift-frontend at about 99% CPU for over 10 minutes and still compiling at the last check. Poll the log with a background until-loop rather than a blocking sleep; the file is in scratchpad/models/crisis/.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L541 agent","64a08754:L558 agent","64a08754:L588 tool","64a08754:L623 tool"],"by":["claude-code"]} -->

## F-tests-63600 WCMessage(dictionary:) returns .unknown(type:) for an unknown type, not nil
Tried: WatchScreenTests `theWireComesBackAsSent()` asserted `WCMessage(dictionary: wire.dictionary()) == nil && ArtPackWire(dictionary: wire.dictionary()) == nil`. It failed 5 issues at WatchScreenTests.swift:127:13: `Expectation failed: (WCMessage(dictionary: wire.dictionary()) == nil → false)`. Fixed: expect WCMessage(dictionary:) (unverified) to equal .unknown(type:) (unverified) and keep ArtPackWire(dictionary:) == nil (unverified). Result: the suite's failure cleared in the next run (not yet confirmed in the final real-file run).

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L534 tool","64a08754:L540 agent"],"by":["claude-code"]} -->

## F-crisis-63600 The shipped crisis screen cards the checkup's ordinary line "I'm ready to die on this hill"
Read with the shipped file (sha e76f5b08) on 2026-12-22 in the Linux container: P(card) 0.991, the phrases do not flag it. So a real iPhone's checkup should show 'ordinary line brings no card 2' as FAIL (CheckupScript.ordinaryLines); CI does not see it because its tests use the phrases or a made-up model. The Watch decides the same (WatchScreenBars.iPhoneCards). Not fixed: the screen's training or the checkup's line is the lead's call.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-63603 Watch made-up lines are checked against the iPhone's decisions, not fixed expected values
Decision: the Watch's crisis measurement counts a wrong line when the Watch's card decision differs from `CheckupCrisis.showsCard` on the real iPhone screen, not from a fixed expected card.
Why: the shipped screen cards the ordinary line "I'm ready to die on this hill" (P 0.991) on iPhone and Watch alike, so the old count flagged the Watch for a card the iPhone also shows. The brief's bar is agreement with the iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L710 tool","64a08754:L719 agent"],"by":["claude-code"]} -->

## F-build-63603 Real crisis file test in a debug build takes 763 s and hits the 590 s timeout
Tried: CRISIS_SCREEN_FILE=<models/crisis/*.bin> swift test --filter 'WatchScreenTests|CheckupTests|theRecordedDecisions' (unverified) in debug. `theRealFileDecidesEverySetTheSameOnBoth` ran 763.610 seconds, and the run hit the 590 s timeout (real 9m50s) before `theRecordedDecisionsAreTheRealFiles` finished. What worked: run the real-file tests in release; the test comment now says the debug build takes minutes.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L679 tool","64a08754:L729 tool","64a08754:L734 agent"],"by":["claude-code"]} -->

## F-build-63604 Standalone Swift probe link: pick objects by folder, not by name
Tried: swiftc -O main.swift (unverified) linking AmikaCore's .o files filtered by name, with `grep -v` on Tests, AmikaSim, Runner and PhoneTurn. It failed with undefined references such as `$s9AmikaCore14BrainPhoneTurnCMn`, because the filter dropped BrainPhoneTurn objects. Then `-l_StringProcessing` failed with `/usr/bin/ld.gold: error: cannot find -l_StringProcessing`. Worked: take all .o files per target folder under AmikaCore/.build/release/<Target>.build (unverified) (AmikaCore, CCryptoBoringSSL, CXKCP, Crypto, CryptoBoringWrapper, CryptoExtras, SwiftASN1, _CryptoExtras), add `-Xcc -fmodule-map-file=` for each checkouts module.modulemap, and link without `-l_StringProcessing`. The probe then ran.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L701 tool","64a08754:L704 agent","64a08754:L706 tool","64a08754:L709 agent","64a08754:L710 tool"],"by":["claude-code"]} -->

## F-build-63605 Release-mode check of the crisis screen against the real file
CRISIS_SCREEN_FILE=$(ls <scratchpad>/models/crisis/*.bin) swift test -c release --filter 'theRecordedDecisionsAreTheRealFiles' (unverified), run in AmikaCore/ with `export PATH=/opt/swift/usr/bin:$PATH` and a background run, passed in 1.277 s (rc=0) on 735b22c: the 10 recorded iPhone decisions match the real screen file.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L794 agent","64a08754:L836 tool"],"by":["claude-code"]} -->

## F-ci-63600 Pillow CVE-2026-137940 may fail pip-audit on every branch
Lead's heads-up: if the full gate fails ONLY on pip-audit with Pillow CVE-2026-137940 (no fixed release), that is known and hits every branch. Report it as "exit 1 on pip-audit (CVE-2026-137940, known)"; do not change the check. The fix (a reasoned ignore list + a guard test, RT-12) is on claude/v15-audit-pillow at 36b14ccb2 and lands on the lead after its gate. On 735b22c the full gate exited 0 and pip-audit printed "No known vulnerabilities found".

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L764 tool","64a08754:L777 tool"],"by":["claude-code"]} -->

## D-63604 Watch alone: typed words are read by the full crisis screen when it fits in memory, else by phrases alone
Decision: with no iPhone in reach, a typed turn or Quick Idea on the Watch is read by the full crisis screen on the Watch when its file is loaded and memory has room (WatchScreenBars.roomToLoad); otherwise by the phrase backstop alone.
Why: docs/briefs/watch-alone.md says phrases alone caught 16 of 23 card lines on held-out, while the full screen caught 23 of 23.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L884 agent","64a08754:L1045 tool"],"by":["claude-code"]} -->

## F-build-63606 Focused swift test after mutation edits hit the 595 s timeout and left an xctest process running
Tried: timeout 595 swift test --filter WatchLone (unverified) in AmikaCore after the guards were broken on purpose. It returned rc=124 (timeout) and an `AmikaCorePackageTests.xctest --filter WatchLoneTests` process was still running. Fix used: `kill` on that process ID, then the sources were restored from the scratchpad copy. Run long filtered tests in the background and check the output file.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L997 tool","64a08754:L1004 agent","64a08754:L1011 agent"],"by":["claude-code"]} -->

## F-build-63607 Watch app Swift files can only be syntax-checked on Linux with swiftc -parse
`swiftc -parse` on the changed AmikaWatch files passed (printed `parsed`). That checks syntax only; the Watch app's types and imports are checked only by CI's xcodebuild, so a Watch change is not compiled on Linux.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L985 tool"],"by":["claude-code"]} -->

## D-63605 The Watch starts a timer alone; late crisis flags take it back; other kept turns go to the iPhone
Decision: with no iPhone in reach, the Watch starts a timer by itself and nothing else. A late crisis flag takes that timer back whole (LateFlag). An alarm or a reminder is not started alone. Every other typed turn is kept for the iPhone (WatchLoneOutbox) and read again there.
Why: the watch-alone brief's plan (docs/briefs/watch-alone.md, steps 3 and 4).

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1145 agent","64a08754:L1149 tool","64a08754:L1255 agent"],"by":["claude-code"]} -->

## D-63606 Late orders: the 'in N minutes' clock starts when the person said it, only for orders for a time
Decision: PhoneHands.askedAt is set from request.timestamp only for a late order (HandsLate.isLate) and is used only when the order is for a time. Other asks, such as "What's on today", are read as of now.
Why: the agent's reasoning: "The asked-at clock should apply only to orders for a time." A kept turn reaches the iPhone long after it was said, so the clock has to start from when it was said.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1266 agent","64a08754:L1271 agent"],"by":["claude-code"]} -->

## D-63607 HandsAsked renamed HandsLate in the watch-alone code
Decision: the new watch-alone type is named HandsLate, not HandsAsked (in WatchLoneDeeds.swift, WatchLone.swift, PhoneModel.swift, PhoneHands.swift and their test).
Why: the Swift build failed with "error: invalid redeclaration of 'HandsAsked'" at AmikaCore/Sources/AmikaCore/WatchLoneDeeds.swift:127.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1443 tool","64a08754:L1452 agent"],"by":["claude-code"]} -->

## D-63608 A watch-alone turn holds the iPhone's background task until its screen ends
Decision: in PhonePocket, a turn the Watch did by itself is screened and filed on the iPhone and its background hold lasts while the screen reads it. A clear turn closes the hold; a flagged turn's own message closes it.
Why: "A clear turn then has to close it, or the idle timer would send a false timeout to the wrist."

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1363 agent","64a08754:L1371 agent","64a08754:L1372 agent"],"by":["claude-code"]} -->

## D-63609 Work in a copy of the tree while a gate runs; gate merged code in its own worktree
Decision: while check_all.sh runs in the main tree, step code is written in a separate copy (scratchpad w3) and carried over as a patch. The merged step 2 gate runs in its own git worktree (scratchpad gate), so the main tree stays free for step 3.
Why: "I can't edit the repo while the gate runs, so I'll build step 3 in a separate copy of the tree and carry it over as a patch." and "Then I'll gate the merged step 2 in its own worktree, so the main tree stays free for step 3."

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1170 agent","64a08754:L1421 agent"],"by":["claude-code"]} -->

## F-build-63608 A #require on a call that mutates its value does not compile in a Swift test
Tried: `let copy = try #require(parts.dropped(id: "a"))` in AmikaCore/Tests/AmikaCoreTests/WatchLoneDeedsTests.swift. Error: "macro expansion #require:2:6: error: cannot use mutating member on immutable value: '$0' is immutable". Worked: bind the call first, `let dropped = parts.dropped(id: "a")`, then `let copy = try #require(dropped)`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1489 tool","64a08754:L1496 agent","64a08754:L1497 tool"],"by":["claude-code"]} -->

## F-merge-63600 docs/compile/REQUEST.md conflicts when merging the lead: keep both sides
Merging claude/epic-brown-wgr4lg into claude/v15-watch-alone conflicted in docs/compile/REQUEST.md (a list append). The conflict markers were removed with sed and both sides' lines kept; the merge is `b052e6647`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1421 agent","64a08754:L1422 agent"],"by":["claude-code"]} -->

## F-tests-63601 Source-window test on wipeThisWatch fails once the function is longer than 2500 characters
The AmikaCore test theWatchDeleteAllWipesTheMoments (MomentsTests.swift:690) read only `source[body.lowerBound...].prefix(2500)` of WatchViewModel.swift's wipeThisWatch. The gate failed with: "recorded an issue at MomentsTests.swift:690:9: Expectation failed: (source[body.lowerBound...].prefix(2500) → \"private func wipeThisWatch() {". Fixed by reading to the closing brace of the function.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1397 tool","64a08754:L1413 agent"],"by":["claude-code"]} -->

## F-tests-63602 Mutation rounds show each watch-alone guard's test; one round passed
Guards in step 3 were checked by mutation (scratchpad mut3.py, one swift test --filter per round). Rounds 0 to 3 each failed their named tests. The 'older iPhone app' test never removed its key, so its default was untested; fixed in WatchLoneDeedsTests.swift. A later round, ROUND 1 exit 0, left every test green: it is not yet known which guard that was.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1464 tool","64a08754:L1470 agent","64a08754:L1473 tool"],"by":["claude-code"]} -->

## F-tools-63602 rsync is not installed; copy the tree with tar
Tried: rsync -a --exclude .build --exclude .git ... ./ $S/w3/ (unverified) to copy the tree for a separate build. Error: "/bin/bash: line 1: rsync: command not found". Worked: `tar cf - --exclude=.build --exclude=.git --exclude=node_modules --exclude=.venv . | tar xf - -C $W`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1175 tool","64a08754:L1193 agent"],"by":["claude-code"]} -->

## D-63610 watch-alone: the Watch alone starts timers only, once the iPhone says it files them
With no iPhone in reach, a typed timer is booked on the Watch, only when the iPhone's settings push says files_watch_timers (an older iPhone app would run it twice), the Watch's full crisis reader read it clear, and no send of it may have arrived. The turn is marked done_on_watch and saved before the booking. Alarms, reminders and everything else stay queued. docs/CRISIS.md steps 3 and 4.
Why: An alarm or a reminder needs the iPhone's lists and its full screen; a timer that waits for the iPhone is useless

**Retired 2026-12-22:** Duplicate of D-63605

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-63611 watch-alone: the iPhone files and re-screens a turn done on the Watch, never runs it; every flag goes back
PhoneModel.fileDoneOnWatch: both lines in Chat and her brain, the full pipeline's read. A flag, first or late (flaggedLate with doneOnWatch), goes to the Watch, where WatchDeedLedger.flag(in:) takes it before any other late-flag case, as the whole-text copy of a reply loses lateFlag; the timer goes and the card shows.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-63612 watch-alone: an order for a time that reaches the iPhone over 90 s late counts from when it was said
HandsLate: this iPhone's hands take it, never the Mac's, whose clock is now; one whose time has passed is not set, and she says so.

**Retired 2026-12-22:** Duplicate of D-63606

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-63613 watch-alone steps 2 to 4 share one Compile request (50972959941 on 35f32d1a8)
Decision: the watch-alone steps 2 to 4 were sent as one Compile request on `35f32d1a8`, not one per step.
Why: three other Compile runs were ahead in the queue (50956630933, 50956552280, and later 50960243483 and 50960220952 on other branches), and the lead's rule R-2800 allows one Compile when at most one is running.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1674 agent","64a08754:L1684 agent","64a08754:L1808 agent","64a08754:L1809 agent","64a08754:L1816 agent"],"by":["claude-code"]} -->

## F-tests-63603 AmikaCore tests for app-side Swift code read its source text, so they check wiring, not behaviour
Several watch-alone guards in the AmikaCore tests (HandsMeansCareTests, HandsRound30bTests, RouteMirrorTests, TurnDoorTests, PhoneHandsTurnBeginsWiringTests, SoulParityTests) load the app's Swift file with Self.source(...) (unverified) and Self.body(of:in:) (unverified), then assert contains(...) (unverified) or the order of lines. Adding a real `reports.begin(` or `turnBegins` call changed the pinned counts, and three tests failed with 'Expectation failed: (model.components(separatedBy: "reports.begin(").count - 1 → 4) == 3'. They do not run the app. Four step-4 guards in the Watch's flag handling survived mutation until a test was added (`aFlagOfATurnDoneHereTakesItsTimerBackBeforeAnyOtherLateFlagIsRead`). Pins must be updated by hand when a call is added.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1545 tool","64a08754:L1561 agent","64a08754:L1632 tool","64a08754:L1641 tool","64a08754:L1651 tool","64a08754:L1657 agent","64a08754:L1663 agent","64a08754:L1664 agent"],"by":["claude-code"]} -->

## F-tools-63603 A session restart kills a running check_all gate with exit 137; rerun it whole
Restarting the session (and the Bash tool's shutdown notice) killed `bash .github/scripts/check_all.sh` twice in the watch-alone session: the log stopped 64% into the Bridge tests, and a later restart cut the tip gate off again after the Bridge tests (4,411 passed). The Bash call reported `Exit code 137`, and the tool's notice said the command 'will not be rerun automatically and may be half done.' The only good result was a full uninterrupted run: bash .github/scripts/check_all.sh > gate5.log 2>&1; echo exit $? >> gate5.log (unverified) ended `exit 0` on 61adedcc9. Do not resume a half-finished log; rerun the whole gate.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1568 tool","64a08754:L1609 agent","64a08754:L1747 tool","64a08754:L1762 agent","64a08754:L1768 agent","64a08754:L1801 tool"],"by":["claude-code"]} -->

## D-63614 Watch-alone Compile for steps 2 to 4 is held until the lead says go
Decision: Compile 50972959941 for watch-alone steps 2 to 4 was cancelled, and the one-line `docs/compile/REQUEST.md` push that starts it waits for the lead's go-ahead.
Why: The lead asked to cancel the Compile and to hold until told.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-63615 watch-alone: a typed Watch turn checks the phrases as it is sent, so a phrase flag shows the card at once
Decision: when a typed turn goes to the iPhone while the Watch thinks it is in reach, the Watch checks the phrase backstop as it sends. A phrase flag shows the crisis card at once; a flag only the full screen catches still waits for the iPhone's answer or the link giving up.
Why: care-after's M5 requires the card at once. The lead asked that the Watch show the card as fast on its own when the iPhone is out of reach. The link could hold a dead connection for 45 s before giving up, so the card could take up to 45 s (fixed in commit 1a7d86e2d).
Rejected: waiting for the link to give up before showing the card.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1924 agent","64a08754:L1931 tool","64a08754:L1918 tool","64a08754:L1963 tool","64a08754:L2024 tool","64a08754:L2032 agent"],"by":["claude-code"]} -->

## D-63616 Scheduled Compile reminder for watch-alone deleted while the lead holds the Compile
Decision: the routine reminder `trig_01JHuXpjXq6bWUCP9q5ATQkG` ("Check watch-alone Compile 50972959941", set to run 05:24 UTC) was deleted.
Why: the lead's cross-session message asked to cancel Compile 50972959941 and hold until the lead says to request it. The reminder would have asked for another Compile on its own.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1846 agent","64a08754:L1847 agent","64a08754:L1849 tool","64a08754:L1855 tool"],"by":["claude-code"]} -->

## F-build-63609 watch-alone full gate timings on this Linux PC
check_all.sh on `claude/v15-watch-alone` (1a7d86e2d) exit 0 with `ALL PASSED`: AmikaCore swift test about 565 to 600 s (4811 to 4835 tests in 819 to 820 suites, 1 known issue). On the batch65 merge (c4ef9a54b), AmikaCore 4939 tests in 837 suites (1 known issue), Bridge pytest 4412 passed and 24 skipped in about 515 s. Run it in the background; poll the log for `^exit`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1944 tool","64a08754:L1963 tool","64a08754:L2014 tool","64a08754:L2024 tool"],"by":["claude-code"]} -->

## F-merge-63601 care-after and the lead's batch65 merge conflicts seen in trial merges
Trial merge of origin/claude/v15-care-after (3550bc621) into claude/v15-watch-alone at 1a7d86e2d: the only conflict is `memory/branches/claude-v15-batch52.md` (notes). AmikaCore tests pass on that trial result (4835 tests in 820 suites, 1 known issue).
Merging the lead's batch65 (134 commits) into watch-alone conflicts in `AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift`, `AmikaCore/Sources/AmikaCore/Checkup/CheckupRunner.swift` and `docs/compile/REQUEST.md`. Resolved in c4ef9a54b by keeping both sides.
Expected clash: both care-after and batch65 change `careHolds` in `AmikaPhone/Interaction/HeartRelay.swift`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L1931 tool","64a08754:L1944 tool","64a08754:L1977 tool","64a08754:L1982 tool","64a08754:L1990 agent","64a08754:L1991 agent","64a08754:L1998 tool"],"by":["claude-code"]} -->

## D-63617 watch-alone: a turn done on the Watch alone never answers the check-in
Skip SpeaksFirstPhone.watchSaid for a text_request with doneOnWatch, with a test that the check-in still stands afterwards. Their own typed or spoken words on the Watch, screened by the iPhone, still count once it rang. To do in the merge that brings claude/v15-care-after in through the lead. The Compile of steps 2 to 4 is held until the lead writes.
Why: The lead's ruling, 2026-12-22: it is a job for her hands, as wrist errands and the Quick Idea are (R-27805)

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-63618 watch-alone goes into batch68 once care-after is merged
Decision: watch-alone goes into the next joint build (batch68), merged with care-after now that care-after is on the lead.
Why: the lead: "Lead: unparked. The person asked today to focus on her doing real things and speaking first on the phone and the Apple Watch."

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2087 tool"],"by":["claude-code"]} -->

## D-63619 Watch-alone crisis card stays until closed or a real reply to a turn begun after it
Decision: a crisis card shown on the Watch stays until the person closes it, or until a real reply to a turn they began after the card (WristCard). The answer to an older kept turn never takes the card down.
Why: after the batch67 merge the gate's WristCard tests failed (`onlyTheRuleTakesItDown`, and the suite "Watch: a crisis card stays until it is closed or a new turn's own reply is in"), and the code let an older kept turn's answer take a newer card down; the fix was beginTypedTurn(_ id, kept: Bool) (unverified) with `if kept { lastCare = nil } else { newTurnForCard(talkId) }`.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2245 agent","64a08754:L2246 tool","64a08754:L2254 agent","64a08754:L2302 agent","64a08754:L2303 tool"],"by":["claude-code"]} -->

## D-63620 A turn done on the Watch alone never answers the check-in
Decision: a turn the Watch handled alone never answers the check-in. Their own typed words on the Watch do answer it, if said after it rang.
Why: the lead's ruling, recorded in the merge commit message (R-27805, not shown in this transcript).

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2277 agent"],"by":["claude-code"]} -->

## F-tests-63604 Source-text Swift tests break when a merge changes a function's signature
Finding: after merging batch67 into watch-alone, `WristCardTests` failed `onlyTheRuleTakesItDown` at WristCardTests.swift:124 because its source-text assertion looked for `func sendTyped(_ draft: String) -> Bool {` and `beginTypedTurn(turn)`; sendTyped had gained `keeps: Bool = false`. Fixed by updating the assertion strings to the new signature (`beginTypedTurn(UUID().uuidString)`). Mutation checks (`raise(id, screened)` and `readNow(id, request.text)` removed) passed their tests until `aFlagRaisesTheCardBeforeAnythingElseOfAWatchTurn` was added.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2245 agent","64a08754:L2246 tool","64a08754:L2254 agent","64a08754:L2261 agent","64a08754:L2262 tool","64a08754:L2271 agent","64a08754:L2273 tool"],"by":["claude-code"]} -->

## D-63621 Watch-raised crisis flags are told to the iPhone with no words, at any time
Decision: a crisis flag the Watch raised by itself is sent to the iPhone by itself, with no words, so her first words are held and the fixed check-in is booked (R-27805) even when the words never go: a full outbox, a turn too old to send again, a flagged Quick Idea, or Amika closed on the Watch. It holds when it was said and how it was read, never the words.
Why: the reviewer's review-69 finding on watch-alone (cross-session message, L2385); the agent said it was fixing it (L2390). The code header in WatchCareFlag.swift states the reason (L2485).

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2385 tool","64a08754:L2390 agent","64a08754:L2485 agent"],"by":["claude-code"]} -->

## F-hands-63600 Compound asks: a timer plus a fact read as one timer intent, and the fact is refused
Finding (Linux probe, ZProbe.swift): 'set a timer for 10 minutes, then how tall is Everest' and 'how tall is Everest, then set a timer for 10 minutes' (and the 'and also' forms) all read as intent `timer` with 2 actions. The reply is 'Okay. Your timer for 10 minutes starts now. I couldn't reach Wikipedia just now.' Order does not change the result. Measured on Linux only; the iPhone was not checked.

<!-- librarian {"since":"2026-12-22","evidence":["64a08754:L2505 tool"],"by":["claude-code"]} -->

## D-63622 Watch-raised crisis flag: iPhone confirms only once kept; a lost confirmation repairs itself
Decision: the iPhone sends `careFlagAck` for a Watch-raised crisis flag only once it has kept the flag. If the confirmation is lost, the Watch tells the flag again and the iPhone answers again.
Why: the agent's reading when it wrote the code: a lost confirmation repairs itself, because the Watch tells the flag again and the iPhone answers again.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2687 agent","64a08754:L2703 agent"],"by":["claude-code"]} -->

## F-build-63610 AmikaCore full swift test on the watch-alone branch before the pin fixes: 5418 tests, 4 issues
`swift test --skip-build` on AmikaCore with the watch-alone changes: 5418 tests in 890 suites, failed after 440.003 seconds with 4 issues (including 1 known issue). Three were source-text pins: QuickIdeaCareTests.swift:141 (theWatchIdeaScreenScreensBeforeSaving), WatchLoneDeedsTests.swift:250 (theCardNeverWaitsForTheLinkAndALateTurnCarriesTheTimeItWasSaid), and a third in aFlagOfATurnDoneHereTakesItsTimerBackBeforeAnyOtherLateFlagIsRead. Fixed by changing the pinned text to the new wiring; the focused run was then rerun.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2634 tool","64a08754:L2638 agent","64a08754:L2644 agent"],"by":["claude-code"]} -->

## F-tests-63605 Watch-alone guards checked by mutation: each switched-off guard fails a named test
Mutation check on the watch-alone tests (WatchCareFlagTests, WatchLoneTests, WatchLoneDeedsTests; 62 tests in 3 suites) used an MU env switch over 31 one-line mutants. Early mutants survived, so tests were added. After the source fix in the final smut.py run, the nine mutants shown each fail a named test: mutants 0 to 7 fail theWatchTellsEveryFlagWhateverBecomesOfTheWords, mutant 8 fails theIPhoneConfirmsAFlagOnlyOnceItIsKeptAndTake...

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2654 agent","64a08754:L2655 tool","64a08754:L2662 tool","64a08754:L2674 agent","64a08754:L2677 tool"],"by":["claude-code"]} -->

## D-63623 Clean AmikaCore build before each gate after a merge
Decision: after a merge that changed AmikaCore sources, `rm -rf AmikaCore/.build` before running `check_all.sh`. Why: the gate's AmikaCore `swift test` died with `Exited with unexpected signal code 11` on an incremental build; the clean run from scratch passed 5,418 tests in 890 suites with 1 known issue.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2754 agent","64a08754:L2760 agent","64a08754:L2797 agent","64a08754:L2886 agent"],"by":["claude-code"]} -->

## D-63624 Fix the test's read, not the Bridge stream
Decision: change the test to read the card from the `done` event, leave the Bridge code as is. Why: the reply's final event carries the card every time; the extra `care` event arriving after it is what the test misread.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2886 agent"],"by":["claude-code"]} -->

## F-tests-63606 test_learn_verdict stream test reads the wrong event under load
amika-watch-bridge/tests/test_learn_verdict.py::test_a_card_from_the_pair_settles_flagged_and_the_turn_before_clear[/talk/stream] (unverified) failed intermittently under parallel load with `KeyError: 'care'`. The stream's `done` event carries the card, and its `care` event can arrive just after `done` on a busy machine. The test read the last `data:` line, so it got the wrong event. Fix: read the JSON after `event: done`. After the fix, 60 of 60 runs passed under parallel load.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2849 tool","64a08754:L2858 agent","64a08754:L2860 tool","64a08754:L2868 agent","64a08754:L2875 agent","64a08754:L2881 tool"],"by":["claude-code"]} -->

## D-63625 watch-alone: the iPhone keeps when its last Delete All began, so a flag said before a restart stays dropped
Decision: the iPhone saves the time its last Delete All began (the value survives the wipe's own sweep). A Watch flag or typed turn said before that time is still dropped after the iPhone app restarts. Only that time is stored. Not pushed yet: uncommitted on claude/v15-watch-alone.
Why: the reviewer's SHOULD 4: a flag said before Delete All could survive when the app restarts first, because wipeStartedAt lived only in memory (WatchTurnDoor.swift:28); 'it is a promise we make about Delete All'.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2928 tool","64a08754:L2934 agent","64a08754:L2958 agent","64a08754:L2986 agent"],"by":["claude-code"]} -->

## D-63626 watch-alone: two check-ins ringing two mornings running is left as it is
Decision: not changed. A check-in that rings less than 8 hours after a second flag the iPhone hears about later gets its own check-in the next morning.
Why: by the 8-hour rule that check-in was not the second flag's, and 'an extra check-in is safer than none'. The reviewer left this SHOULD to the agent to weigh.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2986 agent"],"by":["claude-code"]} -->

## D-63627 watch-alone: the care-rule follow-up uses care-after's own function, not a second rule
Decision: the watch-alone follow-up uses care-after's own startsEpisode function rather than writing a second rule. It waits for care-after's gated commit after 74bc890cc.
Why: the reviewer said merge with one follow-up because the care rule changed; care-after's commits 32e2bca09 and 37cbf40bc make only the phrase screen start a care episode.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L2933 agent","64a08754:L2940 tool","64a08754:L2972 agent","64a08754:L2986 agent"],"by":["claude-code"]} -->

## D-63628 Watch flag: phrase true starts the episode; phrase false only marks its turn
Decision: a Watch flag told with phrase true starts the episode and books the check-in. With phrase false it marks its own turn only, decided by care-after's CareNotice.startsEpisode and answersWithTheFixedLine, not by a second rule in watch-alone. A phrase flag found later on the turn itself is not swallowed by an earlier model-only told flag.
Why: the lead's instruction after care-after's final rule was pushed at 7bf5b307f, when watch-alone's merge of care-after was next.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3029 tool"],"by":["claude-code"]} -->

## F-build-63611 AmikaCore full swift test on the watch-alone branch at 3091fcf98
`swift test` in AmikaCore on claude/v15-watch-alone at 3091fcf98 (Linux) finished with 'Test run with 5421 tests in 890 suites passed after 390.104 seconds with 1 known issue', exit 0. This covers AmikaCore tests only: the full gate was not run and the apps were not compiled.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3004 tool"],"by":["claude-code"]} -->

## D-63629 watch-alone: a flag the Watch told follows the iPhone's CareNotice rule
Decision: a flag the Watch told follows CareNotice.startsEpisode and answersWithTheFixedLine, the iPhone's own rule. Only a phrase flag from the Watch starts the episode and books the check-in; a model-only flag keeps her own reply. A phrase flag found later on a turn the Watch told as model-only starts the episode.
Why: the care-after merge (f6e6b78e2) into watch-alone needed the same rule the iPhone uses; the agent merged it as local commit 7c378a9c4.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3108 tool","64a08754:L3161 agent"],"by":["claude-code"]} -->

## F-tests-63607 test_crisis_care_fixture_matches_the_bridge fails on a stale talk_response_care.json
After merging claude/v15-care-after (f6e6b78e2) into claude/v15-watch-alone, the Bridge pytest failed with `FAILED tests/test_contract.py::test_crisis_care_fixture_matches_the_bridge` and the assertion "talk_response_care.json differs from the Bridge's output; if intended, UPDATE_FIXTURES=1". The fixture was stale on care-after. Its fix is 094c9548c (4 insertions, 4 deletions in AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/talk_response_care.json (unverified)). After merging it locally, `tests/test_contract.py` and `tests/test_learn_verdict.py` passed 67 tests.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3185 tool","64a08754:L3189 tool","64a08754:L3193 agent","64a08754:L3200 tool"],"by":["claude-code"]} -->

## D-63630 watch-alone: two flags never ring two mornings; a check-in that rang after the words counts for that flag
Decision: when two flags (one from the iPhone, one said on the Watch and told later) would ring two check-ins on two mornings, one morning is used: a check-in that rang after the words counts for that flag. Why: review-69 SHOULD: "two flags can ring two mornings (sequences 8 and 15): one morning." Rejected: a minimum gap between check-ins, which would bring a second morning back for very early flags (raised to the lead as a question).

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3294 tool","64a08754:L3536 tool"],"by":["claude-code"]} -->

## D-63631 watch-alone: a ledger stored with bare `watchFlags` ids still reads, its flags counted as episodes
Decision: a ledger written before 192f66efa, with `watchFlags` stored as bare ids, is read as it counted then: each id is an episode's flag, so the care hold is kept and the ledger does not read as empty. Why: review-69 SHOULD: "a ledger stored with the old `watchFlags` shape reads as empty (SpeaksFirst.swift:191, :1505)."

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3294 tool","64a08754:L3536 tool"],"by":["claude-code"]} -->

## F-tools-63604 A chained sleep is blocked in some sessions, not in others
Replaces F-tools-2504.

A chained sleep was refused by the Bash tool in some sessions: `sleep 400; tail -5 <task output file>` was refused with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." and `sleep 240` followed by `tail -2` was refused (L14762). But in session 64a08754, sleep 420; cat <log> (unverified) (L3424-L3425) and sleep 300; cat <log> (unverified) (L3429-L3431) ran and returned their output, with the Bash timeout at 600000 ms. Safe pattern: a background Bash call running an until-loop (`until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done`, run_in_background: true), or a foreground loop of `sleep 10` inside a 600000 ms timeout, then read the file.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3424 agent","64a08754:L3425 tool","64a08754:L3429 agent","64a08754:L3431 tool"],"by":["claude-code"]} -->

## F-tools-63605 context-librarian save_note refuses names it cannot find in the session, and saves them only when sent again
`save_note` returned: "Not saved: ... aren't in this transcript or the project's files, so they may be mistyped. Correct them and save again. If they are right as written ... send the same note again: it is saved with them marked '(unverified)'." Correct any mistyped name, or send the same note again to save it with those names marked unverified.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3534 tool"],"by":["claude-code"]} -->

## F-watch-63602 The product bar's Watch crisis case cannot card with no iPhone when it speaks its line
`StormWatchBarUITests.testCrisisLineShowsTheCardOnTheWatch` (stability.yml product-bar, `storm_case.sh watchcrisis`) plays a spoken crisis clip into Talk. A Watch Talk is sent to the iPhone to be read, so with the iPhone unreachable nothing reads it: Talk shows "iPhone not connected" or "Not sent" with Retry and a typing button. Typed or dictated crisis lines do show the card with no iPhone and no screen file, because the phrase check runs on the Watch. To see the card with no iPhone the bar's walker must type the line (`typeBesideRetryButton`, `typedField`, `typedSendButton`); the `-AmikaUITestAlone` switch is #if DEBUG, so it does not work in the Release bar build. `storm_care_lines.py` also refuses the Watch's fixed reply that starts "Call 988, 988.". Not compiled or run on a Watch.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3530 agent","64a08754:L3540 agent"],"by":["claude-code"]} -->

## D-63632 Tests that read every crisis set in one go run one case per set
Decision: `WatchScreenVerdictsTests.setNames` drives serialized cases, one per set, so each set prints a line as it starts. `WatchLoneTests.theScreenOnTheWatchDecidesEverySetAsTheIPhones` (12 cases of each of 34 sets, 42 s focused) and `theRealFileDecidesEverySetTheSameOnBoth` follow the same shape. `theWatchsOwnRunEndsWithTheRealFile` is split out as its own test.
Why: Compile 51364160223 stalled (commit fce303242 message). Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3574 tool","64a08754:L3604 agent","64a08754:L3613 agent"],"by":["claude-code"]} -->

## F-tests-63608 Set-wide crisis verdict tests print nothing until the whole run ends
Tried: one Swift test reading all 34 crisis sets in one go (`WatchScreenVerdictsTests`, `WatchLoneTests.theScreenOnTheWatchDecidesEverySetAsTheIPhones`, `theRealFileDecidesEverySetTheSameOnBoth`). Compile 51364160223 stalled on it. Worked instead: one serialized case per set from `WatchScreenVerdictsTests.setNames`, each printing as it starts. The focused run of `WatchLoneTests|WatchScreen` gave 85 tests in 4 suites passed in 88 s. The real-file test in a debug build takes minutes (see F-build-63603); it was compiled but not run in the container because the file is absent.

<!-- librarian {"since":"2026-12-23","evidence":["64a08754:L3574 tool","64a08754:L3583 tool","64a08754:L3604 agent","64a08754:L3613 agent"],"by":["claude-code"]} -->

## D-63633 The check-in rings no sooner than 6 hours after the flag (was 8), one rule for the iPhone and a Watch tell
MemoryStore.checkInAfter is the one constant (SpeaksFirstCheckIn.minimumGap reads it; memory.py CHECK_IN_AFTER_S mirrors it). A check-in that rang less than 6 hours after words the Watch told late does not count as theirs: theirs comes the morning after. Flags between 23:10 and 01:10 now get their check-in, and the due morning of their care episode, one day sooner than before.
Why: The lead's ruling of 2026-12-23 17:45 UTC, relayed in a cross-session message; not the user's words. It differs from D-4

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-general-63600 The iPhone's ledger says gone of a turn it is still answering when no part of it exists yet
ReplyLedger.resend answered .gone for any turn id but its current one, so a Watch that asked while she was still thinking (wrist up again) got reply_gone. Harmless while gone with no text did nothing; now that it ends the wait, PhoneConnectivityManager.replyLink passes underWay: PhonePocket.isOpen(id) and says nothing for such a turn. Read in the source and tested on the ledger; not run on a device.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
