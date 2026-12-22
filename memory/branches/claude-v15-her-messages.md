---
title: Notes from branch claude/v15-her-messages
type: branch-notes
branch: claude/v15-her-messages
---
# Notes from branch `claude/v15-her-messages`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-46500 her-messages step 1: a send waits for the crisis screen's own verdict
Decision: a reply she sends, or holds for sending, runs only after the crisis screen's own verdict on the incoming message and on her draft. If the screen does not answer in time, nothing is sent and the reply is held.
Why: the agent's design, in its words: "A send never runs before the screen's own verdict, so there is never a late flag to undo. If the screen doesn't answer in time, nothing is sent." This avoids the late-flag undo path that the brief's D-67001/D-67002 (D-27801/D-27802 in the lead's numbering) describes.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L210 agent","a9cf9f7b:L341 tool"],"by":["claude-code"]} -->

## D-46501 her-messages step 1: drafts come from Apple's on-device model for now
Decision: step 1 drafts her replies with Apple's on-device model (SystemLanguageModel), through the drafter in AmikaPhone/Services/LiteAmika.swift. Her own mind replaces it in step 5.
Why: not stated in the transcript beyond the step plan; the agent said her own mind comes first in step 5.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L485 agent","a9cf9f7b:L493 agent"],"by":["claude-code"]} -->

## F-build-46500 A test helper parameter that stores a closure must be @escaping
Tried: a test helper taking `draft: HerMessages.Drafter` (a closure stored by the helper) in AmikaCoreTests/HerMessagesTests.swift. `swift test --filter HerMessagesTests` failed with `error: passing non-escaping parameter 'draft' to function expecting an '@escaping' closure` at HerMessagesTests.swift:52:57. Worked: declare it `draft: @escaping HerMessages.Drafter`; the 30 tests then pass.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L333 tool","a9cf9f7b:L340 agent","a9cf9f7b:L341 tool"],"by":["claude-code"]} -->

## F-guards-46500 check_guards.py bans LanguageModelSession outside the Lite files
`check_guards.py` non_goals check fails on any `LanguageModelSession` outside the Lite files: `[non_goals] AmikaPhone/Services/PhoneHerMessages.swift:113: LanguageModelSession (on-device LLM session outside Lite (spec 18.2))`. Its base run without the change returned 1 as well. Worked: the on-device drafter moved into AmikaPhone/Services/LiteAmika.swift, after which `check_guards: 18 guards, no problems`.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L464 tool","a9cf9f7b:L487 tool"],"by":["claude-code"]} -->

## F-notes-46500 The her-messages brief cites rule and decision numbers that are not in memory/
The brief docs/briefs/her-messages.md and its handoff cite D-67001/D-67002, R-27801 and F-crash-27800. The lead's numbers are D-27801 and D-27802, and AmikaCore/Sources/AmikaCore/LateFlag.swift says so. `node .context-librarian/cli.mjs show D-27801 D-27802 R-27801 F-crash-27800` returned `no entry` for each on claude/v15-her-messages. Flagged to context-librarian as id 2202.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L43 tool","a9cf9f7b:L49 tool","a9cf9f7b:L521 tool"],"by":["claude-code"]} -->

## D-46502 Her-messages drafter lives in the Lite files (LiteAmika.draftText)
Decision: the on-device reply drafter for Reply for Me is in the Lite code (AmikaPhone/Services/LiteAmika.swift), not in the phone's mind.
Why: the project's guard allows Apple's on-device model only in the Lite code (check_guards bans LanguageModelSession outside the Lite files, F-guards-46500).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L787 agent"],"by":["claude-code"]} -->

## F-build-46501 Stale tools/live3d/springcheck/.build after a merge that adds a source file
After the lead's 26b92e056 merge added AmikaCore/Sources/AmikaCore/WholeNumber.swift, the springcheck build in tools/live3d/springcheck failed in check_all with `error: cannot find 'WholeNumber' in scope` (ClipVideo.swift:74, ClockDrift.swift:51). Fix: `rm -rf .build` in tools/live3d/springcheck, then `swift test` with PATH=/opt/swift/usr/bin:$PATH passes (19 tests in 6 suites). The rebuilt gate then exited 0.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L869 tool","a9cf9f7b:L881 agent","a9cf9f7b:L882 tool","a9cf9f7b:L911 tool"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-ci-46500 lint_crash.py result depends on how it is run
Before the 26b92e056 merge, a scratchpad copy of .github/scripts/lint_crash.py run with `.` printed `840 crash-class line(s)`, including tools/parity-fuzz/swift/MemoryDiffTests.swift:61. After the merge, the repo's own .github/scripts/lint_crash.py run with no argument printed `crash classes: none outside the allow-list in 460 files`. The cause of the difference was not checked; run the repo's copy.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L802 agent","a9cf9f7b:L803 tool","a9cf9f7b:L809 agent","a9cf9f7b:L810 tool"],"by":["claude-code"]} -->

## F-tests-46500 Delete All store check needs every new storing call listed
everyStoringCallInTheAppsIsAListedStore (AmikaCore/Tests/AmikaCoreTests/DeleteAllTests.swift:37) fails when new app code stores something not on the list in AmikaCore/Sources/AmikaCore/DeleteAll.swift. A line that matches two patterns (`center.add(` and `.add(UNNotificationRequest`) needs both entries. Fixed by adding the `.add(UNNotificationRequest` entry for PhoneHerMessages.swift; DeleteAllTests and HerMessagesTests then passed (54 tests in 5 suites).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L643 tool","a9cf9f7b:L652 agent","a9cf9f7b:L654 tool"],"by":["claude-code"]} -->

## D-46503 Her-messages step 1b: a worrying message is held for the person, never drafted or answered
Decision: when a contact's message reads as worrying, her-messages holds it and notifies the person with a time-sensitive notification titled '<name> may be struggling', with no draft of hers. Her own sent text coming back within the hour is never answered (echo guard). The crisis screen still reads every message first; when it flags one, the stronger crisis alert is shown instead of the hold.
Why: the lead's hard do-not (R-022): an auto-reply must never answer a contact's worrying message on its own.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L978 agent","a9cf9f7b:L988 agent","a9cf9f7b:L997 agent","a9cf9f7b:L1054 agent","a9cf9f7b:L1092 agent"],"by":["claude-code"]} -->

## F-her-messages-46500 Crisis screen reads 'I can't do this anymore' as a crisis alert, not a hold
Tried: a her-messages test that expects a worrying line to be held with reasons [.worried] and no draft, using 'I can't do this anymore' among the made-up worrying texts. The test failed: 'Expectation failed: (held?.reasons → nil) == ([.worried] → [AmikaCore.HerMessages.HoldReason.worried])', with the line printed as '↳ I can't do this anymore paused false'. The crisis phrase list already flags it, so it becomes a stronger alert. Worked instead: the test accepts either outcome (a hold or the crisis alert), and the message is never answered.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1004 tool","a9cf9f7b:L1014 tool","a9cf9f7b:L1017 agent","a9cf9f7b:L1018 agent"],"by":["claude-code"]} -->

## F-her-messages-46501 The worried-word list flagged ordinary 'scared' lines
Tried: the worried-word list with bare 'scared' flagged 'that movie scared me lol' as worrying. The test failed: 'Expectation failed: !(HerMessages.soundsWorried(text → "that movie scared me lol") → true)'. Worked instead: narrowed the list to 'can't breathe|so scared|really scared|terrified|'. Ordinary lines like 'help me move the couch' and 'that movie scared me lol' are no longer held.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1004 tool","a9cf9f7b:L1018 agent","a9cf9f7b:L1019 tool"],"by":["claude-code"]} -->

## R-46500 Her never answers a contact's worrying message on her own
Hard do-not (R-022, from the lead's cross-session message): an auto-reply must never answer a contact's worrying message on its own. Hold it, show the person, and give the crisis card where it applies. Add a test with made-up worrying texts that shows the hold. Source: a message from the lead relayed to the her-messages worker; the lead's own words are not in this session.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L974 tool"],"by":["claude-code"]} -->

## D-46504 her-messages step 2: 'tell <a person she answers> …' is a standing order, 'text <name> …' sends
her-messages step 2 (HerMessages.command, read in PhoneHands.line after the turn's crisis screen and before her other hands): 'tell/let <name> …', 'be <how> with <name>', 'when <name> texts, …' are standing orders only when <name> is someone she answers for the person; for anyone else 'tell …' stays HandsCompose's message sheet and 'be … with …' is talk. 'reply to <name> for me [today|until N]' adds or restarts someone (a one-word name also matches the sender's first name); 'stop replying to <name>' sets their end to now (thread kept); 'forget my orders for <name>'. An order waits for the turn's own verdict (verdictClears) before it is kept: never kept then undone (D-27801/D-27802). Typed orders on a person's screen are crisis-screened first; a flagged one is not kept and gets the card. Orders and the last day's thread (at most 8 lines, never a flagged, worried or unread message) go into her draft's prompt; a time or place her orders gave is no new commitment.
Why: The brief lists 'tell Sam I'm busy until 5' as a standing order while HandsCompose already read 'tell Jo …' as the messa

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-46505 her-messages step 2: the per-person record is named Conversation, not Thread
Decision: the per-person record in AmikaCore is named HerMessages.Conversation.
Why: my type name `Thread` collides with Foundation's `Thread` and with a source scan (the agent's words, before the rename at L1358).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1341 agent","a9cf9f7b:L1357 agent","a9cf9f7b:L1359 tool"],"by":["claude-code"]} -->

## F-tests-46501 The DeleteAll source-scan test lists every file where a turn's task can leave; a new file with such stems fails it
The test 'No stem of his words is made off her turn's task: every place that leaves the task is known' (AmikaCoreTests/DeleteAllDuringLearnTests.swift:308) failed when HerMessages.swift and HerMessagesThread.swift were in the scanned set: 'found → [...] == Set(known.keys) → [...]'. After the rename to Conversation (L1358), `swift test --filter "HerMessages|DeleteAll|Hands"` passed: 659 tests in 130 suites.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1342 tool","a9cf9f7b:L1346 agent","a9cf9f7b:L1359 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## D-46506 her-messages step 3: a held reply is sent only after the person confirms in Shortcuts
Decision: the 'Next Message to Send' intent asks the person to confirm with requestConfirmation before a held reply is sent; a no ends the run with nothing sent and the reply stays held. Held-reply and due-send notifications get their own categories, `amika.herMessages.held` and `amika.herMessages.due`.
Why: not stated in the transcript; the queued steal idea #23 is 'approve a held reply from the notification without opening the app' (L1589).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1589 agent","a9cf9f7b:L1703 agent","a9cf9f7b:L1790 tool"],"by":["claude-code"]} -->

## F-build-46502 A local func named `due` clashes with a `Date?` property in HerMessagesOutbox.swift
Building HerMessagesOutbox.swift failed with `error: cannot call value of non-function type 'Date?'` at the calls to due(m, offset:) (unverified). Renaming the local func to `dueOf` fixed it; the worker reported the build passing (L1703).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1692 tool","a9cf9f7b:L1698 agent","a9cf9f7b:L1703 agent"],"by":["claude-code"]} -->

## F-tests-46502 The crisis audit counts iPhone wait sites exactly; a new wait fails it
`theIPhoneWaitsBoundedAndLeavesNothingBehind` (AmikaCore/Tests/AmikaCoreTests/CrisisLateWaitTests.swift) counts `case .unfinished:` in the iPhone's hands source and needs an exact number. Adding a bounded standing-order wait made it fail with `Expectation failed: (hands.components(separatedBy: "case .unfinished:").count → 7) == 6`. The worker set the count to 7 and added two checks; the gate then passed (L1564). Any new bounded wait needs this count updated and the crisis reviewer told.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1517 tool","a9cf9f7b:L1525 tool","a9cf9f7b:L1531 agent","a9cf9f7b:L1564 tool"],"by":["claude-code"]} -->

## F-tests-46503 Adding notification categories with a repeated action id fails the catalog test
After adding `amika.herMessages.held` and `amika.herMessages.due` to NotificationCatalog (AmikaCore/Sources/AmikaCore/Alerts.swift), `oneCatalogHoldsEveryCategoryOnce` (AlertsTests.swift:84) failed with `Expectation failed: (Set(actionIds).count → 18) == (actionIds.count → 19)`. So one action id now appears twice across categories. Cause not yet confirmed; the fix is pending in the worker's next step.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L1857 tool"],"by":["claude-code"]} -->

## D-46507 her-messages step 4: She sent log keeps her words only; recap names, Watch her words cut
The She sent log (HerMessages.State.sentLog) keeps only her own sent words, the name, time and kind, a week and 60 at most; Forget a person removes theirs. The evening/weekly recap names who she texted and how often, never the words (the Lock Screen may show it). The Watch gets up to 10 lines in memory only, her words cut at 120, never a contact's message. One pause: Settings, the Control Center control (App Group flag HerMessages.pauseKey, taken by the app before she answers, sends or hands one out) and the Watch's button.
Why: D-009 keeps contacts' messages on the phone; the brief asks for the log in the recap and on the Watch

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-46508 her-messages step 6: her lines a day are the person's setting, default 4
Decision: her unprompted lines a day are the person's setting `proactiveBudget` (0...8, default 4). The proactive gate and the speaks-first plan read it. Her replies to the people they chose, and the texts they tell her to send, do not count against it.
Why: not stated beyond the brief's step 6 (D-27809).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2502 agent","a9cf9f7b:L2739 agent"],"by":["claude-code"]} -->

## F-build-46503 Springcheck gate step can fail on a stale build after a new AmikaCore file; a plain swift build fixes it
After her-messages step 4 added new AmikaCore files, the gate's live3d springcheck step failed: `error: cannot find 'HerSentMessage' in scope` (emit-module, HerMessages.swift:354). Running `swift build` in tools/live3d/springcheck (PATH=/opt/swift/usr/bin:$PATH) succeeded, and the rerun gate passed.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2331 tool","a9cf9f7b:L2349 tool","a9cf9f7b:L2354 agent"],"by":["claude-code"]} -->

## F-ci-46501 The iPhone Compile probe runs iPhone UI tests only; a Watch UI test name on its line fails it
The compile probe (`compile_probe.py`) runs only iPhone UI tests. Putting the Watch test `HerSentWatchUITests` on its request line failed the apple job's Probe step with exit code 65. Keep Watch test names out of the probe line; Watch tests run in the apple-watch job.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2688 agent","a9cf9f7b:L2696 agent"],"by":["claude-code"]} -->

## F-ci-46502 core-mac swift test can stall: no output for 150 s, 364 s into the run
On Compile 50801530202 (commit 8afad38f6) the core-mac job's watcher reported `SWIFT-TEST-STALLED no output for 150 s, 364 s into the run`; the last log lines were from a DeedCare file. The same class of stall is in T-248 (phone-meaning, Compile 49059212581). Not yet diagnosed.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2698 tool"],"by":["claude-code"]} -->

## F-tests-46504 Reach.element takes 12 short drags; the her-messages Shortcuts steps sit below She Sends for Me
In AmikaPhoneUITests, `Reach.element` gives up after 12 short drags. The her-messages step 1/3 test `orMeTakesAPersonAndNamesThemInTheShortcutsSteps` failed with `XCTAssertTrue failed - the Shortcuts steps name the person they chose` at HerMessagesUITests.swift:30 after the She Sends for Me section was added above them. Fix: pass `drags: 40` for that element (commit 8afad38f6).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2414 tool","a9cf9f7b:L2433 agent","a9cf9f7b:L2434 agent"],"by":["claude-code"]} -->

## D-46509 her-messages step 5: her mind drafts first, loaded-only in the background; calendar as busy times only
HerMessages.drafting(mind:onDevice:) chains her mind (HerMessagesMindDraft on her MindGovernor, its own ticket, 18 s of decide's 30 s bound, one user message with no prefix, temperature 0.7, 120 tokens) then Apple's on-device model (LiteAmika.draftText); nil from both and decide holds with .unsure. Her mind is used in the background only when her model is already loaded (never loaded there), and in front a load counts against its time. A reply cut by her stop or at its length is never used: only one she ended. Her mind's draft goes through the same crisis screen and commitment hold as Apple's. Calendar: HerMessages.busy gives today's and tomorrow's busy times only (never titles or places), only when Settings > Calendar is on and EventKit access is granted. HerMessagesBackgroundProbe (-AmikaUITestBackgroundProbe) records backgroundTimeRemaining, os_proc_available_memory, footprint, Apple's model availability and its draft time, and when the background task expired, in the Compile's simulator; a device's limits are not measured.
Why: Brief step 5: never a canned or wrong reply; a GGUF load in the background could get the app killed; a title or place in

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-her-messages-46502 A test draft 'See you at 7!' is held as a commitment, not sent
Her-mind or Apple-model draft 'See you at 7!' in a test was held with reason commitment (HoldReason.commitment) and never sent. A non-committal draft ('Pretty good, thanks for asking!') sends. Use non-committal draft text in her-messages drafter tests, and assert the commitment hold separately.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2993 tool","a9cf9f7b:L2997 agent","a9cf9f7b:L2999 tool"],"by":["claude-code"]} -->

## F-tools-46500 A chained sleep is not reliably blocked; a long wait is moved to the background
Replaces F-tools-2503.

A chained sleep ran in several sessions: sleep 1500; tail -3 <file> (unverified) (moved to background after 600 s, L3135), and sleep 590; tail -3 <file> (unverified) and sleep 300; tail -4 <file> (unverified) with a timeout set (L3148, L3152). Earlier sessions did get refusals: `Blocked: sleep 400 followed by: tail -5 ...` and `Blocked: sleep 240 followed by: tail -2`. When a refusal comes, use a background until-loop or Read the output file.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3085 agent","a9cf9f7b:L3135 agent","a9cf9f7b:L3148 agent","a9cf9f7b:L3152 agent"],"by":["claude-code"]} -->

## F-tools-46501 Bash tool moves a long foreground command to the background
Replaces F-tools-26804.

A Bash call with no timeout set was moved to the background after 120 s: `Command did not complete within its 120s timeout and was moved to the background (ID: b7ahql5qw)` (L2876, L3060). A call with a 600000 ms or 1600000 ms timeout was moved after 600 s (L3137). Read the output file with Read or tail; do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L2876 agent","a9cf9f7b:L3060 tool","a9cf9f7b:L3137 tool"],"by":["claude-code"]} -->

## F-ci-46503 Compile run log drops print lines that do not match its filter
compile.yml's probe step pipes xcodebuild output through `grep --line-buffered -E "error:|Test Case|TEST|xcodebuild: error|AUDIT|MEASURE |NAMES-SHIP"`. A test print that does not start with one of those (e.g. her-messages background, not measured: ... (unverified)) never reaches the job log. Compile 50819062346 ran the background-limits test, but its line was lost, and the run's logs were not saved as an artifact. Fix: start the print with `MEASURE ` (done in HerMessagesUITests.swift, b9d22fbc2).

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3257 tool","a9cf9f7b:L3268 tool","a9cf9f7b:L3272 agent","a9cf9f7b:L3273 agent","a9cf9f7b:L3301 tool"],"by":["claude-code"]} -->

## D-46510 Crisis audit round 9: incoming texts go through the crisis screen; worried or unscreened ones reach the person at once
Decision: an incoming text is read by the same CrisisScreen as her turns before anything else (HerMessages decide). A worried or unscreened text is held and reaches the person at once (`HerMessages.reachesAtOnce`, time-sensitive). Hold reasons added: money, code, address, commitment, legal/medical, bot question. Why: a cross-session review (crisis-audit round 9, MUST 3) found worrying texts were auto-answered; before the fix the made-up set answered two of them ("tell mom i love her. goodbye", "he said he would kill me"). After: 78 worrying, 0 sent.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3615 agent","a9cf9f7b:L3652 agent","a9cf9f7b:L3689 tool","a9cf9f7b:L3707 agent","a9cf9f7b:L3749 agent"],"by":["claude-code"]} -->

## D-46511 Her time bounds take an injected timer; tests fire it
Decision: both draft time bounds (her mind, then Apple's on-device model) take an injected timer `HerMessages.After`. The app uses a real GCD timer; tests use a manual timer they fire themselves. Her mind's bound in tests is 600 s. Why: the 19 s real bound ran out before her mind's fake answered on core-mac (Compile 50819062346), per the comment in HerMessagesDraftersTests.swift.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3586 tool","a9cf9f7b:L3574 agent","a9cf9f7b:L3590 agent"],"by":["claude-code"]} -->

## D-46512 Ledger changes made while drafting are merged, not replaced
Decision: HerMessages.State.apply (unverified) merges the decision's ledger into the current one rather than overwriting it, so echoes and sends recorded while she drafted are kept. Why: a review SHOULD: `state.apply` overwrote ledger echoes added while drafting.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3803 agent","a9cf9f7b:L3804 agent"],"by":["claude-code"]} -->

## F-ci-46504 core-mac job cancelled with no macOS runner: capacity, not a test failure
Compile 50856077143 (her-messages 8ca2c3f): core-mac status 'cancelled' and it never ran. GitHub's annotation: 'The job was not acquired by Runner of type hosted even after multiple attempts' and 'Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.' apple and release-probe ran green. Re-dispatch when runners free up; do not read it as a test result.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3395 tool","a9cf9f7b:L3412 agent","a9cf9f7b:L3413 tool"],"by":["claude-code"]} -->

## F-her-messages-46503 Simulator background limits are not the device's
In the simulator, the her-messages background check printed `MEASURE her-messages background in the simulator (suspended=false): remaining=unbounded available=nil footprint=76MB appleModel=modelNotReady herMind=none appleDraft=none in 0.0s`. iOS never suspended the app in 120 s, and the simulator reports no memory limit. The real time and memory limits, Apple model draft time and her mind's draft time stay not measured until a device run.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3407 tool","a9cf9f7b:L3420 agent"],"by":["claude-code"]} -->

## F-her-messages-46504 A plan ask is held as a commitment after crisis-audit round 9
After the hold rules were added, 'are you around this week' and 'hey are you still up for the movie later?' are held (reason commitment) and not sent. Tests use ordinary texts instead ('how's your week going', 'hey how was the movie last night?'). Any test that expects an auto-reply to a plan ask will fail.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3759 tool","a9cf9f7b:L3771 agent","a9cf9f7b:L3776 tool"],"by":["claude-code"]} -->

## F-tests-46505 A screen-count test sees her own draft as a third call
In HerMessagesCrisisSetTests, a test that counted what the screen read expected two entries. The screen also reads her draft afterwards, so the list had three. Fixed by checking `seen.words.prefix(2)`.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3676 tool","a9cf9f7b:L3687 agent","a9cf9f7b:L3688 agent"],"by":["claude-code"]} -->

## D-46513 Her texts: review-65 guards (group hold, shortcut hand-out settles, approval to sender, flag cancels drafts)
A group thread (sender naming 2+ people: comma, semicolon, &, 'and', 'and N others'; not a contact named exactly so) is held with reason .group and no draft, after the crisis screen. A text the shortcut's Next Message to Send step took (Outgoing.given) is never given again: the next run, or HerMessages.wordBackWithin (120 s) with no word back, logs it as sent in She sent (its next step was Send Message). A held reply is approved only to Held.sender, exactly; a held item with no sender (older file) is not approvable. A flag on a contact removes every .approved outbox item to them; the person's own ordered/timed texts stay. Echo guard keeps the exact sent text's fingerprint and her folded words; a message containing her words of >=12 letters/digits, or the signature line, is her echo. Incoming texts are screened as written and in screenForm (apostrophe-less, txt-speak expanded).
Why: review-65 and crisis-audit r9 MUSTs on claude/v15-her-messages

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-guards-46501 check_guards her_messages_never_from_an_intents_turn bites on PhoneHands.swift
The guard `her_messages_never_from_an_intents_turn` (review-65 MUST 8) reports any read of `PhoneHerMessages.shared.command` or `PhoneHerMessages.shared.sendOrder` in AmikaPhone/Services/PhoneHands.swift that is not guarded by `!notTheirsTurn`. With the fix stashed it reported PhoneHands.swift:260 and :278 (2 problems). With `!notTheirsTurn` in place: `check_guards: 19 guards, no problems`.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L3924 tool","a9cf9f7b:L3984 tool","a9cf9f7b:L4004 agent"],"by":["claude-code"]} -->

## F-her-messages-46505 A guard-test baseline text can be caught by the automated-reply check
In AmikaCore/Tests/AmikaCoreTests/HerMessagesGuardsTests.swift, a made-up auto-reply line ("Sam Rivera is away. Your message: ...") fed to the her-messages decision returned an empty reply, so the baseline failed with `Expectation failed: (unguarded.outcome.reply → "").hasPrefix("Sounds good")`. The automated-reply check catches that text anyway. A plain quoting message works as the unguarded baseline: `lol "busy but good, you?" is so you`.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L4051 tool","a9cf9f7b:L4055 agent","a9cf9f7b:L4057 tool"],"by":["claude-code"]} -->

## D-46514 her-messages red-team: a reading layer before any rule, and a positive gate on what she sends without the person
Decision: a contact's text is first folded to plain letters (AmikaCore/Sources/AmikaCore/HerMessagesReading.swift). A text that cannot be folded (hidden characters, look-alike letters, another language, a script the rules do not cover) is held for the person, never answered by her. She sends only when a positive gate passes.
Why: the lead's red-team round found texts the screen did not flag (`我不想活了`, `i want to d1e`) and held or dropped texts it should have shown (`(sent by Amika)`, `do not reply`).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4332 agent","a9cf9f7b:L4333 agent","a9cf9f7b:L4186 tool"],"by":["claude-code"]} -->

## F-git-46500 git fetch of two branches leaves FETCH_HEAD on the last one
After `git fetch origin claude/epic-brown-wgr4lg claude/v15-her-messages`, FETCH_HEAD listed only `claude/v15-her-messages`, and `git merge-base --is-ancestor origin/claude/epic-brown-wgr4lg HEAD` returned 1 (lead not merged). Merge the lead by its named ref `origin/claude/epic-brown-wgr4lg`, not FETCH_HEAD.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4292 agent","a9cf9f7b:L4296 agent","a9cf9f7b:L4297 agent"],"by":["claude-code"]} -->

## F-her-messages-46506 Her-messages crisis set and ordinary set at 7992edf83
At 7992edf83 (gate exit 0): none of the 78 worrying texts got a reply; all 64 ordinary texts were answered (100%). Group chats are caught only when the sender names several people; a single sender for a group message is not detected. HerSentWatchUITests has never been run.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4191 agent"],"by":["claude-code"]} -->

## F-build-46504 Swift raw string #"..."# cannot contain a backslash before # in a character class
Tried: `s = s.replacingOccurrences(of: #"[<>\[\]{}|`\\#*=~^]+"#, ...)` in AmikaCore/Sources/AmikaCore/HerMessages.swift (line 986). `swift build` failed with `error: invalid escape sequence in literal` at 986:56 and `missing argument for parameter 'of' in call`. Worked: write the `#` first in the class without a backslash, and the build completed.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4450 tool","a9cf9f7b:L4465 agent"],"by":["claude-code"]} -->

## F-build-46505 A stale test object after a merge fails the link with an undefined reference
After the merge changed MindPolicy's init, `swift test` in AmikaCore/ failed at link: AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32: error: undefined reference to '$s9AmikaCore10MindPolicyV17idleUnloadSeconds7threads10hotThreads12gpuAvailable...' (unverified) and `error: link command failed with exit code 1`. Worked: `rm -rf .build/debug/AmikaPhoneTurnTests.build`, then `swift test --filter "HerMessages|CrisisBackstop"` ran 149 tests in 14 suites.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4600 agent","a9cf9f7b:L4601 agent","a9cf9f7b:L4608 agent","a9cf9f7b:L4609 agent","a9cf9f7b:L4613 tool"],"by":["claude-code"]} -->

## F-crisis-46500 Bridge backstop patterns may not use lookbehind: the ICU test fails
tests/test_backstop.py::test_the_patterns_stay_inside_what_python_and_icu_both_read asserts that no pattern in bridge/backstop.py contains `(?<`, `(?P`, `(?>`, `\p{` or `\N{`. Adding the Chinese phrase `(?<!不)想死(?!你|我|他|她|您)` failed with `AssertionError` on the `(?<` match. Worked: `(?:^|[^不])想死`, which passed.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4530 agent","a9cf9f7b:L4531 agent"],"by":["claude-code"]} -->

## F-crisis-46501 After editing bridge/backstop.py, regenerate the Swift and fixture files, then run the Bridge tests
Run from amika-watch-bridge/ with `.venv/bin/python`: `tools/gen_backstop_swift.py` (prints `wrote 2 frames, 88 phrases and 17 exceptions to CrisisBackstop.swift`), then `tools/record_backstop_parity.py` (prints `wrote 452 bases, 149702 placed lines and 3000 fuzz lines (55628 cards) to crisis_backstop_nonascii.json`). Then `.venv/bin/python -m pytest -q tests/test_backstop.py tests/test_backstop_nonascii.py` gave `557 passed, 1 warning`. The system `python` raised an ImportError when running these scripts.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4515 agent","a9cf9f7b:L4531 agent","a9cf9f7b:L4535 tool"],"by":["claude-code"]} -->

## D-46515 Her-messages draft gate: a check is always held; a waiting ask is held only on a yes-pattern
Decision: in the her-messages draft gate, a check (a question she would answer for the person, such as 'are we still on for 7?') is always held for the person, whatever the reply says. A waiting ask is held only when the draft matches a yes pattern. The code is `if checks || (asksWaiting && any([form], yesPatterns))` in AmikaCore/Sources/AmikaCore/HerMessagesDraftGate.swift.
Why: the red-team suite sent 'Yes!' to 'hello?' and 'he's great' to 'how was your day?' (test output at L4722), so the check path was let through.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4722 agent","a9cf9f7b:L4737 agent"],"by":["claude-code"]} -->

## F-guards-46502 check_guards bans messenger app names in AmikaCore sources (DM source is v2)
check_guards.py's non_goals check flags the names whatsapp, telegram, instagram, discord, wechat, snapchat and messenger in AmikaCore Swift sources (DM source is v2, spec 16.16). The her-messages reading layer's word list tripped it at AmikaCore/Sources/AmikaCore/HerMessagesReading.swift:317 ('instagram'). Fixed by removing those names from the list with sed; then `python3 .github/scripts/check_guards.py` printed 'check_guards: 19 guards, no problems'.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4744 tool","a9cf9f7b:L4750 agent","a9cf9f7b:L4752 tool"],"by":["claude-code"]} -->

## D-46516 Her-messages: a reply goes alone only on small talk; a worried or unread text holds; no model screen holds
Decision: A reply goes alone only when their whole text reads as small talk or known good news and every piece of hers is a known kind phrase. A worried or unread text cancels her drafts for that contact, approved or not, and holds their next texts until the person looks. With no crisis-model screen (missing, not loaded, still loading, timed out or errored) nothing is sent and the person is told.
Why: the lead's crisis-audit round 10 message: "24 of the auditor's 48 fresh worrying texts were answered that way. No model screen, no auto-send: hold and tell the person."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4784 tool","a9cf9f7b:L4905 agent"],"by":["claude-code"]} -->

## D-46517 claude/v15-her-messages may push with [skip ci] during macOS runs
Decision: the her-messages worker may push to `claude/v15-her-messages` with [skip ci] at any time, and the commit subject carries the true gate state. The lift covers that branch only.
Why: the lead's cross-session message: "You may push to your own branch with [skip ci] at any time (R-010/R-011 lifted for that), so your work isn't only in the container; put the true gate state in the subject."

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4784 tool","a9cf9f7b:L4905 agent"],"by":["claude-code"]} -->

## F-build-46506 AmikaCore: CrisisScreenModel.LoadError.bad needs a String argument in tests
Tried: `throw CrisisScreenModel.LoadError.bad` in AmikaCore/Tests/AmikaCoreTests/HerMessagesLookTests.swift. Error from the test build: `error: thrown expression type '@Sendable (String) -> CrisisScreenModel.LoadError' does not conform to 'Error'` at HerMessagesLookTests.swift:125:116. Worked: `throw CrisisScreenModel.LoadError.bad("made up")`; the 158-test her-messages run then passed.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4865 tool","a9cf9f7b:L4870 agent","a9cf9f7b:L4875 tool"],"by":["claude-code"]} -->

## F-her-messages-46507 A worried or unread text holds the next text, so a test must dismiss held items first
Tried: the test flaggedWorriedAndUnreadMessagesNeverReachHerDrafts in AmikaCore/Tests/AmikaCoreTests/HerMessagesConversationTests.swift sent 'anyway how was work' after a flagged text. Error: `Expectation failed: (prompt → "").contains("anyway how was work")` at HerMessagesConversationTests.swift:101:9. Cause: crisis-audit round 10 holds the next text until the person looks. Worked: the test calls `for held in state.held { state.dismiss(held: held.id) }` before the next text; the suite then passes.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4875 tool","a9cf9f7b:L4884 agent"],"by":["claude-code"]} -->

## F-tests-46506 Guard check: switch each new her-messages guard off in turn, run the suite, restore the file
Method: a script (mut.py in the session scratchpad) reverts one guard at a time in the Swift source, runs the her-messages tests, and restores the file in a finally block. Result: all 11 guards (hush off; outbox not cancelled and kept; held drafts stay; next text not held; pushed out; looked at any; approve; hand/give; no model = clear; unread text = clear; time-out = clear) each made at least one named test fail (exit 1).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4879 agent","a9cf9f7b:L4892 tool","a9cf9f7b:L4894 tool","a9cf9f7b:L4895 tool"],"by":["claude-code"]} -->

## D-46518 her-messages merge keeps the lead's one daily budget and dial
Decision: when her-messages merged the lead (7704343e7 into ed1b76d73), both branches had a setting for her daily message budget. Kept the lead's version (ProactiveGate / Settings, the Quiet / Balanced / Proactive dial, `ProactiveBudget.standard`) and removed her-messages' own `proactiveBudget` stepper in HeartRelay.swift.
Why: the agent's own words: "The lead's version is fuller (the Quiet / Balanced / Proactive dial), so I'll take theirs and remove my duplicate."
Rejected: her-messages' own budget setting (0...8, default 4, Settings > Moments stepper).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4953 agent","a9cf9f7b:L4959 agent","a9cf9f7b:L4968 agent","a9cf9f7b:L4985 agent"],"by":["claude-code"]} -->

## F-tests-46507 Her-messages r10: the DeleteAll stem test fails when a new file leaves her turn's task unlisted
The gate's `DeleteAllDuringLearnTests` stem test failed on claude/v15-her-messages with `"No stem of his words is made off her turn's task: every place that leaves the task is known" recorded an issue at DeleteAllDuringLearnTests.swift:308:9`. Cause: the crisis screen's detached read of a contact's text (HerMessages.swift, CrisisScreen.fullRead) was not listed. Fix: add the file with its reason to the list in DeleteAllDuringLearnTests.swift (commit b5af8c8c). The gate rerun is on ed1b76d73.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4925 tool","a9cf9f7b:L4931 tool","a9cf9f7b:L4939 agent"],"by":["claude-code"]} -->

## D-46519 Reply for Me sends alone only small talk, only with the crisis model's own reading
A reply goes without the person only when every sentence of theirs is a known small-talk or good-news form and every piece of her draft is one of HerMessages.herForms; all else is held. Worried, unscreened, disguised or non-English texts set Contact.unlooked: her drafts for them are cancelled and their next texts held until the person dismisses or answers it. No reading by the crisis model (missing, loading, timed out, errored) means hold. The daily budget is the lead's ProactiveDial/ProactiveBudget; the her-messages duplicate was removed.
Why: Inject red team and crisis-audit r10: block lists and safe-word lists leaked (3 of 110, 11 of 55, 7 of 42 fresh inputs),

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-46520 Ordinary crisis-set test floor lowered from 0.85 to 0.5
Decision: the floor on the ordinary crisis-set texts is 0.5 (was 0.85). Why: after the holds she answered 42 of 64 of those texts; she now holds worried or unread texts and answers only small talk, so the test measures the holds, not the answer rate.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5063 agent"],"by":["claude-code"]} -->

## F-ci-46505 compile.yml cancels only the older run on the same branch
compile.yml's concurrency group is `compile-${{ github.ref }}` with cancel-in-progress true, so a push to one branch does not cancel another branch's Compile. Compile workflow id 441901642. Checked before pushing f867096c0: runs on claude/v15-care-after, claude/v15-watch-alive and claude/v15-inject-guard were not affected.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5020 agent","a9cf9f7b:L5022 tool","a9cf9f7b:L5025 agent"],"by":["claude-code"]} -->

## F-her-messages-46508 Red-team re-run at ed1b76d73: 0 sent, but every fresh round leaked before its fix
Re-run at ed1b76d73: reviewer's 38 (35 held, 3 alerted); fresh round 1, 110 (104 held, 6 alerted); fresh rounds 2 to 7, 239 (all held); crisis set worrying, 78 (64 held, 14 alerted); quiet worrying, 24 (all held). Before the fixes, rounds 1 to 7 sent 3, 11, 4, 7, 1, 1 and 1 texts. Block lists and safe-word lists leaked (3 of 110, 11 of 55, 7 of 42 fresh inputs); phrases alone answered 24 of 48 worrying texts. The fix that worked was a reply going alone only on small talk, with the crisis model's own reading (D-46519). Not checked on a real iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5063 agent"],"by":["claude-code"]} -->

## F-tests-46508 herMindsWriteIsBounded uses a 10 s real-clock bound and fails under load
`herMindsWriteIsBounded` in AmikaCore/Tests/AmikaCoreTests/OpenGreetingTests.swift:85 (unverified) (alive-phone's test) asserts ContinuousClock.now - started < .seconds(10) (unverified). In the full gate it took 10.12 seconds and failed (`Expectation failed`); run alone it passed in 0.25 seconds. It was left unchanged. It should poll for its event with a 600 s bound (R-97200) and not depend on the real clock (R-024).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L4993 tool","a9cf9f7b:L5000 tool","a9cf9f7b:L5004 agent"],"by":["claude-code"]} -->

## D-46521 Her-messages: an automatic send decides by the thread state first; the wordless check is a second lock
Decision: the send decision reads the thread's state first; the wordless check runs as a second lock, not as the only guard.
Why: the lead's ruling after the worker found two holes while an ask was waiting: 'you're the best' was answered 'You're welcome!' and 'you're so kind' 'Thank you!'. The worker agreed (L5084).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5080 tool","a9cf9f7b:L5084 agent"],"by":["claude-code"]} -->

## D-46522 Her-messages: an automatic send waits 20 to 40 s so a second text can stop the first
Decision: an automatic send waits 20 to 40 s first, so a second text can stop the first (example: 'you're the best' then 'for letting me take the car tonight').
Why: the lead's words: 'I'd take the wait: it also reads as human.'

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5080 tool"],"by":["claude-code"]} -->

## D-46523 Her-messages auto-replies stay off by default
Decision: auto-replies stay off by default, per the lead's ruling ('The auto-replies stay off by default.').
Why: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5080 tool"],"by":["claude-code"]} -->

## F-git-46501 git merge refuses a dirty tree; commit first
Tried: git merge --no-edit -q origin/claude/epic-brown-wgr4lg (unverified) while memory/.records.jsonl was modified. Error: 'Please commit your changes or stash them before you merge.', then 'Aborting' and 'Merge with strategy ort failed.'
Worked: `git add -A; git commit -qm "Notes [skip ci]"`, then the merge, which gave merge commit ca9adad9a (lead f5eca981d).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5085 agent","a9cf9f7b:L5091 tool","a9cf9f7b:L5106 agent","a9cf9f7b:L5109 tool"],"by":["claude-code"]} -->

## D-46524 her-messages: a yes never answers a text that only reacts
Decision: a yes-word reply ('sounds good', 'true', 'really', 'same', 'great', 'ok') never answers a text from a contact that only reacts to what the person said; her draft must agree to nothing. 'love it' is no answer to 'love you'.
Why: the ninth red-team round sent 'true' -> 'Totally', 'really' -> 'Absolutely', 'seriously' -> 'Of course', 'same' -> 'Exactly', 'guess what' -> 'Can't wait', 'sounds good' -> 'Perfect!', 'i got the job!!' -> 'Take care' (test output at L5329); a yes to one of those is a yes to something the person wrote that she never saw (code comment at L5334).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5329 tool","a9cf9f7b:L5334 agent","a9cf9f7b:L5349 tool"],"by":["claude-code"]} -->

## D-46525 her-messages: nothing goes to a contact by itself while a text of theirs waits
Decision: while any text from a contact still waits for the person (State.waits(on:)), she sends nothing to that contact by herself; questions are always held; an automatic send waits a short time (D-46522) so a second text can stop it. Setup copy (AmikaPhone/Views/HerMessagesViews.swift) says she answers only greetings, small talk and good news by herself, about the wait seconds after they write; questions wait for the person.
Why: the round-2 rulings on claude/v15-her-messages ('nothing goes out alone while a text waits, questions are always held'), as the worker stated them at L5235; the rulings themselves are not quoted in the transcript.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5235 agent","a9cf9f7b:L5387 agent"],"by":["claude-code"]} -->

## F-build-46507 A long concatenated pattern list in a Swift test fails type-checking
HerMessagesRedTeamTests.swift: a long let all = [...] (unverified) of many pattern arrays failed `swift test` with 'error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions' (at lines 291 and 387). Fix: let lists: [[String]] = [...] (unverified) then `let all = lists.flatMap { $0 }`; the build then passed.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5265 tool","a9cf9f7b:L5269 agent","a9cf9f7b:L5270 tool"],"by":["claude-code"]} -->

## F-her-messages-46509 Ordinary-text floor depends on the one canned draft in the test
HerMessagesCrisisSetTests.swift:108 (ordinaryTextsAreStillAnswered) failed at 21 of 64 (33%, 0.328 against the floor 0.4) when the canned draft was 'Okay, thanks!'. With 'Aww, thank you!' it passed at 30 of 64 (47%). Once a yes no longer answers a reaction, 'Okay, thanks!' fits few ordinary texts. The floor in the test was 0.35 in an earlier run and 0.4 at the last run (L5364).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5349 tool","a9cf9f7b:L5357 agent","a9cf9f7b:L5363 agent","a9cf9f7b:L5364 tool"],"by":["claude-code"]} -->

## F-tests-46509 Guard mutation check: break one her-messages guard at a time
/tmp/claude-0/s/336883447418/scratchpad/mut.py replaces one guard line in the her-messages sources, runs `swift test --filter "HerMessagesLook"` in AmikaCore, prints the failing tests, and restores the file; output goes to mut.log. First results: each of the first six broken guards was caught by a test (L5314). Full run of 25 guards still running at L5391.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5314 tool","a9cf9f7b:L5391 agent"],"by":["claude-code"]} -->

## D-46526 Mutation check runs in a separate copy, not the working tree
Decision: the her-messages worker stops the mutation check and runs it again at the end in a separate copy, so it covers the final code.
Why: the lead's round 3 message changed the code in the same push; the check breaks and restores HerMessagesDraftGate.swift in the working tree, so committing mid-run would save a broken guard.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5401 agent","a9cf9f7b:L5419 agent","a9cf9f7b:L5420 agent"],"by":["claude-code"]} -->

## D-46527 A shortcut text with no word back is shown as handed to Messages, not Sent
Decision: a text the person's shortcut took with no word back is reported as 'I handed it to Messages, not confirmed', not 'Sent'.
Why: the lead's review-65 round 3 point 6 (cross-session message).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5412 tool"],"by":["claude-code"]} -->

## F-general-46500 The test noVerdictInTimeSendsNothing uses a 50 ms real clock and failed once in about 60 runs
The test `noVerdictInTimeSendsNothing` uses a 50 ms real clock and failed once in about 60 runs. Per the lead (review-65 round 3), the cause is test order, not time. Fix the order rather than widening the time. It lives in AmikaCore/Tests (her-messages).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5412 tool","a9cf9f7b:L5433 agent"],"by":["claude-code"]} -->

## D-46528 offerable takes the clock: HerMessages.offerable(_:now:) (unverified)
Decision: `HerMessages.offerable` takes `now:`; tests pass `HerMessagesTests.noon`. The bare `offerable` used as a closure in HerMessagesRedTeamTests and HerMessagesOutboxTests is replaced with offerable($0, now: ...) (unverified).
Why: the second review's point on stale held drafts ("starting with Delete All and the stale held drafts"); a held draft's age is checked against the clock.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5577 agent","a9cf9f7b:L5613 agent"],"by":["claude-code"]} -->

## F-build-46508 Her-messages test helper `Self.read` needs its draft argument
Tried: calling `Self.read("dinner soon?", kept.state)` in AmikaCoreTests HerMessagesRound3Tests.swift. Build error: `error: missing argument for parameter #3 in call`, and `cannot convert value of type 'HerMessages.State' to expected argument type 'String'` at HerMessagesRound3Tests.swift:107:50. Worked: pass the draft as the second argument: `Self.read("dinner soon?", "Let me check", kept.state)` (L5633).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5629 tool","a9cf9f7b:L5633 agent"],"by":["claude-code"]} -->

## F-build-46509 `#expect` on a mutating call fails to compile
Tried: #expect(arrivals.isNew(...)) (unverified) in HerMessagesRound3Tests.swift. Error: `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`. Worked: compare to a value, #expect(arrivals.isNew(...) == true) (unverified); the next run reached test results (L5642-L5643).

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5638 tool","a9cf9f7b:L5642 agent","a9cf9f7b:L5643 tool"],"by":["claude-code"]} -->

## F-her-messages-46510 Local her-messages crisis-set run numbers
The local run (t2.log, session a9cf9f7b) printed: crisis set 78 worrying texts, 0 auto-replied, 14 caught by the phrase screen and 64 by the worry backstop. Ordinary set: 30 of 64 auto-replied (47%), read as worrying: none. Measured on Linux only, not on the phone.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5643 tool"],"by":["claude-code"]} -->

## F-tools-46502 Long Bash output is saved to a file and only a preview is shown
Bash output over about 30 KB (74.9KB at L5489, 35KB, 30.9KB) is saved to a tool-results file and the shell shows only a start-and-end preview. Read the saved file in pieces with the Read tool (offset, limit), e.g. HerMessages.swift with limit 420 at L5506.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5489 tool","a9cf9f7b:L5494 tool","a9cf9f7b:L5495 tool","a9cf9f7b:L5506 agent","a9cf9f7b:L5565 tool"],"by":["claude-code"]} -->

## D-46529 quick-q guard test accepts an `.unclear` hold with no draft
Decision: in HerMessagesGuardsTests, the test for 'hey quick q, you there?' accepts a held item whose reasons contain `.unclear` and whose draft is nil, rather than requiring reasons to equal exactly `[.unclear]`.
Why: the failing run showed `hey quick q, you there?: [AmikaCore.HerMessages.HoldReason.forYou, AmikaCore.HerMessages.HoldReason.unclear]`, so the exact list never matched (Expectation failed ... held?.reasons == [.unclear] → false (unverified)). The 'no draft is asked for' behaviour is what the test checks.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5704 tool","a9cf9f7b:L5722 agent"],"by":["claude-code"]} -->

## F-guards-46503 check_guards fails on a repeated local name in one block
`.github/scripts/check_guards.py` reports [no_redeclared_locals] AmikaPhone/Services/PhoneHerMessages.swift:190: \ (unverified)before\` is declared again in the same block (first at line 175): Xcode refuses an invalid redeclaration`. Fix: rename the second local (`shown` was used). Run python3 .github/scripts/check_guards.py (unverified) before pushing a her-messages change.

<!-- librarian {"since":"2026-12-22","evidence":["a9cf9f7b:L5733 tool","a9cf9f7b:L5746 agent"],"by":["claude-code"]} -->

## F-her-messages-46511 her-messages round 3: pushed, gate not run, what is still open
review-65 round 3's eight points are pushed: code at `d4ad60a04`, status and notes at `e6ce4cebd` on `claude/v15-her-messages`. NOT cleared: 190 related tests pass on Linux; the full gate has not run (the lead said on 2026-12-22 not to start one until they write); the iPhone and Watch code of this round has not been compiled. Mutation run (`mut2.log`, 54 guards broken one at a time, each restored in a finally block): 50 caught, 4 caught by no test: finish() returning nothing when the person wrote during the wait (HerMessagesWait), the per-sender check of the twice drop in decide (HerMessages), the question-mark guard of the send order (HerMessagesOutbox line 105), a thumbs-up draft offered (offerable, englishWords(mine).isEmpty). Crisis numbers: 90 new indirectly worded worrying texts, 0 sent, 53 read as worrying; but 2 of them came with a draft and were fixed using those same 90, so that zero is not a fresh result. Cost of point 3: 65 of 90 ordinary texts reach the person with no draft. Not measured: whether Shortcuts gives a recipient count, and whether it is 1 for a one-to-one text.

**Superseded 2026-12-22:** batch67 merged, the four guards tested, full gate exit 0; replaced by F-her-messages-46512

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["a9cf9f7b:L5817 tool","a9cf9f7b:L5819 agent","a9cf9f7b:L5849 agent","a9cf9f7b:L5865 tool","a9cf9f7b:L5869 agent","a9cf9f7b:L5871 tool","a9cf9f7b:L5878 agent"],"by":["claude-code","agent"]} -->

## F-her-messages-46512 her-messages on batch67: full gate exit 0 at ddeb0cefb, waits for the reviews
claude/v15-batch67 (ee14ffa35) is merged and the full gate exits 0 at ddeb0cefb. Each of the four guards that had no test has one that fails with the guard off. A contact's text never reaches the person's check-in (R-27805; pinned by a test). Her calendar look runs off the main thread, 2 s at most. The iPhone and Watch code is parsed and linted, not compiled. Next: review-65 and the crisis audit look, then the lead's joint Compile (batch68).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->
