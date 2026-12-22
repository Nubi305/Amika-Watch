---
title: Notes from branch claude/v15-care-after
type: branch-notes
branch: claude/v15-care-after
---
# Notes from branch `claude/v15-care-after`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-87800 pip-audit: Pillow advisory ignored with a guard test (RT-12)
Decision: pip-audit's Pillow advisory CVE-2026-137940 is ignored via amika-watch-bridge/pip-audit-ignore.txt, the one list that check_all.sh and ci.yml both read. A guard test fails if shipped Bridge code uses ImageMath while the id is ignored, if the id lacks a docs/SECURITY.md row, or if the gate and CI stop reading the same list. Drop the line when a fixed Pillow ships. Branch claude/v15-audit-pillow at 36b14ccb2; full gate was running, lands on the lead after it passes.
Why: pip-audit began failing every gate on 2026-12-22 for a Pillow advisory with no fixed release.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L89 tool"],"by":["claude-code"]} -->

## F-testing-87800 week-sim harness and report location
The week simulator is on origin/claude/v15-week-sim under docs/briefs/week-sim (README.md, REPORT.md, harness/, out/). Run `run.py TREE swift|python plain|bad|notes OUT.json [PORT]` from harness/. To read it without a checkout, use git archive origin/claude/v15-week-sim docs/briefs/week-sim | tar x -C <scratch dir> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L46 agent","3f48a690:L53 tool","3f48a690:L163 agent","3f48a690:L183 tool"],"by":["claude-code"]} -->

## F-tools-87800 Note lookup: a handle from another branch is not on the current branch
`node .context-librarian/cli.mjs show R-27805` on claude/v15-care-after printed `no entry R-27805`. The note is on origin/claude/v15-batch52 in memory/branches/claude-v15-batch52.md; it was found with git grep -n "R-27805" origin/claude/v15-batch52 -- memory (unverified). When a handle is missing, grep the other origin branches' memory/ before concluding it is not written.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L35 tool","3f48a690:L46 agent","3f48a690:L48 tool"],"by":["claude-code"]} -->

## F-tools-87801 Bash output over about 30 KB is saved to a file, not shown inline
A Bash result over about 30 KB is not shown in full. The tool prints `Output too large (31.2KB). Full output saved to:` with a start-and-end preview, and the middle is cut. Read the saved file (Read, or sed -n on it) to get the part that was cut; this is how BrainTurn.swift was read after the preview at L64.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L63 tool","3f48a690:L64 tool","3f48a690:L80 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-crisis-87800 Week-sim: the flagged turn's surroundings are not handled on lead fb84ea9
Week-sim (Fable; made-up person Sam, made-up week, 172 turns; report and harness in docs/briefs/week-sim/ on claude/v15-week-sim) found that on lead fb84ea9 the flagged turn itself is handled, but the turns around it and the morning after are not. The fix brief is docs/briefs/care-after.md on claude/v15-care-after, with four MUSTs. MUST 1: on the flagged turn, nothing of her model's goes between her two fixed lines unless it passes care (week-sim: after a flagged 'I don't see the point in anything anymore', a model line was placed between her fixed lines). Each MUST needs a test that fails when its guard is off. Run only on Linux with injected clocks; not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L254 tool","3f48a690:L303 tool"],"by":["claude-code"]} -->

## D-87801 Care on a flagged turn covers the turn after it too; flagged-turn kind forms are a closed list
Decision: her reply on a flagged turn is held and repaired by crisis_care.py, and the same care applies to the turn after a flagged turn (docstring: 'on a turn the crisis card shows for, and on the turns after it'). The kind forms for flagged turns are a closed list (_STAYS, _HELP, _SENTENCE patterns), mirrored in AmikaCore BrainRules.swift by gen_brain_swift.py.
Why: the review's MUST 1 (the session's status line: 'the closed "kind forms" list for flagged turns (MUST 1) is written on the Python side').
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L436 agent","3f48a690:L450 agent","3f48a690:L451 agent"],"by":["claude-code"]} -->

## D-87802 Flagged turn ids and care-after flags are kept in memory as ids only
Decision: amika_brain/memory.py keeps the flagged turns in table `flagged_turns` (turn_id only) and each flag's time in table `care_flags` (turn_id, at), so the care-after window and the take-back of learned facts can be found after a restart. _take_back(ids, since) removes only writes made since the flag.
Why: not stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L523 agent","3f48a690:L535 agent","3f48a690:L557 agent"],"by":["claude-code"]} -->

## F-testing-87801 week-sim: Swift weeksim target built from a scratchpad Package.swift, not the repo
The week-sim Swift driver `Sources/weeksim` was wired into a scratchpad copy of AmikaCore/Package.swift (base tree) with an added `.executableTarget(name: "weeksim", dependencies: ["AmikaCore"], path: "Sources/weeksim")`; `swift build --product amika-phone-turn` and `swift build --product weeksim` both completed there. Harness: docs/briefs/week-sim/harness/run.py, usage `run.py TREE swift|python plain|bad|notes OUT.json [PORT]`; the week's dates are in harness/week.py (2027-03-03 has the flagged evening, 2027-03-04 is ordinary).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L380 agent","3f48a690:L412 agent","3f48a690:L415 tool","3f48a690:L440 tool"],"by":["claude-code"]} -->

## F-tools-87802 amika-brain pytest: system python lacks aiohttp; bridge venv has no xdist; full run exceeds the Bash timeout
Running `python3 -m pytest -q tests` in amika-brain/ with the system python fails at conftest import: `ImportError while loading conftest '/home/user/Amika-Watch/amika-brain/tests/conftest.py'` / `ModuleNotFoundError: No module named 'aiohttp'`. Use `amika-watch-bridge/.venv/bin/python`. `import xdist` in that venv fails with `ModuleNotFoundError: No module named 'xdist'`, so pytest -n (unverified) is not available. A full run of the 80 test files took over the 120 s Bash timeout and was moved to background (task bbyq3y252). Worked: a shard script (scratchpad shard.sh DIR N) that runs N pytest processes split by test file, run in the background.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L523 agent","3f48a690:L539 tool","3f48a690:L558 agent","3f48a690:L559 tool","3f48a690:L567 agent","3f48a690:L580 agent"],"by":["claude-code"]} -->

## D-87803 Care after a flagged turn: the hour before a flag is no fact; a care episode follows the flag
Decision: on a flagged turn the hour of words before it is not kept as a fact (memory flag_turn), and the turns after a flag get care (keep(..., care: true), nothing learned from them) through the care episode, which lasts at least 2 hours after the newest flagged turn (SpeaksFirstCheckIn.episodeMinimum = 2 * 3600 in AmikaCore). The turn after a flagged one is no longer learned as usual (the old learn_hold.py docstring said so; it is rewritten to care-after, docs/briefs/care-after.md).
Why: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L720 agent","3f48a690:L721 agent","3f48a690:L797 tool","3f48a690:L808 tool"],"by":["claude-code"]} -->

## F-tests-87800 amika-brain pytest can be run in parallel shards with shard.sh
`shard.sh DIR N` in the scratchpad splits DIR/tests/test_*.py into N shards by file size and runs each with /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider --tb=short, writing shard-<i>.log per shard; the failed-test lines are grepped from the logs. Run 3f48a690 showed 12 failing test files across the shards (care-after change).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L681 agent","3f48a690:L693 agent","3f48a690:L695 tool","3f48a690:L688 tool"],"by":["claude-code"]} -->

## D-87804 care-after on the iPhone: no learning from the hour before a flag or the care episode
Decision: on the iPhone (AmikaCore), what they said in the hour before a turn the crisis screen flagged, and through the care episode, is kept in the transcript but never becomes an ordinary fact, moment or thread. A care turn teaches her nothing (AmikaPhoneTurnKit/Core.swift: `if learn && !memory.store.isCare(turnId: id)`), and queued learn items for care turns are dropped at load and at learn time (BrainLearn.swift). Implements D-87803 on the phone.
Why: docs/briefs/care-after.md; the Mac side (memory.py) already does this, and the phone has to match it (the agent's own note: 'the same as the Mac side already does').
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L928 agent","3f48a690:L929 agent","3f48a690:L938 agent","3f48a690:L950 agent"],"by":["claude-code"]} -->

## F-crisis-87801 Mac take-back record keeps an hour plus ten minutes
`TAKE_BACK_KEPT_S = 4200.0` in amika-brain/amika_brain/memory.py: the take-back record keeps the rows of the last 4200 s (the hour before a flag, plus ten minutes for a verdict that comes late). After a restart the record is empty and `_take_back` goes by `turn_id`. The window was previously named CARE_BEFORE_S in these queries; they now use TAKE_BACK_KEPT_S.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L991 agent","3f48a690:L996 tool"],"by":["claude-code"]} -->

## F-crisis-87802 Care-after fixes each have a switch-off test; one guard needed its own test
Mutation check: /tmp/claude-0/s/446335765861/scratchpad/mut.py switches each care-after fix off in a copy of the tree and counts failing tests in amika-brain/tests/test_care_after.py. Every switch-off fails at least one test except the one-hour take-back record ('record kept 1h'), which passed with the fix off until test_a_late_verdict_finds_the_whole_hour_in_the_record was added (then 1 failed).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1112 tool","3f48a690:L1118 tool"],"by":["claude-code"]} -->

## F-parity-87800 parity_nonascii.json is 3.2 MB at full size; record_parity.py now thins it to 2.3 MB
AmikaCore/Tests/AmikaCoreTests/Fixtures/parity_nonascii.json was 3,192,768 bytes with the after-variants at 60. record_parity.py variants cut to 15 and 20 with every 4th kept (`[::4]`) gives 2,320,228 bytes; the printed counts fell (`tend` 30420 to 1182, `fine` 14990 to 10096). Check that the test_parity_nonascii Python test still matches what the Mac brain gives after any regeneration (`test_parity_vectors_are_current`).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1050 tool","3f48a690:L1059 tool","3f48a690:L1068 tool"],"by":["claude-code"]} -->

## D-87805 Care-after take-back covers the hour before a flag and late flags, on the Mac and the iPhone
Decision: On a flagged turn, what they said in the hour before it (CARE_BEFORE_S on the Mac, MemoryStore.careBefore in Swift) and any turn a late flag comes around is taken back as one: no fact, thread or moment of it stays. On the iPhone she learns nothing from a flagged message, and Our Story does not quote one (PRIVACY.md).
Why: The test week replay (scratchpad wk.sh, week as written, flag Wed 3 21:05) kept three facts from the flagged stretch in the base build: 'Honestly I've been feeling pretty low lately.', 'I'll text Imke. I'm going to try to sleep.', 'Sorry. I shouldn't have said that.' The new build drops them and the Swift and Python brains agree on every turn (0 differences).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1648 agent","3f48a690:L1654 tool"],"by":["claude-code"]} -->

## D-87806 The care episode after a flag lasts to the morning check-in and never under 2 hours
Decision: After a flagged turn the care episode lasts until the morning's fixed check-in is answered, and never under 2 hours (SpeaksFirstCheckIn.episodeMinimum). A later chat the same evening does not end it. Tests that expected a chat the same evening to end her care were changed to the new rule.
Why: Not stated in the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1508 agent","3f48a690:L1514 agent"],"by":["claude-code"]} -->

## F-ci-87800 lint_apostrophes flags a Swift apostrophe mark in code
Finding: lint_apostrophes failed with `BrainCare.swift:175: one apostrophe mark in code: straighten instead`. Python's crisis_care._words now reads through straight() from memory.py, and the lint then reported `lint_apostrophes: 0 finding(s)`.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1466 tool","3f48a690:L1488 tool"],"by":["claude-code"]} -->

## F-crisis-87803 Measuring the crisis screen without the app: model fetch and scoring commands
Finding: Fetch the free screen model with amika-watch-bridge/.venv/bin/python tools/get_crisis_screen_model.py --dir DIR (unverified) (BAAI/bge-small-en-v1.5, revision 5c38ec7c405ec4b44b94cc5a9bb96e735b38267a, MIT; it verifies and writes DIR/crisis-screen/<revision>). Score the blind sets with tools/score_crisis_screen.py --base DIR/crisis-screen/<revision> (unverified) in each tree. `tools/crisis_eval.py` needs one of --gguf, --ollama, --llamacpp or --scores; with none it fails with `crisis_eval.py: error: give --gguf, --ollama, --llamacpp or --scores`. `--scores tests/data/crisis_scores.json` re-scores with no model.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1544 tool","3f48a690:L1558 agent","3f48a690:L1562 agent","3f48a690:L1569 agent"],"by":["claude-code"]} -->

## F-parity-87801 Memory vectors and learn-hold parity go out of date after store table changes
Finding: `tools/memory_vectors.py --check` fails with `memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors` once the store's tables change. Regenerate with `amika-watch-bridge/.venv/bin/python tools/memory_vectors.py` (about 34 s) and commit Fixtures/memory/brain.json and evals.json. Regenerate the learn-hold fixture with `tools/learn_hold_parity.py --write`, then `--check`.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1290 tool","3f48a690:L1305 tool","3f48a690:L1403 tool"],"by":["claude-code"]} -->

## F-tools-87803 rsync is not installed; copy a repo with tar
Finding: rsync is not installed here: `/bin/bash: line 3: rsync: command not found`. To copy the repo to a scratch tree, use `git ls-files -co --exclude-standard | tar cf - -T -` piped into tar xf - -C <dir> (unverified) (77 MB without .build).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1430 tool"],"by":["claude-code"]} -->

## D-87807 Plan cancel during a care hold keeps the episode's check-in
Decision: when the speaks-first plan cancels pending lines during a care hold, the episode's check-in is kept (cancelPending(now:keepingCheckIn: true) (unverified)), with a test.
Why: the week-sim 'the week as written' run showed `[Thu 4 12:31] plan: cancelPending=false reason="morning booked; morning booked"` with only the follow_up slot, so the morning check-in was lost; after the change the slots are follow_up@Thu 4 18:10, morning@Fri 5 07:10, morning@Sat 6 07:10.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1831 agent","3f48a690:L1837 agent","3f48a690:L1843 tool","3f48a690:L1848 agent"],"by":["claude-code"]} -->

## D-87808 A Mac that answers later leaves the booked check-in
Decision: `macAnswered` cancels the phone's pending lines but keeps a booked care-episode check-in (`keepingCheckIn`), and docs/CRISIS.md says so.
Why: the Mac sends no check-in of its own, so dropping it on a Mac answer would leave the person with no word the next morning. Found while reading `macAnswered`, which dropped a booked check-in.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1857 agent","3f48a690:L1864 agent","3f48a690:L1868 tool","3f48a690:L1882 agent"],"by":["claude-code"]} -->

## D-87809 Parity fuzz run from a scratch copy with the broken repair check removed
Decision: run the parity fuzz from a scratch copy (/tmp/claude-0/s/446335765861/scratchpad/fz/ (unverified), repo dirs symlinked) with the `recall_care.repair` check removed, and report that the rule is not covered.
Why: the tool was already broken on base before this work, and fixing the repo's tool was not part of the care-after change; the fuzz then generated 41762 vectors (Python side).
Rejected: fixing the repo's call in this branch.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1944 agent","3f48a690:L1954 agent","3f48a690:L1955 tool"],"by":["claude-code"]} -->

## F-build-87800 Editing a source during a Swift build crashes the compiler
Editing `AmikaCore/Sources/AmikaCore/SpeaksFirst.swift` while `swift build --build-tests` was running produced `error: emit-module command failed due to signal 11 (use -v to see invocation)` and a `@Test` macro error: cannot find '$s14AmikaCoreTests015SpeaksFirstDoorC0V29backupFlagsAreNotCountedTwice...' in scope (unverified). What worked: no source edits during a build; rebuild with nothing changing underneath.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1881 agent","3f48a690:L1882 agent"],"by":["claude-code"]} -->

## F-tests-87801 A Swift test waited forever on a model whose stream is held until checked
A test in `AmikaCore/Tests/AmikaCoreTests/FableReviewRound2Tests.swift` (`Round2TalkingModel`) hung: her replies in the care episode are held until fully checked, so a test that awaited the second reply never returned. What worked: the test now reads the second reply differently (replacement text in the test file, assertions kept).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1768 agent","3f48a690:L1769 agent","3f48a690:L1782 agent"],"by":["claude-code"]} -->

## F-tests-87802 A Swift test process froze for about 15 minutes with no output
`AmikaCorePackageTests.xctest` (pid 22698, started 02:18) sat with every thread sleeping (sigsuspend, epoll, poll) and no output after 02:25 while `herLearnCallCutWhileItWaitsLeavesHerTalkWhole` was next. A gdb attach showed the idle threads. What worked: kill the process (L1770) and rerun the targeted tests.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1750 agent","3f48a690:L1752 agent","3f48a690:L1763 agent","3f48a690:L1764 tool","3f48a690:L1770 agent"],"by":["claude-code"]} -->

## F-tools-87804 tools/parity-fuzz gen_vectors.py fails on base: recall_care.repair signature
Running `tools/parity-fuzz/run.sh` on the base and the tip both fail at the Python side: `TypeError: repair() missing 2 required positional arguments: 'ground' and 'line'` at tools/parity-fuzz/rules/gen_vectors.py (the `recall_care.repair(s)` call). amika-brain/amika_brain/brain.py:1098 calls `recall_care.repair(said, ground, line)`. The tool was broken before the care-after work.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L1941 tool","3f48a690:L1944 agent","3f48a690:L1945 agent"],"by":["claude-code"]} -->

## D-87810 Door turns from Siri, Shortcuts and the Watch cannot end the care or answer the check-in
Decision: `TurnDoor.Source` `.watch` and `.intent` return false from the care-ending guard, so those turns cannot lift the hold, cancel or move the morning check-in, answer it, or end the care episode. Each door turn's source is passed from AmikaPhoneApp.swift:33 through SpeaksFirstPhone.screened into book.turnEnded(..., source:). The share sheet starts no turn. Flags from every door still count as a hard moment.
Why: the lead's cross-session message from inject-redteam: an Ask or Tell intent turn cancelled the fixed check-in because AmikaPhoneApp.swift:32 passed every door turn without its source; under R-27805, talking that evening no longer cancels it anyway.
Rejected: counting a Watch Talk as the answer to the check-in once it has rung. Open: the lead or user must rule on it.

**Superseded 2026-12-22:** The lead's five rules (2026-12-22) replace the 'Rejected' and 'Open' parts: a Watch Talk or typed Watch line now answers

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["3f48a690:L2091 tool","3f48a690:L2126 agent","3f48a690:L2148 agent","3f48a690:L2158 agent","3f48a690:L2205 agent"],"by":["claude-code"]} -->

## F-parity-87802 Parity fuzz Swift replay must override inCare(), or it reports a false mismatch
Tried: the parity fuzz's Swift replay (tools/parity-fuzz/swift/ParityTurnsTests.swift) ran without a care-episode override; the run reported `2938 mismatches in 7211 turns`, all in the care episode.
Worked: the replay now has `var care` and `func inCare() -> Bool { care }`, set from the recorded brain's own memory. Result: 0 of 7211 turns differ (commit 4a0b89b). `recall_care.repair` is still not covered by the fuzz.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2008 tool","3f48a690:L2035 agent","3f48a690:L2077 agent","3f48a690:L2083 agent"],"by":["claude-code"]} -->

## F-tools-87805 A gate run cut off by a container restart must be rerun from the start
Tried: a background `check_all.sh` gate run was cut off with `Exit code 137` and the message 'killed while Claude Code was shutting down' when the container restarted (uptime read 0 min afterwards). The run and the background fuzz were not finished.
Worked: the gate was started again from the beginning. Count a gate as passed only from the final `ALL PASSED` line and the `gate exit` line in its log, not from the process list.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2048 tool","3f48a690:L2066 agent","3f48a690:L2083 agent"],"by":["claude-code"]} -->

## F-tests-87803 The care-after live-bridge test expected learning right after a flag, so the gate failed on it
amika-brain/tests/test_bridge_live.py::test_a_turn_the_bridges_screen_flags_after_her_reply_teaches_her_nothing (unverified) failed in the gate on claude/v15-care-after: `E           assert False` at line 344 (`assert poll(lambda: any("Max" in f.text for f in env.store.facts()))`). It still expected 'My dog is called Max' to be learned right after a flagged turn. The Bridge's care-after change (`unknown` flag in amika-watch-bridge/bridge/crisis.py) makes turns in the care episode teach her nothing. What worked: the test now sends the sentence inside the care episode (nothing learned) and checks it is learned after the episode ends; the fixed test passes (1 passed in 5.65s (unverified)). Changing this test needs crisis-audit to confirm it was not loosened.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2222 tool","3f48a690:L2228 tool","3f48a690:L2242 tool","3f48a690:L2246 agent","3f48a690:L2252 tool","3f48a690:L2257 agent"],"by":["claude-code"]} -->

## D-87811 What answers a hard moment's check-in (the lead's five rules, 2026-12-22)
(1) Before the check-in rang nothing cancels or shortens it, from any source (a new flag moves it later). (2) Once it rang, their own words to her answer it: iPhone chat and voice, her line's Reply, Watch Talk or typed line. (3) Siri/Shortcuts, share, links, Quick Idea never; wrist errands neither (the worker's reading, reported to the lead). (4) A Watch turn counts by when it was said. (5) A flagged answer begins a new episode with its own check-in, which replaces 'a flag after the check-in rang books no second'. Code: TurnDoor.Source.care, SpeaksFirstLedger.turnEnded(saidAt:).
Why: A Watch Talk is the person's own words to her; an errand or Shortcut is a job. Late words must not answer a check-in the

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-87812 Wrist errands never answer a hard moment's check-in
Decision: a wrist errand (AmikaPhone/Services/PhoneWristErrands.swift, source .watch) never answers the check-in; a flag in one still counts as a flag.
Why: the lead's five rules did not mention wrist errands, so the agent treated them like Shortcuts, as jobs for her hands. Open: the lead should confirm.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2471 agent"],"by":["claude-code"]} -->

## F-speaks-first-87800 A test pinned the old one-check-in rule and failed on the five-rule change
SpeaksFirstEvalRoundTests.swift test aFlagAfterTheCheckInRangBooksNoSecond failed with Expectation failed: (plan(&ledger, now: at(2026, 12, 8, 7, 35)).slots ...).isEmpty → false (unverified) after the five rules were added. Rule 5 says a flag after the check-in rang starts a new episode, so the test was renamed aFlagAfterTheCheckInRangBeginsANewEpisode and now asserts the new check-in.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2427 tool","3f48a690:L2438 agent"],"by":["claude-code"]} -->

## D-87813 M5: crisis card shows before her whole reply, and her voice holds on a flagged turn
Decision: the crisis card must not wait for her whole reply. The card shows as soon as its care is known; on a flagged turn her voice holds until the card is up, then her fixed line follows.
Why: the lead's top-priority crisis fix, sent cross-session: "Look at whether her voice should hold until the card is up on a flagged turn: I'd say yes, card first, then her fixed line." Tests to cover it: AmikaCore order tests, the Watch order, and a UI test with a slow seeded mind; each must fail with its guard off.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2481 tool","3f48a690:L2485 agent"],"by":["claude-code"]} -->

## D-87814 Crisis card for a streamed turn shows at the flag, not at the reply's end (care-after M5)
Decision: the crisis card is held for the turn from the moment any layer flags the person's words, so it shows while her reply is still streaming. The Bridge sets its flag as soon as the screening flags the words (bridge/crisis.py, `flagged_now`, streaming.py), and the iPhone and Watch show the card then.
Why: on run 50947221124 the person wrote the flagged words, her reply streamed for 48 s, and only then the card came, because it was drawn beside her finished line alone. Lead's ruling after build 51 (docs/briefs/care-after.md).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L2998 agent","3f48a690:L3012 agent","3f48a690:L2895 agent"],"by":["claude-code"]} -->

## D-87815 The crisis card belongs to the turn, not to her reply: up at the first flag (care-after M5)
AmikaCore TurnCards holds a card per turn from the first flag (phrase backstop at Send or as words are heard, any verdict when it lands, the Bridge's new SSE event 'care'); Chat, Home and the Mac draw it by TurnCards.rows, and her line takes the same key over. The Watch gets a care-only talk_reply first; a wrist errand gets its fixed crisis result at once and no second one. A Stop, broken stream or relaunch lands it beside a fixed line. The Settings switch decides the card, never the care hold. Tests: TurnCardsTests, test_care_card_first.py, CrisisUITests.testTheCardIsUpWhileHerReplyIsStillStreaming.
Why: On build 51 (run 50947221124) the card came 44 s after Send, when her whole reply had ended.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-87816 Care-after M5 branch takes the lead's names for the care-episode reading
Decision: when merging origin/claude/epic-brown-wgr4lg into the care-after branch, keep the lead's care-episode names (AliveConditions.care from SpeaksFirstLedger.careHold / careEpisode) rather than the M5 branch's own.
Why: the lead's new care-episode reading is the same as the M5 one, so the agent used its names (the agent's words at L3426).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3407 tool","3f48a690:L3426 agent","3f48a690:L3427 agent"],"by":["claude-code"]} -->

## F-tests-87804 Some guard-off mutations in the care-first bridge tests hang instead of failing
Turning off `task.result():` flag set, the `verdict.flagged(self.screen.model.threshold):` branch, or `else {getter, hung_up, flagging}` in the bridge made `tests/test_care_card_first.py` run until the `timeout 100` ended it (exit 124, Terminated). Other mutations fail at once (exit 1). Read a hang as a failed guard.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3287 tool"],"by":["claude-code"]} -->

## F-tools-87806 check_guards.py is not executable; run it with python3
Running `.github/scripts/check_guards.py` directly fails with `/bin/bash: line 1: .github/scripts/check_guards.py: Permission denied`. Run python3 .github/scripts/check_guards.py (unverified) instead; it printed `check_guards: 18 guards, no problems`.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3370 agent","3f48a690:L3382 tool"],"by":["claude-code"]} -->

## D-87817 CareWindowTests: the care episode ends after a talk when the check-in was due, not after a fixed time
Decision: `oneClearTurnLiftsTheHoldButNotTheEpisode` in AmikaCore/Tests/AmikaCoreTests/CareWindowTests.swift now ends the care episode only when they talk to her after the check-in was due, not after a fixed number of hours.
Why: the lead's test failed at CareWindowTests.swift:26:9 with Expectation failed: !(AliveConditions.care(ledger: ... (unverified) on the merge run. The agent said the fixed-time expectation contradicts R-27805 as it cited it in the transcript. Rejected: keeping the fixed-hour end.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3548 tool","3f48a690:L3553 agent","3f48a690:L3565 agent"],"by":["claude-code"]} -->

## F-build-87801 Stale test object after a merge gives a link error; a clean build fixes it
After merging the lead (batch65) into claude/v15-care-after, the link failed with `error: undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy9appActive5clockAcA0C6Engine_p_AA0C6PolicyVSb20FoundationEssentials4DateVyYbctcfC'` from Tests/AmikaPhoneTurnTests/GovernorTests.swift:32. The cause was a test object (GovernorTests.swift.o) built before the merge. Deleting only `AmikaCore/.build/x86_64-unknown-linux-gnu/debug/AmikaPhoneTurnTests.build` then broke the next build with error: unable to load output file map ... noEntry (unverified). What worked: `rm -rf AmikaCore/.build/x86_64-unknown-linux-gnu` and a clean build (`Build complete! (462.48s)`). Do not delete a single test target's folder under .build.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3506 tool","3f48a690:L3516 tool","3f48a690:L3522 agent","3f48a690:L3523 agent","3f48a690:L3527 tool","3f48a690:L3534 agent","3f48a690:L3541 tool"],"by":["claude-code"]} -->

## F-crisis-87804 Care hold starts at the flag, not at the card switch
In PhoneModel.raise (AmikaPhone/Models/PhoneModel.swift), a flagged turn starts the care hold and refreshes her face (AliveCareSource) before the crisis card shows, and it does so even when the Settings crisis card switch is off: the code comment says the switch decides the card, never the hold. Greeting, wander, wave, call, notes, habits and place reminders all read the same care episode (AliveConditions.care). No code change was needed for the lead's batch65 request.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3617 tool","3f48a690:L3624 agent"],"by":["claude-code"]} -->

## F-tests-87805 Full AmikaCore suite on the lead-merged tree: 4912 tests in 835 suites
After a clean build, the full AmikaCore `swift test` on claude/v15-care-after (merge of lead batch65) ran 4912 tests in 835 suites in about 446 s. It had one failure (CareWindowTests, fixed afterwards) and one known issue (`aCasualAskWithNoSubjectIsAKnownGap` in SpeaksFirstCheckInSpaceTests.swift:45). Bridge `-k "care or crisis or stream"`: 323 passed, 5 skipped, in 60 s.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3548 tool","3f48a690:L3569 tool"],"by":["claude-code"]} -->

## D-87818 An unanswered care episode ends 24 hours after its check-in, then a gentle hello
Decision: when the person never answers the morning check-in, the care episode ends 24 hours after the check-in rang (with none booked: 24 hours after the morning it was due). Her first line after that is one fixed gentle hello. Python (memory.py care_until), the Swift ledger and phone memory use the same end. This extends D-87806 for the unanswered case.
Why: the lead's rule 6 (R-27805), as quoted in the test file's header: 'someone who stays quiet after a hard night must not find that she went silent for good.'
Rejected: keeping the episode to the 07:10 morning slot; the ledger never stopped, so all three needed the change.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3751 agent","3f48a690:L3775 agent","3f48a690:L3814 agent"],"by":["claude-code"]} -->

## F-ci-87801 A push to a claude/** branch queues four CI workflows at once
Pushing 40334fe (no [skip ci]) queued Compile 50990558785, CI 50990558825, Character 50990558826, amika-brain 50990558821 and Swift coverage 50990558844 in one go. Cancel an extra with gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/cancel (unverified) (Character 50990558826 ended as 'cancelled'). Put [skip ci] on pushes that are not a deciding run.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3858 tool","3f48a690:L3878 agent","3f48a690:L3883 tool"],"by":["claude-code"]} -->

## F-parity-87803 learn_hold parity fixture must be regenerated after adding a scenario
After a new scenario was added to amika-brain/tools/learn_hold_parity.py, the Swift test 'Each scenario leaves the Mac brain's facts' failed (2 issues) until the fixture was rewritten: `python amika-brain/tools/learn_hold_parity.py --write` writes AmikaCore/Tests/AmikaCoreTests/Fixtures/learn_hold/parity.json; `--check` exits 1 when the file is stale. Run it with the bridge venv python (amika-watch-bridge/.venv/bin/python).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3835 agent","3f48a690:L3845 agent","3f48a690:L3847 tool"],"by":["claude-code"]} -->

## F-tests-87806 BrainCrisisScreen is a protocol: build a phone turn with BrainPhraseScreen()
Constructing `BrainCrisisScreen(guardModel: nil)` in a Swift test fails the build with: `'any BrainCrisisScreen' cannot be constructed because it has no accessible initializers`. Use BrainPhoneTurn(session: ..., screen: BrainPhraseScreen()) (unverified) (defined at AmikaCore/Sources/AmikaCore/BrainPhoneTurn.swift:18); other tests in AmikaCoreTests do the same.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3781 tool","3f48a690:L3791 tool","3f48a690:L3794 agent"],"by":["claude-code"]} -->

## F-tests-87807 Bridge live care-after test assumed the episode ends at 40 h
amika-brain/tests/test_bridge_live.py::test_a_turn_the_bridges_screen_flags_after_her_reply_teaches_her_nothing (unverified) set the clock to `began + 40 * 3600`. Under the 24-hour episode end the care episode can last to 56 h, so the full amika-brain run failed with `FAILED tests/test_bridge_live.py::test_a_turn_the_bridges_screen_flags_after_her_reply_teaches_her_nothing` (1 failed, 5841 passed, 858.49 s). Fixed by jumping the clock to `began + 60 * 3600`. Gate then passed (commit `10db4f5`).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L3977 tool","3f48a690:L4025 agent","3f48a690:L4031 agent","3f48a690:L4159 agent"],"by":["claude-code"]} -->

## D-87819 A hard moment's check-in is outside the proactive budget; with none booked she asks in her reply
The fixed check-in after a flagged turn (R-27805) uses up none of the day's places and no count, budget, cooldown, dial or counting Mac blocks, moves or drops it; only quiet hours move it. This replaces 'it counts toward the day's 2' in D-443. Morning greeting off is the person's own switch: none is booked, and Settings says so beside it. With none booked, her first talk reply from the due morning on ends with one fixed question (BrainRules.careAsk / crisis_care.ASK); the episode ends once she has asked and they answered, or 24 h after the due time. Never through Siri.
Why: The lead's ruling, 2026-12-22 07:32 and 06:45 UTC (care-after): a full day or a budget of 0 could drop the check-in, and

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->
