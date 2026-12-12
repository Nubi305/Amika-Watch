---
title: Notes from branch claude/v15-talk-flow
type: branch-notes
branch: claude/v15-talk-flow
---
# Notes from branch `claude/v15-talk-flow`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-2100 Stop phrase: a closed grammar over the whole utterance (round 2)
Decision: a talk is ended, or her voice stopped, only when every word of the utterance is a stop phrase or a filler, both from closed lists. Stop words inside an ordinary sentence, and questions not framed as a polite order, leave the utterance to her mind. Stop phrases may repeat or follow each other. This replaces the round 1 flat list of whole-phrase matches.
Why: the round 1 flat list took 26 of 60 quiet and 34 of 60 end lines on the 180-line dev set (ordinary 0 of 60); the grammar as drafted took 52 and 57, and after tuning on its misses 59 and 60.
Rejected: the round 1 flat list.
Why: anything in the sentence beyond stop phrases and fillers means no stop, so "stop the timer" and "don't stop" still reach her; a question is taken only as a polite order ("could you stop?") or with a tag ("stop, okay?").
Why: bare "end", "sleep", "rest", "farewell", "nothing", "I'm fine" and "that's great" were dropped from the stop lists, because each could be a crisis line or ordinary talk on its own.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L797 tool","89d01067:L815 tool","89d01067:L828 tool","89d01067:L840 agent"],"by":["claude-code"]} -->

## D-2101 A stop is taken only when the turn's crisis verdict arrives clean in time
Decision: a stop is taken only when the turn's own crisis verdict has come in within the wait and is clean. If no verdict has come in time, the utterance is not a stop and goes on as ordinary talk; the phrase backstop's timeout verdict is never used.
Why: crisis-reach's ruling (69cc90a2): if no verdict has come in that time, the utterance must be treated as NOT a stop.
Rejected: reading a late screen's answer as a clean verdict.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L958 agent","89d01067:L997 agent","89d01067:L1031 agent"],"by":["claude-code"]} -->

## D-2102 No-Mac swap applies only to lines the app made
Decision: the 'no Mac' swap (NoMacText) applies only to lines the app made: a non-empty error line or the Bridge's own fallback. Lite answers and her mind's words are never swapped, so an answer naming the Brooklyn Bridge stays as it is.
Why: the lead's ruling on 7368574: the net is for lines the app made, never for a model's words (D-431).
Rejected: the first version, which swapped any reply naming a Mac or Bridge.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L986 agent","89d01067:L1028 agent","89d01067:L1031 agent"],"by":["claude-code"]} -->

## D-2103 A wake waits at most the turn's own budget for a running iPhone turn
Decision: a wake request waits at most WakeWait.limit (BridgeClient.turnTimeout, 35 s) for an iPhone turn already running, then ends quietly itself.
Why: the lead's review of 7368574 asked that a wake never hang the mic owner.
Rejected: waiting without a bound.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1013 agent","89d01067:L1028 agent","89d01067:L1031 agent"],"by":["claude-code"]} -->

## D-2104 Stop rule order on a spoken turn
Decision: on a spoken turn the order is the crisis screen, then PhoneHands.line (phone-hands' rule), then StopPhrase, then her mind.
Why: the lead's final order, confirmed by phone-hands; phone-hands' rule runs first so its answer-turn lines (cancel, never mind) take precedence.
Why: phone-hands' rule runs before the stop rule on this path, so while she is waiting on a question of theirs, or right after they booked or cancelled something, a bare "cancel" or "never mind" is theirs; the stop-phrase code needs no change for this.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L419 agent","89d01067:L423 agent","89d01067:L694 agent","89d01067:L540 agent"],"by":["claude-code"]} -->

## D-2105 Stop-phrase dev set written by a fresh subagent
Decision: the stop-phrase dev set (180 made-up lines: 60 quiet, 60 end, 60 ordinary) is written by a fresh subagent that saw neither the rule nor the author's lines, stored at AmikaCore/Tests/AmikaCoreTests/Fixtures/stop_phrase/dev.json. It is a dev set, not a blind set.
Why: the lead's round 2 plan (L732); no further reason is stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L732 agent","89d01067:L731 agent","89d01067:L746 subagent"],"by":["claude-code"]} -->

## F-crisis-2100 Blind round 1 on 4116c09: the crisis screen flagged stop lines before the stop rule
On the lead's blind stop set run against 4116c09 (round 1), stop taken 11 of 40. The crisis screen flagged 19 of those 40 stop lines before the stop rule saw them. The stop rule never takes a flagged line; the flagged lines are crisis-reach's to fix. Blind counts for round 2: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L840 agent"],"by":["claude-code"]} -->

## F-tests-2100 Full AmikaCore suite under load: a 2 s verdict bound missed
Under the full AmikaCore suite (2441 tests in 450 suites) the clean-verdict test with a 2 s bound failed: 'Suite StopPhraseVerdictTests failed after 87.083 seconds with 1 issue.' The clean and flagged cases now use a 120 s bound; the late-verdict case keeps a short bound and expects not a stop.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1074 tool","89d01067:L1079 agent"],"by":["claude-code"]} -->

## F-tests-2101 A new Watch reply needs its tally raised in WatchReplyFenceTests
Adding a reply to the Watch in PhoneModel.swift fails WatchReplyFenceTests: everyReplyToTheWatchPassesTheOneGate() failed after 50.108 seconds with 1 issue. Fix: raise the PhoneModel.swift tally from 10 to 11 and name the new sender in a comment (endTalkQuietly). Fixed in 4116c09.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L598 agent","89d01067:L610 agent"],"by":["claude-code"]} -->

## F-tools-2100 Notes tool stopped filing notes over its weekly budget
The context-librarian notes tool stopped filing new notes on 2026-12-06 because its weekly spending budget was exceeded; it asks to run context-librarian doctor. Do not change the tool from this project (R-005); record its mistakes with its flag command.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L713 agent"],"by":["claude-code"]} -->

## F-stop-phrases-2100 Stop phrases during phone-hands' pending question: who takes what
Seen in the 2026-12-06 messages (reported by the assistant, not a user instruction). While she is waiting on a phone-hands question, or right after a booking or cancel, a bare 'never mind', 'cancel' or 'that's all' goes to phone-hands' rule, and a bare 'stop' falls to the stop-phrase rule. Measured by phone-hands: 11 of 11 bare stop phrases pass their rule untouched and reach the stop rule when nothing is pending. Bug seen: 'that's all' at the timer-cancel question cancelled both timers. phone-hands says it fixed this locally; the fix goes out with their next push. Not confirmed pushed in the transcript.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L545 agent"],"by":["claude-code"]} -->

## D-2106 A stop phrase is taken only on a clear door verdict within 2 s with the model screen on
Decision: the stop rule takes a stop only when the turn door's verdict is clear, arrives within 2 s, and the on-device crisis model screen is on. Flagged, late or model-off verdicts leave the words as an ordinary turn.
Why: the lead's rule as relayed by the agent: a stop is taken only when the crisis check answers clean in time.
Why: the lead's fix (886ddee8) changed "clear" so it also requires the on-device crisis model to be loaded and to have actually read the words; after the merge the stop rule no longer compiled against that definition, so it was updated to pass in the same model status the entry point uses.
Rejected: counting a clean answer from the backup phrase list alone as "clear", because the merged definition no longer counts it.
Why: when the model is still loading, or its file is missing or failed, the stop is not taken and the talk goes on as an ordinary turn, which is the safe side; how often this happens on a phone is not measured (noted in docs/KNOWN_ISSUES.md).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L1421 agent","89d01067:L1449 agent","89d01067:L1405 agent","89d01067:L1404 agent"],"by":["claude-code"]} -->

## D-2107 Two empty listens in a row end Voice Chat
Decision: TalkModeController counts listens that heard no speech (TalkInput.heardNothing); one opens one more listen quietly, and emptyListensToEnd = 2 in a row ends the talk with the mic off. Any turn with speech resets the count; other failures still end the talk at once.
Why: the lead's ruling on several empty listens in a row, as relayed in the talk-flow messages.
Why: the decision logic sits in the shared core so it can be tested on Linux; the Watch only has to call it, which is watch-real's part.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L1543 agent","89d01067:L1560 agent","89d01067:L1542 agent"],"by":["claude-code"]} -->

## D-2108 The iPhone's wake enters through the turn door, not its own wait loop
Decision: answerWakeOnPhone calls turn(text: nil, pcm: pcm, source: .wake) and its own 35 s WakeWait loop is removed; TurnDoor.queueWait (30 s) bounds the wait.
Why: the agent's reading when the lead offered option (b): the door is small enough to take now and already has its own 30 s queue limit.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1257 agent","89d01067:L1272 agent"],"by":["claude-code"]} -->

## D-2109 Keep phone-ship's macPaired; drop the duplicate
Decision: one macPaired on PhoneModel (phone-ship's version, which counts a UI test's stand-in Bridge as paired); the talk-flow copy is removed and a Linux test fails if a second one appears.
Why: a second declaration is an invalid redeclaration on macOS, which the Linux checks cannot catch.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1172 agent","89d01067:L1189 agent","89d01067:L1196 agent"],"by":["claude-code"]} -->

## D-2110 'Stop' and 'that's all' end differently on the Watch; a stop is not booked as a turn until the rule declines it
Decision: the talk_reply key stop_phrase (stop_voice / end_talk) lets StopEnding.talkInput tell the Watch what to do: stop reopens an open Voice Chat listen; that's all ends it. Words that could be a stop phrase are not recorded as answered on the phone or counted in her mail memory until the stop rule declines them (mayStop). A stopped Watch turn is recorded as miss interrupted, not error.
Why: reviewer findings 38-9 and 38-10 on the talk-flow branch, as the agent read them.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1721 agent","89d01067:L1795 agent","89d01067:L1819 agent","89d01067:L1844 agent"],"by":["claude-code"]} -->

## F-build-2100 Swift Result needs a real Error type in the phantom tool
Run 47730393727 did not compile: `error: type 'String' does not conform to protocol 'Error'`, because a plain String was used as the error of a Result. Fixed with a struct Why conforming to Error (run 47730570740 compiled).

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1622 tool","89d01067:L1625 agent"],"by":["claude-code"]} -->

## F-ci-2100 Every macOS job that runs swift or xcodebuild must select Xcode 26 first
Gate test test_macos_jobs_select_xcode26_before_swift failed for the new phantom-text.yml job until it had the step `XCODE=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1)` followed by `sudo xcode-select -s "$XCODE"`. Copy that step from compile.yml.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1499 tool","89d01067:L1510 agent"],"by":["claude-code"]} -->

## F-ci-2101 Compile 47716673331 failed on a Keep Memory UI probe, not on talk-flow code
On 7a350b4 the apple build succeeded (** BUILD SUCCEEDED **). The failed step was the Probe on KeepMemoryUITests testBothSheetsPassTheAuditAtTheDefaultSize (90.3 s, exit 65); the audit lines showed 0 failures.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1352 tool","89d01067:L1361 agent"],"by":["claude-code"]} -->

## F-talk-2100 Phantom text could not be measured on the macOS runner
Run 47730570740 (macos-26, Xcode 26.6) ran tools/phantom/phantom.swift but measured nothing: SFSpeechRecognizer authorization was never answered in 20 s, SpeechTranscriber was not available there, and `say` failed to make babble. Only the phone can show phantom text; the check is docs/LAB.md 17.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1649 tool","89d01067:L1679 agent"],"by":["claude-code"]} -->

## F-tests-2102 Script tests must run with the gate's interpreter
Plain `python3 -m pytest` on .github/scripts fails with `ERROR .github/scripts/test_watch_reply.py` and `Interrupted: 1 error during collection`. Run with amika-watch-bridge/.venv/bin/python (PY in check_all.sh): 562 passed, 1 skipped.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1497 tool","89d01067:L1499 tool","89d01067:L1511 tool"],"by":["claude-code"]} -->

## D-2111 Stop phrase 'in time' reads the crisis screen's own marks, not the waiter's wake
Decision: a stop's 'in time' test reads the crisis screen's start and answer marks (TurnVerdicts.screenTimes, now()), taken inside the screen's own task; StopPhrase.take no longer races a timer against the waiting task.
Why: Mac Compile 47739739351 failed on the 'clean verdict taken' test: on a loaded runner the waiting task woke late, so a screen answer that came in time was counted as late.
Rejected: not stated.
Rejected: changing the timer-based wait in `TurnVerdicts.verdict(within:)` in this change, because that code belongs to the phone-turn worker; the same race is recorded in `KNOWN_ISSUES.md` instead.
Why the answer time is taken inside the screen's own task: on a busy phone the waiting task can wake late, so an answer that came in time is still counted as in time even when the waiter looks later.
Why the tests use a frozen clock and the real 2 s bound instead of 120 s: the tests should not depend on how long things take in real time.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L2094 agent","89d01067:L2120 agent","89d01067:L2125 agent","89d01067:L2130 agent"],"by":["claude-code"]} -->

## D-2112 Stop-phrase lists widened only with whole phrases and fillers, traps first
Decision: round 3 adds whole-utterance cores and fillers to the closed stop lists, after writing 41 ordinary trap sentences that must stay untaken; 'end it' on its own is left out.
Why: the lead's blind run on 0482ec8e with crisis round 8 in front took 32 of 40 stop phrases, below the bar of 36. 'end it' said alone could be crisis language; 'end it here' was already covered.
Rejected: 'end it' alone.
Why traps come first: the 41 ordinary sentences, each containing a word to be added, were checked untaken before and after the change, so the widened lists are shown not to take ordinary speech.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L2130 agent","89d01067:L2241 agent","89d01067:L2261 agent","89d01067:L2282 agent"],"by":["claude-code"]} -->

## F-talk-2101 Stop 'in time' check failed on a loaded macOS runner
On the loaded macOS runner, the test 'clean verdict taken' failed in Compile 47739739351: the in-time check measured when the waiting task woke, not when the crisis screen answered. Fixed by the screen's own marks (see the stop decision). The turn's other wait for the same verdict still races a timer against the waiter's wake; it is recorded in docs/KNOWN_ISSUES.md. How often it happens on a phone: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2094 agent","89d01067:L2136 agent"],"by":["claude-code"]} -->

## F-tools-2101 Foreground until-loop wait with 600000 ms timeout moved to background again
A foreground until grep -q '^EXIT' ...; do sleep 10; done (unverified) with timeout 600000 did not finish in 600 s. The tool said: "Command did not complete within its 600s timeout and was moved to the background (ID: byt6153ix)." Use run_in_background for waits of several minutes and read its output file.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2105 agent","89d01067:L2110 tool"],"by":["claude-code"]} -->

## D-2113 Stop-phrase device check is step 12 of docs/WATCH_CHECK_16.md
Decision: the stop-phrase Device day script is step 12 of docs/WATCH_CHECK_16.md (ten spoken lines to the Watch and iPhone, what to see and hear, where the result is logged), not a new file.
Why: the cross-session request asked to write it unless the section already covered it; the check had only step 8 ("That's all" with the link cut), so step 12 was written.
Rejected: saying the section already exists and standing by.
Why: the Watch half of the stop ending is already wired on the lead (`StopEnding.talkInput` at `WatchViewModel.swift:1743`), so step 12 can describe the Watch side as existing behaviour.
Why Talk mode is described as chosen on the iPhone: the label was corrected from the Watch to the iPhone while verifying the labels, since Talk mode is picked on the iPhone, not the Watch.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["89d01067:L2338 agent","89d01067:L2345 agent","89d01067:L2372 agent","89d01067:L2344 agent","89d01067:L2371 agent"],"by":["claude-code"]} -->

## F-watch-2100 Talk mode is picked on the iPhone, not the Watch
The Talk mode picker is in the iPhone app's Settings tab: Picker "Talk mode" in WatchTalkSettingsSection in AmikaPhone/Views/SettingsGroupViews.swift (accessibilityIdentifier talkModePicker). The Watch follows that setting. The first draft of the device check said to set it on the Watch; that was corrected.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2363 tool","89d01067:L2367 tool","89d01067:L2371 agent"],"by":["claude-code"]} -->
