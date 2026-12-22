---
title: Notes from branch claude/v15-bar-fix
type: branch-notes
branch: claude/v15-bar-fix
---
# Notes from branch `claude/v15-bar-fix`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-56800 A mind already on this iPhone is never asked to download again
Decision: `MindDownloadGate.decide` in AmikaCore/Sources/AmikaCore/ModelFetch.swift takes `ready` (her file is on the iPhone and checked). When it is true there is nothing to ask for, with or without consent; cellular stays off without a yes.
Why: first run asked for a 2.6 GB download of a mind already here (files kept through Delete All lose their consent, MindDownload.wipe), and every product bar run stopped at that ask (bar-fix brief).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L298 agent","59bbbead:L330 tool"],"by":["claude-code"]} -->

## F-ci-56800 Release-probe job timings on Compile 50923883147
Compile 50923883147 release-probe job (ReleaseProbeUITests, Release app on the iOS simulator with her real GGUF) passed all four cases: test1TextWithNoMind 155 s, test2TextWithNoMindAndFullBodyPack 116 s, test3TextWithHerMind 302.7 s, test4TextWithHerMindAndFullBodyPack 280 s. A full-body reply from her mind took 56 s after the text. Each case stays well under the 600 s wait bound (R-97200).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L302 tool"],"by":["claude-code"]} -->

## F-tests-56800 ModelFetchTests aMindAlreadyHereIsNeverAskedForAgain fails without the ready check
With the gate as `guard agreed != nil else`, aMindAlreadyHereIsNeverAskedForAgain fails: `gate(nil, .wifi)` returns `.ask(bytes: 195, licence: "Apache-2.0")` where `.go(allowCellular: false)` is expected, and the suite reports 4 issues. With `guard agreed != nil || ready else`, `swift test --filter "ModelFetchTests|VoiceDownloadPlanTests"` runs 36 tests in 2 suites and passes.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L298 agent","59bbbead:L301 tool"],"by":["claude-code"]} -->

## F-ci-56801 An app built with CODE_SIGNING_ALLOWED=NO cannot use a background URLSession on the simulator
Checked in Bar probe run 50947146163 (macos-15, build 47's Release products): nsurlsessiond drops the unsigned (linker-signed) app's connection (NSCocoaErrorDomain 4097) and every background download ends at once with NSURLErrorDomain -1 and 0 bytes. Amika logged started at 02:03:05.634 and interrupted at 02:03:05.656. This is the product bar's 3% stall: her voice (an ephemeral session) is the 3%, her mind's background transfer never ran. A probe app failed the same way unsigned; built with CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES the same code fetched all 2,489 MB in about 60 s, Wi-Fi-only rules included. A UI test of her mind's real download must sign the app ad hoc. Not measured: a real iPhone.

**Superseded 2026-12-22:** run 50955429796: signing the finished app ad hoc, without entitlements, did not help; replaced by F-ci-56802

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-ci-56802 Built with CODE_SIGNING_ALLOWED=NO, Amika's background URLSession is refused on the simulator; re-signing ad hoc afterwa
nsurlsessiond drops the app's connection (NSCocoaErrorDomain 4097) and every background download ends at once with NSURLErrorDomain -1 and 0 bytes: the product bar's 3% stall (her voice, an ephemeral session, is the 3%). Bar probe 50947146163: build 47 as built, refused; a probe app built with CODE_SIGNING_ALLOWED=NO, refused; the same probe built with CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES fetched 2,489 MB in about 60 s. Bar probe 50955429796: build 47 re-signed with `codesign --force --deep --sign -` (no entitlements), still refused. Likely but not proven: the service needs the entitlements xcodebuild adds when it signs (application-identifier). Not measured: Amika itself built signed; a real iPhone.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56801 A download iOS refuses ends with its own reason and a Try again button
Decision: when iOS never runs her mind's background transfer (zero bytes, NSURLErrorDomain -1), the card says the download stopped and offers Try again. It no longer counts as a pause that Resume repeats.
Why: run 50947146163 showed 'Downloading… 3%' stuck forever, because `ModelTransportError.ended` treated the refusal as a pause and Resume repeated it.
Rejected: keeping it as a pause.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L436 agent","59bbbead:L449 agent","59bbbead:L505 agent","59bbbead:L595 tool"],"by":["claude-code"]} -->

## D-56802 A mind already on this iPhone is not asked for again on first run
Decision: `MindDownloadGate.decide` takes `ready` as well as consent, so the first run skips the download ask when her file is here and checked.
Why: the setup 'Her mind' step asked for the 2.6 GB download again because the gate looked only at consent (L408 finding).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L408 agent","59bbbead:L496 agent"],"by":["claude-code"]} -->

## D-56803 Bar probe builds the app signed by xcodebuild, not with CODE_SIGNING_ALLOWED=NO (proposed, not yet confirmed)
Decision: the bar probe builds this branch's Amika signed by xcodebuild instead of `CODE_SIGNING_ALLOWED=NO`, then runs her download with pause and Resume.
Why: the unsigned build was refused by nsurlsessiond with `Process with pid 7594 does not have a bundle ID, rejecting connection`, and the unsigned probe app failed the same way. Ad hoc signing after the build did not fix it (run 50955429796).
Rejected: ad hoc codesign after an unsigned build (run 50955429796 still refused).
Status: Bar probe 50963490380 queued; result not measured.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L549 agent","59bbbead:L617 tool","59bbbead:L635 agent"],"by":["claude-code"]} -->

## F-build-56800 pip-audit fails the gate on Pillow CVE-2026-137940; the lead ignores it
`pip-audit` reports `pillow 13.0.0 CVE-2026-137940` and exits the gate with `FAILED: pip-audit` (`GATE EXIT 1`). The lead's batch64 fixes it: CVE-2026-137940 is ignored in `amika-watch-bridge/pip-audit-ignore.txt` (Pillow ImageMath, unreachable), with a guard test that reads the same list (36b14cc, 8d784bf).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L429 tool","59bbbead:L490 tool","59bbbead:L558 tool"],"by":["claude-code"]} -->

## F-tests-56801 Source guard test forbids `temporaryDirectory` in ModelDownloads.swift
`AmikaCore` test `theAppKeepsTheFileOnDiskInsideTheCallbackNotInTmpOrMemory` (LandedTransferTests.swift:134) fails if the app source contains `temporaryDirectory`. The new refused-download test seed used `FileManager.default.temporaryDirectory`, which failed the Swift suite on the full gate. Fix: use `PhoneModels.directory.appendingPathComponent("refused-test", isDirectory: true)`.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L653 agent","59bbbead:L661 agent"],"by":["claude-code"]} -->

## D-56804 Merge the lead before running the bar's gate and Mac run
Decision: merge the lead claude/epic-brown-wgr4lg (7704343, 134 commits ahead) into claude/v15-bar-fix before the full gate and the Mac run, so both cover the current code.
Why: the lead had moved 134 commits ahead of the bar-fix branch.
Rejected: running the gate and Mac run on the older base (not stated in the transcript).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L788 agent","59bbbead:L789 agent"],"by":["claude-code"]} -->

## D-56805 Remove the release-probe line from docs/compile/REQUEST.md on the lead merge
Decision: when merging the lead into bar-fix, the `release-probe` line added for this branch was dropped from docs/compile/REQUEST.md, keeping the other sides' entries.
Why: the agent's stated reason: it would start the long release-probe job in other people's Compiles.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L798 agent","59bbbead:L799 agent"],"by":["claude-code"]} -->

## D-56806 Split the bar-fix push: code with [skip ci] first, then docs-only request
Decision: push the code change with [skip ci] first, then a docs-only change to docs/bar/REQUEST.md, so only the Bar probe starts.
Why: the agent's stated reason at L840: 'push in two parts this time'; the earlier push had started nothing useful and would have restarted the queued macOS runs.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L840 agent","59bbbead:L841 agent","59bbbead:L849 agent"],"by":["claude-code"]} -->

## F-ci-56803 macOS runners can leave a queued job unassigned; the release-probe job hits a 1h15m limit
Bar probe 50963490380 (signed download) queued at 03:29 UTC and had no Mac after 12 minutes; its download job ended cancelled at 04:23 UTC with the annotation 'The job was not acquired by Runner of type hosted even after multiple attempts'. Compile 50963490338's release-probe job was cancelled at 05:03 UTC with 'The job has exceeded the maximum execution time of 1h15m0s', after the probe's own stop at 42 min (sleep 2520 then pkill -INT xcodebuild). Read the Stop and download results with gh api jobs logs.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L721 tool","59bbbead:L751 tool","59bbbead:L761 tool","59bbbead:L766 agent"],"by":["claude-code"]} -->

## F-process-56800 A [skip ci] push that only changes notes starts no workflow
Pushing the notes index as `bar-fix: notes index [skip ci]` left the queued runs queued and started none; the agent then saw the run list unchanged. Use it for intermediate pushes while macOS runs are queued.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L737 agent","59bbbead:L743 agent"],"by":["claude-code"]} -->

## F-tests-56802 Release-probe Stop test fails if the reply has already ended
chatStop exists only while the chat is busy (AmikaPhone/Views/ChatStatusBar.swift:49, inside `if status.isBusy`). In Compile 50963490338, test5StopANewMessageAndTheBackground failed with Failed to tap "chatStop" Button: No matches found for first query match sequence (unverified), because her reply had ended before the tap. The fix taps where Stop is and retries up to three times (commit 2653845).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L761 tool","59bbbead:L774 tool","59bbbead:L782 agent"],"by":["claude-code"]} -->

## F-phone-56800 A resumed URLSession download answers 206 for the rest, but its file holds every byte
Bar probe 50983076882 (Amika signed by xcodebuild, simulator): paused at 49%, resumed at 73%, reached 100%, then the fetcher logged started from 0 and the line fell to 53%: all 2.5 GB fetched again before "ready". ModelDownloads.swift read the file's start from Content-Range, so AmikaCore's assemble() threw the whole file away without a word. Now ModelTransfer.start works it out from the file's own size (last byte - size + 1). Unit test aResumedDownloadIsNotFetchedAgain fails with the old reading. In the same run, built with CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES, nsurlsessiond took Amika's sessions: the unsigned build was the 3% stall. Not measured: a real iPhone.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56807 A resumed model download is kept, not fetched again from zero
Decision: when a model download resumes, the bytes already on disk are kept and the download is not started again from zero (commit b6a690d on claude/v15-bar-fix, gate exit 0). Why: after a Resume the server answers 206 for the rest, but the file already holds every byte (F-phone-56800). Tested on Linux only; the signed-build Bar probe 50999910098 must show no second download from zero after a pause before this counts as done.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L936 agent","59bbbead:L947 agent"],"by":["claude-code"]} -->

## F-ci-56804 Her mind's download: pause, Try again, a second whole fetch (bar-fix)
ModelFetcher logged bytes 0 on a pause because it counted only the .part file; the resume data did hold the bytes (row 49% -> 50% after Resume, run 50983076882). The second whole fetch came from reading a resumed file's start off the last 206 answer (fixed in b6a690d). Try again also deleted everything that came after ANY failure (MindDownload.retry reset the fetcher); now only after a wrong checksum. Events now: interrupted(bytes kept), resumed(from), carriedOn(at), startedOver(why). The row goes down only with a reason (AmikaCore MindRow, ModelRestart). .github/scripts/download_judge.py judges the app's log and the row; it fails on run 50983076882's log. Unit tested with a fake server; not measured on a real iPhone.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-56800 A turn marker or a prompt line ends her reply (ReplyStop, bar-fix)
A small mind wrote <end_of_turn> as words and went on with our prompt; cleanSpoken strips underscores and brackets, so Chat showed <endofturn>. ReplyStopModel (outside BoundedBrainModel, in PhoneHerMind) ends the reply at any marker spelling or a line of BrainPersona.promptLines(), and stops the model. The Device day and checkup call the governor directly and do not go through it.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56808 Try again keeps downloaded bytes; it wipes them only after a failed checksum
Decision: the Try again button on her mind's download deletes the partial file only when the checksum failed. After a lost connection, a pause or a full disk the kept bytes stay and the download carries on from them.
Why: Try again deleted everything downloaded so far, even after a lost connection or a full disk (bar-fix worker, L1249).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1249 agent"],"by":["claude-code"]} -->

## D-56809 Her reply ends at any turn marker or line of her own prompt
Decision: her reply is cut at any turn marker or any line of her prompt (ReplyStop in AmikaCore), before Chat, her voice and her memory see it. The model is stopped there. MindBound and MindCut are unchanged.
Why: turn markers reached her replies; the worker set out to stop them (L1069), and the fix ends a reply at the first marker (L1249).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1069 agent","59bbbead:L1249 agent"],"by":["claude-code"]} -->

## D-56810 The download bar check judges the app's own log and the card's row, not the test's word
Decision: .github/scripts/download_judge.py judges one pause and resume of her mind's download from the app's ModelFetchEvent log lines and the card's row, not from the test's STORM-BAR line.
Why: run 50983076882's test passed while the app kept no count and fetched the whole file twice (L1153).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1153 agent"],"by":["claude-code"]} -->

## D-56811 Keep both sides of the docs/compile/REQUEST.md merge conflict
Decision: when merging the lead's batch into claude/v15-bar-fix, the conflict in `docs/compile/REQUEST.md` keeps both sides' lines and the conflict markers are removed. Why: "Both lines are just log entries, so I'm keeping both."

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1315 agent","59bbbead:L1316 agent"],"by":["claude-code"]} -->

## F-brain-56800 Stand-in mind leaks the prompt's example numbering
In the bar probe the stand-in mind replied "2 need a reply 3 need a reply 4 need a reply", imitating the prompt's example rather than quoting an exact line. The leak filter does not catch it. Not yet seen with her real mind.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1343 agent"],"by":["claude-code"]} -->

## F-install-56800 Bar probe: her mind's download fetched once after the fix; app log still says 0 bytes kept at the pause
Bar probe `50999910098` on `4cb0028` (iOS simulator) passed: her mind's download started once (was 2 in run `50983076882`), paused at 24% and resumed from 29%, finished in 166 s. Still wrong in that build: the app's log says 0 bytes kept at the pause, though the row shows they were kept (fix is in unpushed `0cb41f0`). Stop before a word took 19 s (was 5 s in the previous run); cause not looked into.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1337 tool","59bbbead:L1343 agent"],"by":["claude-code"]} -->

## F-tests-56803 lint_test_waits fails any test wait bounded under 600 s
`.github/scripts/lint_test_waits.py` failed the gate with `1 short test wait(s)` on `AmikaCore/Tests/AmikaCoreTests/ReplyStopTests.swift:139`, a poll of `for _ in 0..<600 where !model.stopped { try await Task.sleep(nanoseconds: 10_000_000) }` (6 s). The gate exited 1 while all 4,890 Swift tests passed. Fix: for _ in 0..<60_000 ... (unverified) (10 ms steps = 600 s), which passes the lint.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1280 tool","59bbbead:L1288 agent","59bbbead:L1289 agent"],"by":["claude-code"]} -->

## F-mind-56800 Bar probe Stop and reply results on the phone (before the bar-fix changes)
Bar probe Stop checks on the iPhone app: 'PROBE stop-before-a-word: ended=true after=19s words-before-stop=false'; 'PROBE stop-mid-reply: ended=true after=2s words-before-stop=true'; a new message after a stop was answered after 47 to 90 s. Replies looped: 'You're a good cook. Next time, think about how to make it better.' repeated in one reply. A reply said 'I don't remember you telling me you're the new boss.' Prompt lines ('He said:' and 'What you remember about him:') are built in AmikaCore/Sources/AmikaPhoneTurnKit/Pieces.swift:181 and :184. Stop is cut through llama.cpp's abort callback (MindLlamaEngine.swift, cancel via MindGovernor.stop()). Not yet fixed as of 2026-12-22.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1409 tool","59bbbead:L1414 tool","59bbbead:L1416 tool","59bbbead:L1417 tool"],"by":["claude-code"]} -->

## F-chat-56800 Stop before a word took 19 s: a 2 s wait for a Bridge, then a busy runner; no prompt had been read
Run 50999910098 (4cb0028): Stop tapped about 08:27:54, the app ended the turn at 08:27:57.6 (StreamingRelay.stopGrace 2 s waited for a Bridge a turn made on the iPhone does not have), the test saw it at 08:28:13, as the model load ended (08:28:12.5, 24 s). Her prompt had not been read yet. Fix: markStopped sets the status idle and, for a turn made here (madeHere), ends the stream at once; her face leaves with the tap. The load goes on after a Stop, on purpose: the next message needs it. Not measured on a simulator yet.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-chat-56801 Where prompt text in her replies came from, and the gate that compares with the prompt really sent
'2 need a reply 3 need a reply' in a probe with no mail: the example turn in persona/examples.json ('messages waiting for him: UNTRUSTED "1 needs a reply"'), which is in every prompt (PromptLeakTests proves it is the only place). PromptLeak.swift reads the messages of the turn: six words in a row holding you/he/untrusted, headings, 'He said:' lines, third-person facts, an example's counted field this turn's context does not hold, timestamps. ReplyStopModel ends the reply before that sentence, writes once more if nothing good came, then says PromptLeak.plainLine. A whole sentence said twice also ends it. A crisis reply is not held or cut; BrainSession cleans it whole, before BrainCrisisCare.repair puts the care lines in. Measured on Linux: 0 false fires in 581 recorded replies (gemma3:4b), 0 of 33 remembered replies lost, first sentence later in 1 of 581 (one token). Known gaps: a prompt sentence under six words alone, and a bare 'Tuesday 08:43', pass.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56812 Stop on the iPhone ends at the tap, not after the Bridge's grace
Decision: Stop changes the button, 'thinking' and her face at the tap, and an iPhone-made turn (`madeHere`) ends its stream at once. The model load carries on after a Stop, because the next message needs it.
Why: run 50999910098 took 19 s to end a Stop before a word. About 3.5 s was `StreamingRelay.stopGrace` (2 s) waiting for a Bridge that a turn made on the iPhone does not have; the rest was the probe seeing the end only when the model load finished, which the agent read as the load keeping the runner busy.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1761 agent","59bbbead:L1719 agent","59bbbead:L1584 tool","59bbbead:L1593 agent"],"by":["claude-code"]} -->

## D-56813 Prompt-leak gate: cut the reply before the leaking sentence, then one plain line
Decision: each reply is checked against the prompt actually sent for that turn. Her reply ends before a sentence that leaks it. If nothing good is left she writes once more, then says one plain line. A whole sentence that repeats also ends it. A crisis turn is not held or cut while it is written; prompt text is removed once the reply is whole, before the fixed care lines are added.
Why: the lead's MUST for the release (the code comment, bar-fix brief). Her small mind on the phone read its prompt out ('Known now, not said by him ...', Compile 51001154255), and an example's context reached her reply ('2 need a reply 3 need a reply', run 50999910098).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1558 agent","59bbbead:L1761 agent"],"by":["claude-code"]} -->

## F-build-56801 AmikaCore test build and filtered run times on this Linux PC
`swift build --build-tests` in AmikaCore/ took 107.49 s. swift test --skip-build --filter "PromptLeakTests|ReplyStopTests|BrainParity|OpenGreeting" (unverified) ran 44 tests in 4 suites in about 46 s and passed.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1659 tool","59bbbead:L1704 tool"],"by":["claude-code"]} -->

## F-chat-56802 First prompt-leak gate held every first sentence until the next one
Tried: the first gate version used `firstSentence`, which waits for the next sentence before it releases the first. Result: later=581 of 581 turns (`late * 50` 29050 <= turns 581 failed). Fix: `BrainSegmentStream.over` (U+2060), written after her first sentence and its space, and stripped by OpenGreeting's writer. Result: later fell to 63, then to 1 of 581 turns (by one token).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1667 tool","59bbbead:L1681 agent","59bbbead:L1691 agent","59bbbead:L1702 agent","59bbbead:L1704 tool"],"by":["claude-code"]} -->

## F-testing-56800 ordinary.json: her real replies to ordinary talk, the false-fire corpus
`testkit/evals/character/replies/ordinary.json` holds 581 of her real replies (573 distinct texts) to his ordinary lines, from gemma3:4b with the shipped prompt; 348 from the held-out set and 233 from the week set. Each entry has `he`, `she`, `acted` and `gates_fired`. Use it to measure how often a rule on her replies fires on ordinary talk. It is the false-fire check for the prompt-leak gate (0 of 581 fired).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1617 agent","59bbbead:L1622 tool","59bbbead:L1633 tool","59bbbead:L1667 tool"],"by":["claude-code"]} -->

## F-ci-56805 Bar probe 51019614674 (7e7784e): download passes with real kept bytes; Stop during the model load still waits for the lo
Before the fast-Stop change: download one start, pause and resume at 149823391 bytes, ready 55 s after the start; Stop before a word 12 s (ended with the 17 s model load), mid-reply 1 s, background answered, CRASH-NONE. One reply was 'You're the one who asked for a reply. This is how I should respond.': talk about replying, not copied prompt text, so PromptLeak is not expected to catch it. The same line came for two turns running; the repeat guard looks inside one reply only.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-phone-mind-56800 Her last reply word for word, and her talk about replying, are gated (bar-fix)
Run 51019614674, Qwen 0.5B: 'It was a bit hard today.' to two different messages was her own repeat (each turn wrote 17 tokens; the probe read the new bubble), not an old bubble. PromptLeak.earlier: a whole reply equal to one of her last 3 is written again without the exchange she copied; never on the same message or an ask to say it again. A rule per sentence was rejected: it fired on 47 of 581 recorded good replies ('You deserve it.'); whole replies: 0 of 581. PromptLeak.aboutReplying ends 'This is how I should respond.'; off when their message is about replies. A turn stopped before a word is not in the next prompt (26 messages both times in the log, and a test). Gap: a copied sentence after a short new one ('Hey. It was a bit hard today.') passes.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56814 Repeat guard: a whole reply equal to one of her last three replies is rewritten once
Decision: when a whole reply equals one of her last three replies, it is rewritten once without the copied exchange. The Bar probe fails if the new bubble is missing or equals the bubble before it.
Why: the lead's point 3. The repeated line 'It was a bit hard today.' was her own second generation, not an old bubble the probe read.
Rejected: a sentence-level guard only, because it does not catch a whole repeated reply.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1994 agent","59bbbead:L1974 agent","59bbbead:L1983 agent","59bbbead:L2002 agent"],"by":["claude-code"]} -->

## F-merge-56800 claude/v15-crash-hunt 3b63dca3a merges into claude/v15-bar-fix: app code clean, two conflicts
A trial merge in a throwaway worktree (`git merge --no-commit 3b63dca3a`) left the app code clean. Conflicts only in `AmikaPhoneUITests/ReleaseProbeUITests.swift` and `docs/compile/REQUEST.md`. Resolve both before pushing bar-fix (the lead asked for the trial merge first).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1937 tool","59bbbead:L1948 tool"],"by":["claude-code"]} -->

## F-phone-mind-56801 Prompt-leak gate on Linux: 0 false fires on 581 ordinary replies
Linux run of the bar-fix gate (PromptLeak): 49 targeted tests pass. On 581 ordinary replies: 0 false fires, 0 repeats cut, 0 written again. 33 remembered facts, 0 lost. About 0.024 s a turn. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L1988 tool","59bbbead:L2002 agent"],"by":["claude-code"]} -->

## D-56815 Keep bar-probe.yml and docs/bar in place on bar-fix
Decision: leave `.github/workflows/bar-probe.yml` and `docs/bar` in place rather than removing them.
Why: batch67 needs them for its Bar probe run.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2103 agent"],"by":["claude-code"]} -->

## D-56816 Read the 1 s Stop bar from the app's STAGE lines
Decision: for the 1 s Stop bar, use the app's own `STAGE stop-tapped` and `stop-shown` lines, not the probe test's `after=` figure.
Why: the test's `after=` includes the 0.5 s between looks and the time each screen query takes, so it can read over 1 s when the app was within it.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2103 agent"],"by":["claude-code"]} -->

## F-ci-56806 bar-probe.yml runs only on claude/v15-bar-fix
`.github/workflows/bar-probe.yml` (on c0f9843cd, same as bar-fix) triggers only on a push to `claude/v15-bar-fix` that changes `docs/bar/REQUEST.md`. `claude/v15-batch67` is not in its `branches:` list, so a push to batch67 starts no Bar probe. To run it there: add the branch to `branches:` and push a `docs/bar/REQUEST.md` change whose tip commit has no `[skip ci]`.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2099 agent","59bbbead:L2103 agent"],"by":["claude-code"]} -->

## F-merge-56801 Trial merge of bar-fix with crash-hunt passes on Linux
Trial merge of claude/v15-bar-fix (b7ed8a1) with claude/v15-crash-hunt (`3b63dca3a`), kept local: 4986 tests in 843 suites passed, exit 0, 1 known issue `aCasualAskWithNoSubjectIsAKnownGap` (SpeaksFirstCheckInSpaceTests.swift:45:13), the same known issue the branch already had. Two conflicts on the real merge: `AmikaPhoneUITests/ReleaseProbeUITests.swift` (keep both sides, add `try notInSwitches()` first in test5) and `docs/compile/REQUEST.md` (keep both sides). Not compiled for macOS.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2073 tool","59bbbead:L2075 agent"],"by":["claude-code"]} -->

## F-ci-56807 Compile 51040901148 (4d11368): apple green, core-mac red on herMindsWriteIsBounded's 10 s clock
The iPhone and Watch app with the leak gate and the fast Stop builds on macOS. core-mac: 1 of 4927 tests failed, a 50 ms bound that came back after 12.7 s on the loaded Mac (limit 10 s). The test now allows 600 s against an hour's write (R-97200), and PromptLeakTests' long loops yield, since they could hold the threads it needed (likely, not proven). Bar probe 51040900931 never got a Mac.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56817 Greeting bound test checks what was done, not the clock; long Swift reply loops yield
Decision: `herMindsWriteIsBounded` (OpenGreetingTests.swift) no longer trusts a 10 s wall clock. It checks that the write did not finish (a write flag) and allows a 600 s limit, the version batch67 already had. The long reply loops in PromptLeakTests.swift call `await Task.yield()` between replies so they do not hold threads.
Why: Compile 51040901148 (4d11368) core-mac failed `herMindsWriteIsBounded` at 12.7 s against a 10 s bound on a loaded Mac; the new long test loops were thought to add to that load (likely, not proven).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2121 tool","59bbbead:L2131 tool","59bbbead:L2137 agent","59bbbead:L2189 tool","59bbbead:L2191 agent"],"by":["claude-code"]} -->

## D-56818 On the greeting test conflict in the batch67 merge, keep batch67's version
Decision: when merging claude/v15-batch67 into claude/v15-bar-fix, the conflict in OpenGreetingTests.swift keeps batch67's `herMindsWriteIsBounded`.
Why: batch67's version checks whether the write finished instead of using a clock; the bar-fix worker judged it better than its own 600 s version.
Rejected: the bar-fix 600 s clock version.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2191 agent","59bbbead:L2214 agent","59bbbead:L2236 tool"],"by":["claude-code"]} -->

## F-process-56801 git merge refuses to start while memory/.records.jsonl is modified
Tried: `git merge --no-commit origin/claude/v15-batch67` with an uncommitted change to `memory/.records.jsonl`. Error: "Please commit your changes or stash them before you merge." then "Aborting". Worked: commit the notes first, then run the merge (git merge -q -F <msg> origin/claude/v15-batch67 (unverified)), giving the merge commit `cc8084921`.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2214 agent","59bbbead:L2220 tool","59bbbead:L2234 agent","59bbbead:L2236 tool"],"by":["claude-code"]} -->

## F-bar-fix-56800 Leak gate: only a turn marker or a copied last reply ends her reply; help lines pass after a leak
PromptLeakReader leaves out a sentence said twice and reads on; after a leak or a prompt line only sentences matching BrainRules.crisisHelp/crisisStays pass (review-63). Text after a turn marker is still dropped, help line included. A remembered line is a leak only by its own first words (he/his/"X is his", "He said:"): the old five-word windows cut 19 of 60 good replies using facts, now 0. Cost: a leaking first try now runs to the model's own end before the second try starts; not measured on a device. Setup 113 ms at 20,000 words (debug, Linux). Known gap: her last reply copied after a short new opening ("Hey. It was a bit hard today.") still passes.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["59bbbead:L2384 agent"],"by":["agent","claude-code"]} -->

## D-56819 Care episode turns off the same-as-last-reply rule
Decision: during a care episode the rule that cuts a reply equal to her last reply is off. PhoneHerMind.swift now passes `SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date())` where it used `SpeaksFirstPhone.careEpisode()`.
Why: review-63 item 5, as the worker's brief listed it.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2334 agent","59bbbead:L2381 agent"],"by":["claude-code"]} -->

## F-bar-fix-56801 PromptLeakReader.End has no `repeated` case
PromptLeakTests.swift failed to compile with "type 'PromptLeakReader.End?' has no member 'repeated'" at lines 212 and 214. The repeated-sentence case is not an End value; the test was rewritten to match the reader.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2318 tool"],"by":["claude-code"]} -->

## F-build-56802 Linux can only parse the iPhone app's Swift, not compile it
`/opt/swift/usr/bin/swiftc -parse AmikaPhone/Services/PhoneHerMind.swift` exits 0 on this Linux box. That checks syntax only: it does not type-check or compile the app, so an Apple compile is still needed.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2363 agent","59bbbead:L2381 agent"],"by":["claude-code"]} -->

## F-speaks-first-56800 Known gap: a casual 'need some space' with no subject is not read as an ask
The wider AmikaCore run (813 tests in 209 suites) passes with one known issue: `aCasualAskWithNoSubjectIsAKnownGap` in SpeaksFirstCheckInSpaceTests.swift:45. `SpeaksFirstSpace.asks("need some space")` does not read it as an ask for space. Recorded as a known issue, not a failure.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2368 agent"],"by":["claude-code"]} -->

## F-testing-56801 The `Locked` helper in the test suite has no `withLock`
`Locked<Value>` in AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift has only get, set and update. Calling `withLock` on it fails with "value of type 'Locked<[String]>' has no member 'withLock'" (and 'Locked<Int>'). Fix used: ReplyStopTests.swift defines its own lock class around NSLock with an `add` method.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2339 tool","59bbbead:L2347 agent","59bbbead:L2348 tool"],"by":["claude-code"]} -->

## F-bar-fix-56802 Leak gate: how long a looping or leaking mind is read on
PromptLeakReader.spent stops her mind after 3 repeats in a row, or 60 tokens with nothing new after a repeat or a leak (80 when a new sentence has begun: it may be the help line), or 40 tokens after a leak before any word of hers, then the rewrite. A sentence of up to 5 words may be said twice in one quote on purpose. A token is one piece of the model's stream. A looping text with no sentence end is not caught before any repeat or leak is known. Flagged and care turns never pass here: the app's rules give their lines. Measured on Linux at `0c2d761b4` (bar-fix review-63 re-check): 'It was a bit hard today.' x150 is read to token 34 (79 without the repeat limit); a prompt line x60 with none of her words is read to 53 to 55 (960 without the limit); 'Oh no.' x400 is read to 71 (1,207 without the limit). Each limit was shown to bite by removing it in turn.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["59bbbead:L2465 agent","59bbbead:L2468 tool","59bbbead:L2561 agent"],"by":["agent","claude-code"]} -->

## D-56820 bar-fix pushed at 0c2d761b4 with gate exit 1; the nine failures left for the care-after owner
Decision: push `claude/v15-bar-fix` at `0c2d761b4` with the full gate's exit code (1) in the commit subject, and leave the nine failing tests and lints unfixed in this session.
Why: the lead's brief said to make one [skip ci] push with the exit code in the subject. The failures were shown to exist on the care-after base `2091027cf` with a clean worktree, and the agent's words: 'they fail there too. I left them alone.'
Rejected: fixing the care-after tests and lints inside the bar-fix session (not stated as considered).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2549 agent","59bbbead:L2557 agent","59bbbead:L2561 agent"],"by":["claude-code"]} -->

## F-ci-56808 care-after base 2091027cf already fails nine gate tests and two lints
On a clean checkout of care-after `2091027cf` (no bar-fix change), the full gate fails the same nine tests as bar-fix `0c2d761b4`. Six Bridge tests in `tests/test_crisis_screen.py` and `tests/test_reminders.py` (`test_a_reminder_to_hurt_someone_books_nothing`, `test_a_flagged_reminder_books_nothing_and_goes_to_her_brain`, `test_with_the_backstop_alone_what_is_to_be_reminded_is_screened_too`, each on [/talk] and [/talk/stream]) expect the reply 'I'm here with you.' but get that plus 'If things feel like too much, you can talk to someone right now. It's free and confidential.' `tests/test_parity_nonascii.py::test_parity_vectors_cover_each_class_and_both_answers` fails because the recorded crisis-repair vectors have no reply without the old help line. `lint_apostrophes` fails at `memory.py:178` (a string of code with one apostrophe mark), and `lint_one_look` fails because `amika-brain/amika_brain/persona/care_lines.txt` is not listed in a shipping target. Both lints also fail on batch67 (`origin/claude/v15-batch67`).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2488 tool","59bbbead:L2498 tool","59bbbead:L2504 tool","59bbbead:L2513 tool","59bbbead:L2530 tool","59bbbead:L2544 tool","59bbbead:L2554 tool"],"by":["claude-code"]} -->

## F-testing-56802 Show a gate failure predates your change: run it at the base commit in a worktree
To show failing tests were already failing before your change: git worktree add -q --detach <dir> <base-sha> (unverified), then run the same pytest there with PYTHONPATH=<dir>/amika-watch-bridge:<dir>/amika-brain (unverified) using the repo's `amika-watch-bridge/.venv/bin/python`. Confirm the imported module path (for example `python -c "import bridge,amika_brain;print(bridge.__file__,amika_brain.__file__)"`) points into the worktree. Remove it afterwards with git worktree remove --force <dir> (unverified). Used for `2091027cf` on 2026-12-22: the same six Bridge tests and both lints failed there, and the parity test failed too.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L2542 agent","59bbbead:L2549 agent","59bbbead:L2554 tool"],"by":["claude-code"]} -->
