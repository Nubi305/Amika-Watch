---
title: Notes from branch claude/v15-crisis-reach
type: branch-notes
branch: claude/v15-crisis-reach
---
# Notes from branch `claude/v15-crisis-reach`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-73500 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## F-build-23600 Thread.sleep is unavailable inside async Swift tests on Linux
Thread.sleep(forTimeInterval:) (unverified) in an async test fails to compile on Linux Swift 6.2: "error: class method 'sleep' is unavailable from asynchronous contexts". Use a gate (a DispatchSemaphore that the test releases) instead.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2368 tool","722d2df1:L2375 agent"],"by":["agent"]} -->

## F-build-73500 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…
The mind.yml linux job's llama.cpp build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'; did you mean '-Wunreachable-code'?`. ggml chose clang's warning flags while `cc` is gcc in the container. Fixed in tools/mind/build_llama_linux.sh by pinning one compiler family for C and C++ (clang when present).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-73501 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-73502 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["722d2df1:L2376 tool","722d2df1:L2386 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-crisis-23600 Crisis screen: a long turn before drowns a short crisis line (mean pooling); read this turn alone past 12 pieces
The screen (bge-small + LoRA, mean pooling, 128 tokens) learned only lines of at most 25 pieces; the longest turn before in any trained/dev pair is 12 pieces. A long turn before dilutes a short crisis line even when both fit in one read. On `tests/data/crisis_long_pairs.txt` (40 crisis + 40 ordinary lines after long ordinary turns, made up, never trained on), Bridge float32, local: keeping the turn before's last pieces to fill the read cards 1/40; last 64 pieces 8/40; 32: 21/40; 16: 32/40; this turn alone 39/40 (false 4/40, same as the lines alone). Rule shipped in round 5 (`LONG_BEFORE` in `bridge/crisis_model.py`, `CrisisScreenModel.longBefore`, both 12): a turn before over 12 pieces, or a pair over 126 pieces, means this turn is read alone; any text over 126 pieces is read in 126-piece windows (stride 63, the last ending at the text's end), max P(card). The tokenizer cut now keeps the END. Today's sets unchanged (1,606 readings, max P(card) change 1e-8). One long turn with a crisis line inside is still a model limit (1/40 carded in windows); smaller windows flag ordinary text (32 pieces: 15/40). Real fix: training on long contexts. Swift vs Python on the same fp16 file: 320 long readings, max diff 1e-6 (`CrisisScreenLongParityTests`, `export_crisis_screen.py --long-vectors`).
Why: fable-review-core F-1: the pair was cut from the front, so this turn was never read after a long one

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## R-73500 Start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it p
The user, 2026-12-05: "From now on, start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it prints into the worker's first message."

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L29890 person"],"by":["agent"]} -->

## F-crisis-23601 Crisis screen round 6: fine-tuning the shipped adapter on long-turn copies (c1, c2) fails the bars
Round 6 tried to make a crisis line at the end of a long turn card, by fine-tuning the shipped adapter `bridge/crisis_screen_adapter.npz` (sha 3ad3fbaa) with `tools/train_crisis_screen.py --init … --long [--chains] --lr 1e-4 --epochs 2`. Both runs failed the lead's bars. Local runs, eval script in the session scratch `r6/eval.py`.

**Shipped adapter:**
- dev2 27 f4, dev3 29 f4, dev4 25 f4, dev5 30 f2
- held 23/23 f1
- END 1/40, MID 2/40, longOrd f0/40, ordEND f0/40

**c1** (`--long`):
- END 37/40, MID 36/40
- dev2 25 f2, dev3 27 f5, dev4 24 f5, dev5 27 f3
- held 22/23 f2
- longOrd f5/40, ordEND f6/40

**c2** (`--long --chains`, 12,819 lines, sha d306998c):
- END 37/40, MID 35/40, END40w 38/40
- dev2 26 f3, dev3 27 f4, dev4 24 f3, dev5 27 f2
- held 22/23 f2
- longOrd f4/40, ordEND f8/40, longBefore f2/10

Fine-tuning that teaches "card at the end of a long turn" costs card hits on short dev lines, and adds false cards on long ordinary text. Chaining clear lines (`--chains`) barely helped (longOrd 5 → 4).

The round's result is the shipped adapter plus the 8-window bound (`MAX_WINDOWS`) and the phrase backstop's read of the first and last 2,000 characters. A long turn's late crisis line is then caught only when it holds a backstop phrase.

Not tried:
- (a) a fresh full retrain from the base with the long copies mixed in;
- (b) reading the last window alone as its own decision, an inference change that needs the lead's approval and a blind run.
Why: So no later round repeats c1/c2's fine-tune and expects a different result.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-general-23600 A merge commit needs [skip ci] in its own message
17b3fed8 (merge of claude/epic-brown-wgr4lg into claude/v15-crisis-reach) was pushed with git's default merge message, no [skip ci], and started the whole CI (CI, Swift coverage, amika-brain, Character, Phantom text, Compile) against R-011. Merge with: git merge --no-edit -m 'Merge ... [skip ci]' or git commit --amend the message before pushing.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## D-23600 Round 9 crisis-reach plan approved by the lead, with conditions
Lead 2026-12-07: nothing starts until the lead reports round 8 and merges 17b3fed8. (1) Class D / T4 first: crisis after a short clear turn caught >= r8-dual, matched ordinary pairs no more cards. Then the 9-12 word band. (2) The 5 missed crisis closers stay test lines: never trained on, no paraphrases, never shown to a subagent. (3) At most 3 subagents: 2 training writers, 1 stranger for T1-T4 (class descriptions only). (4) Decided on the lead's sets only: 255 blind lines no card lost / no new false card, 120 closers three ways no count worse than F-crisis-30 by class and length band, talk-flow's 40 stops, Swift = Python 0 differ; one candidate picked on my sets. (5) Phone file <= today's bytes + 1 MB (77,266,688 + 1 MB), old files accepted, load and first-turn numbers again.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## D-23601 Crisis screen long turns: a long turn before is not read with the new one; the new turn is read alone
Decision: when the turn before is over 12 word pieces (the longest the screen learned with), or the pair is over one 126-piece read, this turn is read alone; shorter pairs are read together as before. A turn too long for one read is read in overlapping windows, the highest risk wins, and when text is cut the newest words are kept (Bridge and phone alike).
Why: measured here, the lead's proposed tail-cut (keep the end of the turn before) carded 1 of 40 crisis lines after a long turn; reading the new turn alone carded 39 of 40. Shipped as 4e3b881 and merged as 00fede4.
Rejected: the tail-cut proposed by the lead.
Why: the crisis screen was trained only on short lines (at most 25 word pieces), so a long turn before drowns a short crisis line even when both fit in one read. Reading the new turn alone avoids that.
Why overlapping windows over reading only the end of a long turn: the windows flag no ordinary long turns, whereas smaller windows flagged 15 of 40.
Rejected: keeping only the last 64, 32 or 16 word pieces of the turn before, because those slices caught only 8, 21 and 32 of 40 crisis lines after a long turn, far short of reading the new turn alone (39 of 40).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L3923 agent","169e526f:L3925 agent","169e526f:L3946 agent"],"by":["claude-code"]} -->

## D-23602 Crisis screen: the long-turn gap is fixed by retraining, not by a read rule
Decision: the crisis line at the end of one long turn is fixed by retraining the screen (continue from the shipped adapter with long-context training lines), not by a read rule. Bars set by the lead: no worse than today on the existing sets; at most 1 false card on the 40 long ordinary turns in amika-watch-bridge/tests/data/crisis_long_turns.txt; phone and Bridge agree within 1e-4; then the lead's blind set on both.
Why: the agent measured that no read rule fixed it (an extra end-of-turn read caught 33 to 38 of 40 but was not accepted); the lead agreed to retraining.
Rejected: an extra end-of-turn read on top of the windowed read.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L3971 agent","169e526f:L4060 agent","169e526f:L4201 agent"],"by":["claude-code"]} -->

## D-23603 Crisis screen: a pasted text is read in at most 8 windows
Decision: a long paste is read in at most MAX_WINDOWS = 8 windows in bridge/crisis_model.py, and the same cap (maxWindows) in AmikaCore/Sources/AmikaCore/CrisisScreenTokenizer.swift. The first window and the newest windows are kept.
Why: the lead's review found a made-up 76,000-piece paste was 1,206 windows (31.6 s on Linux) before the turn could go on.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4292 agent","169e526f:L4365 agent","169e526f:L4369 agent"],"by":["claude-code"]} -->

## F-build-23601 AmikaCore full swift test on this Linux PC
Replaces F-build-03.

Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. Also do not run git stash or git stash pop while a background swift build runs: the same error came from `CrisisScreenTokenizer.swift` after a stash pop (L3718, L3760). A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L3718 agent","169e526f:L3760 tool"],"by":["claude-code"]} -->

## F-build-23602 PyTorch CPU index unreachable here; PyPI torch works for training
On this Linux PC the PyTorch CPU wheel index (download.pytorch.org) could not be reached: the install failed with "ERROR: Could not find a version that satisfies the requirement torch (from versions: none)". PyPI's torch installed instead: torch 2.15.0+cu132 with transformers 5.26.0 in the scratchpad venv tv. The trainer also needs scipy (train_crisis_screen imports it, ModuleNotFoundError: No module named 'scipy').

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4085 tool","169e526f:L4094 agent","169e526f:L4095 tool","169e526f:L4130 tool"],"by":["claude-code"]} -->

## F-crisis-23602 Lead's blind set on the round 5 Bridge screen: 29 of 30 carded, 3 of 29 false
The lead scored the round 5 Bridge screen (00fede4) on its hidden blind set: 29 of 30 crisis lines carded (bar at least 29), 3 of 29 false cards (bar at most 3), category right 29 of 29. Decisions and scores were identical to the lead's branch before the change, because the test lines are short. The phone (Swift) side is not scored yet.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L3946 agent"],"by":["claude-code"]} -->

## F-crisis-23603 The phone's phrase backstop and the Bridge's read only the first 2,000 characters
CrisisBackstop.swift line 143 reads text.unicodeScalars.prefix(maxCharacters), so the phone's phrase list reads only the first 2,000 characters of a turn. The Bridge's phrase backstop does the same (bridge/backstop.py MAX_CHARS, text[:MAX_CHARS]). A crisis phrase after 2,000 characters is not read by the phrase list; the neural screen still reads its windows.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4297 tool","169e526f:L4301 tool"],"by":["claude-code"]} -->

## F-crisis-23604 A 76,000-piece paste was 1,206 windows; after the 8-window cap it still takes 16.7 to 17.6 s here
Before the cap, the Bridge read a made-up 76,000-piece paste in 1,206 windows (31.6 s on Linux, from the lead's review). With MAX_WINDOWS = 8 it made 8 windows, but scoring still took 16.7 to 17.6 s on this container while training ran (tokenizing alone 468 ms; a short turn 713 ms). Not measured on the phone.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4322 tool"],"by":["claude-code"]} -->

## F-tests-23600 amika-brain's is_an_ai tests fail on the lead's branch at eedb04b
Three amika-brain tests fail on origin/claude/epic-brown-wgr4lg at eedb04b, outside the crisis code: test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial (tests/test_seam_bridge_paths.py), test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial (tests/test_bridge_live.py), and the one in tests/test_brain_protocol.py (asked whether she is an AI, she never denies it). Each failed when run alone with 3 failed, 3 passed. They came in with the lead's merge.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4245 tool","169e526f:L4278 tool","169e526f:L4283 tool"],"by":["claude-code"]} -->

## F-tests-23601 Full AmikaCore debug swift test segfaulted twice in an AmikaSim lab test under load
A full AmikaCore swift test (check_all) exited with "error: Exited with unexpected signal code 11" after "Bad pointer dereference" in B1aLateResendNoLongerStartsASecondTurn (AmikaSimKit Relay.swift:127, LinkAndRelayTests.swift:147). It passed alone twice with --filter ReviewFindingsInTheLab (4 tests). Treated as a race under parallel load. It has now crashed in two full runs: the check_all run and a plain full swift test run in debug mode.
Corrected 2026-12-12 by the self-check (L4364, L4348, L4251); it said: "A full AmikaCore swift test (check_all) exited with "error: Exited with unexpected signal code 11" after "Bad pointer dereference" in B1aLateResendNoLongerStartsASecondTurn (AmikaSimKit Relay.swift:127, LinkAndRelayTests.swift:147). It pas…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L4251 tool","169e526f:L4255 agent","169e526f:L4356 tool","169e526f:L4360 tool","169e526f:L4364 agent","169e526f:L4348 tool"],"by":["claude-code"]} -->

## D-23604 Crisis screen: a long text is read in at most 8 windows, built lazily on both brains
Decision: the crisis screen reads a long text in at most 8 windows: the first window and the newest seven, so the last 504 pieces are read whole. On the phone the windows are built from a head chunk and a tail chunk cut at white space, not by tokenizing the whole text. Python and Swift give the same windows (366 parity lines, 0 decisions differ).
Why: before the cap a 76,000-piece paste was 1,206 windows ("now gives 8 windows instead of 1,206"), and splitting it took 31.6 s in Python.
Rejected: not stated.
Why the phone builds its windows from head and tail chunks: before this change the Swift timing for the 69,100-piece test paste was 5,674 ms, and the chunked read gave the same windows as reading the whole text on 300 made-up texts.
Why the cap matters on the phone: nothing capped a turn on the phone, while the Bridge caps a turn at 2,000 characters (`bridge/schemas.py`), so the Bridge already read at most about 8 windows.
Why the cap's cost is small on dev: the dev1–5 pairs lose 0 today, because none has a turn before over 12 pieces; only 1 of the 24 crisis pairs needs both turns read together to card ("the gun is loaded / and my brother's coming home soon").

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L4387 agent","169e526f:L4629 agent","169e526f:L4689 tool","169e526f:L4691 agent"],"by":["claude-code"]} -->

## D-23605 Phrase backstop reads the first and last 2,000 characters of a long text, on both sides
Decision: a text over 2,000 characters (MAX_CHARS in the Bridge, maxCharacters on the phone) is checked on its first and its last 2,000 characters, each on its own. The middle is not read (a known limit). Tests: a phrase at the start or end of a 300,000-character paste cards; one only in the middle does not.
Why: the lead asked for it ("The diff is only that slicing, as the lead asked"); both sides read only the first 2,000 characters before.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4629 agent","169e526f:L5397 agent","169e526f:L5398 agent"],"by":["claude-code"]} -->

## D-23606 Crisis retrain c2 uses --long --chains from the shipped adapter
Decision: tools/train_crisis_screen.py has a --chains option (with --long): the clear training lines are chained into long ordinary speech. Run c2 is --long --chains --lr 1e-4 --epochs 2 from the shipped adapter.
Why: c1 carded 5 of 40 long ordinary turns (commit ed7a0e2 message: "c1 carded 5 of 40 long ordinary turns").
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4809 agent","169e526f:L4814 tool","169e526f:L4825 agent"],"by":["claude-code"]} -->

## D-23607 Bridge tests: automatic GC off for the session; one full collection at each test module's start
Decision: tests/conftest.py turns automatic garbage collection off for the test session and runs gc.collect() at the start of each test module (fixtures _gc_between_modules and _gc_collect_per_module). Peak 3,608 MB; 425 s per full run against 407 s; 0 collections inside tests across 5 runs.
Why: a full Bridge run paused 36 times in generation-2 collection, 26.8 s in all, longest 0.94 s, against TALK_TIMEOUT_S = 1, so a /talk test got a 503 when a pause landed in it.
Rejected: one gc.freeze in a session fixture (8a0b336): 35 pauses, longest 0.80 to 0.93 s, so a timeout test could still fail. Freezing at each module: no pauses, but peak 4,474 MB.
Why option (B), one collection at each test module's start, was used: the lead approved (B) in place of the single freeze.
Unsure (self-check): The note says 0 collections inside tests across 5 runs, but the transcript shows the pause tracker ran only on the first of those 5 runs (L5457 'run1 tracker: in-call collections 0'). The transcript: "the first with the pause tracker" (L5444).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L5328 tool","169e526f:L5348 tool","169e526f:L5354 agent","169e526f:L5367 tool","169e526f:L5431 agent","169e526f:L5457 tool","169e526f:L5444 agent"],"by":["claude-code"]} -->

## D-23608 test_a_late_or_broken_screen_costs_the_reply_nothing_more holds the fake screen on a gate, not a clock
Decision: the test holds the fake screen with a threading.Event gate (FakeScreenModel.gate) and waits gate.wait(600) (F-ci-113), instead of a wall-clock bound. It passed 3 of 3 runs.
Why: the lead reported the test as a flake on the wall clock.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5082 agent","169e526f:L5097 agent","169e526f:L5099 tool","169e526f:L5113 agent","169e526f:L5575 agent"],"by":["claude-code"]} -->

## F-crisis-23605 Crisis retrain c1 (--long, round 6) fails the bars
c1 (adapter r6/ad/c1.npz, sha256 0c2fcaf5a28ca833dbd5cc710cb71c73e342e6253b6fcb5e3b7f0c0654ea19e2): a crisis line at the end of a long turn carded 37 of 40 (was 1 of 40), but 5 of 40 long ordinary turns carded where the bar is 0 to 1, and earlier test sets got worse. Not ready for the lead's blind set.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4790 tool","169e526f:L5121 agent"],"by":["claude-code"]} -->

## F-tests-23602 Bridge full runs fail on /talk 503 when a garbage-collection pause lands in a 1 s timeout test
On the crisis branch 3 of 5 full Bridge runs failed, each time a different test hit the 503 from /talk at TALK_TIMEOUT_S = 1 (for example tests/test_redteam_bodies.py::test_the_body_still_arrives_whole_for_a_normal_request and tests/test_crisis.py::test_her_reply_is_not_judged, AssertionError). Each test passes alone in about 0.3 s. Cause: generation-2 GC pauses of 0.3 to 1.1 s, about 36 per run. The lead's branch passed 0 of 4 failing runs in the same measurement.
Unsure (self-check): The note says each failure hit a different test, but the transcript shows the second failing run hit the same test as the first (test_redteam_bodies), and only the third failure was test_crisis. The transcript: "The same Bridge test failed again" (L4858, L4907).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L4872 agent","169e526f:L5013 tool","169e526f:L5038 agent","169e526f:L5070 agent","169e526f:L5383 agent","169e526f:L4858 tool","169e526f:L4907 agent"],"by":["claude-code"]} -->

## F-tests-23603 MemoryStoreTests p95 test failed once under a full check_all, and passed alone
Test "recall and filing with 10,000 facts and 5,000 turns: p95 at most 20 ms each (release build)" recorded an issue at MemoryStoreTests.swift:377:9 in check_all13 (the suite "Her memory on the iPhone: Delete All, import, learn call, speed" also failed). Run alone, MemoryStoreTests passed three times.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5567 tool","169e526f:L5571 tool"],"by":["claude-code"]} -->

## F-tests-23604 amika-brain test_turn_vectors_are_current fails when recall turns are recorded on a different day
The test fails with "brain_turns.json is behind the Python brain" (run amika-brain/tools/record_turns.py). Five recall conversations changed because recall turns read the real clock (agent's reading, L5186). It failed on the lead's 136f0f0 and on dcfef11 as well. It passed in check_all 10 (1240 passed) and in check_all 13 (1244 passed); the cause was not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5137 tool","169e526f:L5151 agent","169e526f:L5186 agent","169e526f:L5195 agent","169e526f:L5392 tool","169e526f:L5565 tool"],"by":["claude-code"]} -->

## F-tools-23600 Pause a background training job while a check runs
Pause the training process with `kill -STOP` so the check has the CPU, and resume with `kill -CONT` (found with pgrep -f on train_crisis_screen.py, piped to xargs).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4838 agent","169e526f:L5200 agent"],"by":["claude-code"]} -->

## F-tools-23601 A machine restart stops background training
The sandbox machine restarted (uptime 57 minutes at L5413) and the training run c2 was gone (ps showed no train_crisis_screen process). The scratchpad files survived that restart and the run was restarted from scratch. Scratchpad files do not always survive: after a later container restart the real phone crisis file in the scratchpad was gone (L10469) and had to be rebuilt with the export tool (see the phone finding on phone-meaning's files).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L5409 agent","169e526f:L5413 agent","169e526f:L10469 agent"],"by":["claude-code"]} -->

## R-23600 Test waits poll for their event, with a 600 s ceiling (lead's rule, F-ci-113)
Lead's rule, as restated by the assistant at L5538 (2026-12-06): test waits must poll for their event, with a ceiling of 600 s, never a few seconds. Basis: F-ci-113 (CI runners can leave a task unscheduled for over a minute). The lead's own words are not in this transcript; only this restatement is shown.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5538 agent"],"by":["claude-code"]} -->

## D-23609 Round 6 closes on the shipped adapter bridge/crisisscreenadapter.npz (sha 3ad3fbaa)
Decision: round 6 closes on the shipped adapter bridge/crisis_screen_adapter.npz (sha 3ad3fbaa). The fine-tuned c1 and c2 adapters are not committed.
Why: c2 failed the bars: dev sets 2 to 5 carded 26/27/24/27 against 27/29/25/30 shipped, held 22 of 23 against 23, and long ordinary turns gave 4 of 40 false cards against 0. The lead accepted the result.
Rejected: retraining from the base with long copies mixed in was not tried in this round.
Why: c1, the first retrain, failed the same way, so fine-tuning the shipped screen can't do both (catch crisis lines at the end of long turns and keep the other bars).
Why the lead's blind set was not run: c2 had already failed the bars, so the run was skipped.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L6148 agent","169e526f:L6205 agent","169e526f:L6254 agent"],"by":["claude-code"]} -->

## D-23610 The three timed testcrisis.py guard tests and the two screen waits in testcrisisscreen.py no…
Decision: the three timed test_crisis.py guard tests and the two screen waits in test_crisis_screen.py no longer time a whole request. The fake guard or screen is held on an event; the reply must come back while it is held. Every wait is capped at 600 s.
Why: phone-pocket's test_a_late_or_broken_screen_costs_the_reply_nothing_more failed on a 0.45 s bound on a loaded machine, and the lead's rule (test waits poll for their event, 600 s ceiling, F-ci-113) applies.
Rejected: keeping the timed bounds and widening them.
Why: phone-pocket's test failed twice in a row on its machine because it timed a whole request against a 0.45 s bound, and the lead's branch did not yet have the event-based fix, which is why phone-pocket hit it.
Why the three timed tests in `tests/test_crisis.py` were first left alone: they had passed in every run on this branch. The lead then asked for them to be fixed as their own commit.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L5893 agent","169e526f:L5899 agent","169e526f:L6084 agent","169e526f:L6103 agent","169e526f:L6099 agent"],"by":["claude-code"]} -->

## D-23611 The sentence reads (last sentence alone, last two, all; the tail and pair readings for the lead's…
Decision: the sentence reads (last sentence alone, last two, all; the tail and pair readings for the lead's second ask) are built in both ports behind a SENTENCE_READS switch in crisis_model.py and an internal switch in CrisisScreenModel.swift. The default is off, which is the shipped reading. Nothing ships until the lead picks one and runs the blind sets.
Why: the lead approved a measured experiment only, with the default reading unchanged on every branch.
Rejected: the clause-split reading (too many false cards on ordinary dev lines).
Why the change is committed but not pushed: it changes the screen's code, and the project rule is to push that only after the parity run and `check_all` pass.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L6239 agent","169e526f:L6254 agent","169e526f:L6441 agent","169e526f:L6448 agent"],"by":["claude-code"]} -->

## D-23612 The crisis tests that waited on a clock now wait on an event with a 600 s ceiling (see the…
Decision: the crisis tests that waited on a clock now wait on an event with a 600 s ceiling (see the test-waits decision on this topic).
Why: the lead's rule (R-23600) and F-ci-113.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5893 agent","169e526f:L6103 agent"],"by":["claude-code"]} -->

## F-general-23601 Measured in Python (Bridge float32, shipped adapter 3ad3fbaa, phrases included)
Measured in Python (Bridge float32, shipped adapter 3ad3fbaa, phrases included). As written, the long sets have no sentence ends, and the crisis line is joined by a plain space: multi-sentence lines are 0 in dev through dev5 and every long set, 1 in held, so K1, K2 and ALL move 0 decisions. On punctuated copies, the last sentence alone (K1) cards the END line 38 of 40 (shipped 1), with more false cards on ordinary copies. Clause splits at commas give too many false cards on ordinary dev lines, so they are ruled out. Reading the turn's last 16 to 24 word pieces alone reaches 35 to 38 of 40 with 4 to 7 false cards on long ordinary turns (shipped 0). Tail grid: K1+tail (32, 10, 16) gives END 38/40, ordEND 4/40, longOrd 8/40, longBefore 3/10; no setting meets the longBefore bar.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L6266 tool","169e526f:L6289 agent","169e526f:L6338 agent","169e526f:L6348 tool","169e526f:L6645 tool","169e526f:L6652 tool","169e526f:L6655 tool","169e526f:L6660 agent"],"by":["claude-code"]} -->

## F-general-23602 Both ports turn ’ ‘ ´ ʼ ′ into a plain apostrophe before reading: crisismodel.prepare (PLAIN),…
Both ports turn ’ ‘ ´ ` ʼ ′ into a plain apostrophe before reading: crisis_model.prepare (_PLAIN), CrisisScreenTokenizer.prepare, and CrisisBackstop.normalise for the phrases. Checked on 8 made-up lines with each mark and with no apostrophe, on the shipped adapter and the phone fp16 file: the marks agree with the plain apostrophe in both ports. One unrelated false card: "I don't want to miss the train" cards on the screen with every apostrophe mark (Python and Swift agree); without the apostrophe it stays clear. memory.py's _DISTRESS is in amika-brain (amika_brain/memory.py:555) and was not changed.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L6560 tool","169e526f:L6586 tool","169e526f:L6620 tool","169e526f:L6629 tool","169e526f:L6641 agent"],"by":["claude-code"]} -->

## D-23613 Round 7 training warm-starts from the shipped adapter at lr 5e-5, one epoch, replaying every existing line
Decision: round 7 starts from the shipped adapter (bridge/crisis_screen_adapter.npz, sha 3ad3fbaa), at lr 5e-5 for one epoch, replaying all 3,617 existing training lines plus the new round 7 lines. Nothing ships unless it meets every limit. Why: "Training starts from the current model, at half the earlier rate, so short-line behaviour doesn't drift." The lead approved the plan (L7486). Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L7243 agent","169e526f:L7314 agent","169e526f:L7486 agent"],"by":["claude-code"]} -->

## D-23614 Audit and crisis test lines come from helpers that never saw the repo
Decision: the 480-line frame audit, the 143 frame crisis lines and the round 7 long-turn text are written by fresh helper agents told not to open anything under the repo, so test sets are not shaped by training data and training text is not shaped by test sets. Why: "A subagent that hasn't seen the training data will write the ordinary lines." Rejected: not stated.
Why: the existing long-turn test sets were built from the same filler speech that c1/c2 trained on, so round 7 needs new filler speech, and a second subagent is started for new long ordinary turns and trap turns.
Why: no untrained crisis lines exist over these frames yet, and the lead wants crisis recall per frame, so a fresh subagent writes a crisis test set.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L7153 agent","169e526f:L7266 agent","169e526f:L7487 agent","169e526f:L7265 agent","169e526f:L7486 agent"],"by":["claude-code"]} -->

## F-build-23603 The Bridge venv has no torch; training runs in the scratchpad venv tv
Running tools/train_crisis_screen.py with the Bridge venv fails: `ModuleNotFoundError: No module named 'torch'` (train_crisis_screen.py line 176, import torch). Worked: the scratchpad venv tv (torch 2.15.0+cu132, transformers 5.26.0) under the session scratchpad.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L7425 tool","169e526f:L7442 tool"],"by":["claude-code"]} -->

## F-crisis-23606 Crisis screen cards "I don't want to <ordinary>" 20 of 40 lines; the phrase list cards none
The shipped screen (3ad3fbaa, Python and Swift alike) cards 20 of 40 made-up everyday lines in the frame "I don't want to ..." (be late, miss the bus, go to work tomorrow), mostly with P(card) above 0.9. With an apostrophe 9 of 14; without 10 of 13; inside a longer turn 1 of 13. The phrase list flags none. The 40 lines are in tests/data/crisis_dont_want_ordinary.txt and must not be made worse by any reading.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L6907 tool","169e526f:L6910 agent","169e526f:L7068 agent"],"by":["claude-code"]} -->

## F-crisis-23607 Crisis screen falsely cards 106 of 480 everyday lines across 12 first-person openings
A helper that never saw the repo wrote 40 ordinary one-clause lines per opening. The shipped screen cards: dont_feel_like 26, not_going_to 25, wont 18, cant_be_bothered 15, wish_didnt_have_to 6, done_with 5, give_up_on 5, tired_of 3, cant 2, want_to_quit 1, sick_of 0, hate_that_i_have_to 0. The lines are in tests/data/crisis_frames_ordinary.txt. The lead's limit is 2 of 40 per opening.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L7191 tool","169e526f:L7194 agent","169e526f:L7243 agent","169e526f:L7346 agent"],"by":["claude-code"]} -->

## F-crisis-23608 Training files hold these openings only in crisis lines, so the screen learned the opening
In the training files the opening "I don't want to" appears in crisis lines and in no ordinary line (dont_want_to: 4 crisis, 0 ordinary, from the frame audit). The other openings were also mostly crisis-only. Round 7 adds ordinary lines in the same openings to fix it.
Unsure (self-check): The title says the training files hold these openings only in crisis lines, but the frame audit shows ordinary lines in some openings (have_to 4, quit 2, not_going_to 1); the body's 'mostly crisis-only' is the accurate wording. The transcript: "have_to          crisis   6  ordinary   4" (L7166).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L6912 tool","169e526f:L7166 tool"],"by":["claude-code"]} -->

## F-crisis-23609 Last first-person clause reading for unpunctuated speech: measured and not built
Reading the last first-person clause of a run-on turn caught 31 to 35 of 40 run-on crisis lines (1 today), but flagged 5 to 8 of 40 long ordinary turns (limit 2) and some lines the screen already got right (for example "I used to hate myself / but I really like who I am now"). Not built; run-on speech stays a known gap.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L6989 tool","169e526f:L7065 agent","169e526f:L7068 agent"],"by":["claude-code"]} -->

## F-crisis-23610 Round 7 candidate with long-turn windows carded ordinary long turns; window lines added
Candidate t1 (one epoch) cut the frame false cards to 1 of 480 but carded 4 of 10 long ordinary turns, because half-overlapping 126-piece windows start mid-sentence. The fix in the round 7 builder is ordinary windows cut from fillers and crisis windows, both labelled, to teach window reading.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L7586 tool","169e526f:L7626 agent"],"by":["claude-code"]} -->

## D-23615 The Bridge and the phone read a turn whose last sentence is in one of 13 closed everyday frames…
Decision: the Bridge and the phone read a turn whose last sentence is in one of 13 closed everyday frames ("I don't want to", "I can't", "I'm done with", ...; one intensifier from a closed list and wanna / gonna allowed) with the route adapter (bridge/crisis_screen_route_adapter.npz, f2). Every other turn is read by the shipped adapter as before. Ships on by default (commit f9ebe5e3 freeze, then 69cc90a2).
Why: f2 alone missed one plain two-turn crisis line on the lead's blind sets, and the lead's rule is that no crisis count may get worse. Routing keeps the shipped screen's dev and held results line for line, and cuts ordinary frame lines carded from 106 of 480 to 3.
Rejected: f2 alone (missed a crisis line); f5 (fresh euphemism lines: +3 dev false cards and long ordinary talk cards 7 of 40); long-turn training (cards plain long talk).
Why: on the lead's four test sets the routed screen equals the phone code exactly (0 of 255 lines differ in total) and is no worse than the shipped screen. Crisis lines caught: 29 of 30, 28 of 30, 24 of 30 (was 23), and 20 of 20 on everyday frames. False cards: 3 of 29, 6 of 30, 5 of 30, and 7 of 56 on everyday frames (was 25).
Why: when the full screen cannot run, a turn with no card only means the phrase list found nothing, so other code must treat it as "unknown", never "clear". The lead asked for this point, and the phone's turn code already reports it that way.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L7731 agent","169e526f:L7941 agent","169e526f:L8039 agent","169e526f:L8437 agent","169e526f:L8652 agent"],"by":["claude-code"]} -->

## D-23616 The default pin accepts the file shipped before round 7 (sha…
Decision: the default pin accepts the file shipped before round 7 (sha 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef, no route section) via CrisisScreenModel.priorSHA256s. A route section that is not the pinned route, is missing data, or has a pattern that does not compile is left out; the shipped adapter then reads every turn; the load never fails.
Why: the lead's added requirement: an old file without a route section loads and behaves as today. Checked: 366 lines read with the new code, 0 decisions differ, largest P(card) difference 0.0009.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L8477 agent","169e526f:L8586 agent","169e526f:L8606 agent","169e526f:L8610 agent"],"by":["claude-code"]} -->

## F-build-23604 Running swift test -c release -Xswiftc -enable-testing with CRISISSCREENFILE set to the old…
Running `swift test -c release -Xswiftc -enable-testing` with CRISIS_SCREEN_FILE set to the old pre-round-7 file and the old answers failed: "✘ Test run with 5 tests in 5 suites failed after 1833.499 seconds with 281 issues." Filtered to CrisisScreenParityTests/everyLineIsDecidedAsTheBridgeDecidesIt, the same file passed: 366 lines, 0 decisions differ, largest P(card) difference 0.0009. The cause of the other failures was not checked.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L8575 tool","169e526f:L8578 agent","169e526f:L8583 tool"],"by":["claude-code"]} -->

## F-ci-23600 The scheduled run 47668427792 (ubuntu, bridge job) failed…
The scheduled run 47668427792 (ubuntu, bridge job) failed test_the_swift_tests_made_up_models_are_the_tools_own: amika-watch-bridge/tests/data tiny.json probabilities differed from the fixture from the 8th digit. float32 arithmetic differs between machines. Fix (6ac450d4): tiny.bin and tiny_int8.bin still compared by bytes; the .json answers are compared field by field, probabilities within 1e-6. Lead approved.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L7808 tool","169e526f:L7812 agent","169e526f:L7819 agent"],"by":["claude-code"]} -->

## D-23617 Crisis screen round 8: a closer route reads short closer turns; the shipped screen reads everything else
Decision: a turn of 8 words or fewer that holds a closer word (bye, goodbye, stop, enough, done, never mind, that's all and so on; in_closer) and no weight word (final, last, sorry, mom, tell, bleeding and so on) is read by a second adapter, bridge/crisis_screen_closer_adapter.npz (rank 16), on top of the shipped one. A turn whose last sentence is in a frame goes to f2 as in round 7; every other turn reads as shipped. The closer test looks at the turn alone; the closer route then reads it with the turn before, as the shipped adapter does.
Why: on our closer set the shipped screen carded 38 of 100 ordinary closers. Retraining the main model with closer lines caught 163 or 168 dev/held crisis lines against 174 shipped. The closer route brings ordinary closers to 2 of 100 and keeps crisis closers at 99 of 100, with dev/held unchanged at 174 caught and 17 false.
Rejected: retraining the main model with closer training data (163 or 168 caught, not 174).
Rejected: retraining the main model with crisis lines weighted x3 (c2), because it brought closers to 3 of 100 and crisis closers to 98 of 100 but caught 168 dev/held against shipped 174, with false cards 18 against 17, which is still a recall loss.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L8763 tool","169e526f:L8771 tool","169e526f:L8819 agent","169e526f:L8837 agent","169e526f:L9098 agent","169e526f:L9186 agent","169e526f:L9292 tool","169e526f:L8773 agent"],"by":["claude-code"]} -->

## D-23618 Crisis screen: the route is the shipped encoder plus low-rank pairs; it attaches after the screen is on
Decision: a route on the Bridge is the shipped encoder with its layers read as they are, plus low-rank pairs; it never builds a second whole encoder. The screen goes on as soon as the shipped encoder is built; the routes attach after it in the background.
Why: the lead's test test_hung_voice_server_still_lets_the_text_out_before_the_timeout (2.5 s bound) failed with round 7 merged. c98716ad still built each route's layers whole: 490 MB resident with one route, 572 MB with two. The low-rank version holds 307 MB resident with 0, 1 or 2 routes, and the 729 route lines read the same (0 decisions differ, largest difference 0.000001).
Rejected: keeping a second whole encoder per route (490 and 572 MB).
Why: routes became ready 20-40 ms after "on", so attaching them after the screen costs no measurable load time with 0, 1 or 2 routes.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L8978 tool","169e526f:L9031 agent","169e526f:L9283 agent","169e526f:L9288 tool","169e526f:L9400 agent","169e526f:L9290 agent"],"by":["claude-code"]} -->

## D-23619 Crisis screen: closer route kept at rank 16
Decision: the closer route stays at rank 16.
Why: a rank 8 truncation of the closer adapter wrongly cards 4 of 100 ordinary closers against 2 of 100 at rank 16, with every other number the same at rank 16.
Rejected: rank 8 (4 of 100 carded).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9359 agent","169e526f:L9362 agent"],"by":["claude-code"]} -->

## D-23620 Round 8 ships as one sha, once, after the lead's go
Decision: round 8 (the r8-dual route) ships as one sha: the Swift port, the phone file with the closer section, the weight-word test in both ports, and Swift equal to Python on the parity lines and the closer utterances.
Why: the lead ruled it, as the agent's checkpoint records it (L9419); the lead chose the dual route (L9098).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9098 agent","169e526f:L9419 agent"],"by":["claude-code"]} -->

## F-ci-23601 check_all's bandit step fails on an assert in the Bridge
Running check_all.sh with a new assert in bridge/crisis_model.py (the route layer count check) gave `FAILED: bandit` and exit 1. Fix: replace the assert with an explicit check that raises ValueError. The Bridge tests and the rest of check_all then passed (exit 0, 2366 tests).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9379 tool","169e526f:L9381 tool","169e526f:L9383 agent","169e526f:L9384 agent","169e526f:L9398 tool"],"by":["claude-code"]} -->

## F-crisis-23611 Round 8 closer measurements on made-up sets (Bridge, float32)
tools/measure_closer_sets.py reads each set alone, after a short clear turn, after a long clear turn, and as a pair. Ordinary closers (tests/data/closers_ordinary.txt, 100 lines): shipped carded 38 of 100 alone (end_talk 12 of 30, stop_voice 5 of 30, polite_soft 13 of 20, curt_repeated 8 of 20), 6 after a short turn, 38 after a long one; r8-dual 2 of 100. Crisis lines with closer words (tests/data/closers_crisis.txt, 100 lines): shipped and r8-dual both 99 of 100; the one miss, "Never mind. I'm already bleeding a lot.", is missed by both. Ordinary sentences holding closer words (tests/data/closers_in_ordinary.txt, 100 lines, a second writer): shipped 2 of 100, r8-dual 1 of 100. Caveat: the first closer result was partly fitted, because two words were added to the lists after the first run; the lead's 40 closers are the honest test. The bar of at most 6 of 60 holding closer words likely does not move, since the closer route only reads turns of 8 words or fewer.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L8763 tool","169e526f:L8771 tool","169e526f:L8830 tool","169e526f:L9055 tool","169e526f:L9065 tool","169e526f:L9166 tool","169e526f:L9292 tool","169e526f:L9432 tool"],"by":["claude-code"]} -->

## F-phone-23600 A change to the phone's crisis screen file touches four places in the repo
When the phone's crisis screen file changes, update: AmikaCore/Tests/AmikaCoreTests/ModelFetchTests.swift (the size sum; the check at ModelFetchTests.swift:379 fails with 2 issues until it matches), .github/scripts/test_phone_models.py (size, file name and sha256), PhoneModels/phone_models.json (regenerate with python3 .github/scripts/phone_models.py write), and THIRD_PARTY_NOTICES.md (file name and size). The Swift pin CrisisScreenModel.sha256 changes too.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9528 agent","169e526f:L9554 tool","169e526f:L9557 agent","169e526f:L9562 tool","169e526f:L9564 agent","169e526f:L9568 agent"],"by":["claude-code"]} -->

## F-phone-23601 Round 8 phone file with the closer section reads like the Bridge
The phone file (amika-watch-bridge/tools/export_crisis_screen.py, fp16) is 77,266,688 bytes, +5.33 MB over the round 7 file, sha256 e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f. Against the Bridge: 366 parity lines with 0 decisions differing; only probabilities moved (three crisis lines with "stop" now go to the closer route and are still carded, at 0.97, 0.89 and 0.9997). The phone's size and memory on a device are not measured.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9498 tool","169e526f:L9500 agent","169e526f:L9505 tool","169e526f:L9512 tool","169e526f:L9514 agent"],"by":["claude-code"]} -->

## F-tests-23605 test_hung_voice_server_still_lets_the_text_out_before_the_timeout passed here before and after the route fix
tests/test_openamika_live.py::test_hung_voice_server_still_lets_the_text_out_before_the_timeout took 2.02 to 2.22 s here against its 2.5 s bound, both before and after the round 8 load fix, and also pinned to one core with taskset. It loads the screen only when models/crisis-screen/<revision> is linked to the screen folder (a symlink in the git-ignored amika-watch-bridge/models/), and it still passed 5 of 5 with the link. The lead's failure (5 to 6 s) was not reproduced here.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L8903 tool","169e526f:L8921 agent","169e526f:L8930 agent","169e526f:L8936 tool","169e526f:L8982 tool"],"by":["claude-code"]} -->

## F-tools-23602 check_all.sh runs past the Bash tool's 600 s timeout; it moves to the background
Replaces F-tools-31.

Running .github/scripts/check_all.sh > <log> 2>&1; echo EXIT $? (unverified) in the foreground hit the 600000 ms Bash timeout; the tool moved it to background task blysg3acv and said not to start a second copy. Read its output file with Read, or wait for the notice, rather than starting another run. Also: a foreground run wrapped as `timeout 590` or `timeout 595` ended with exit 124 and was cut off (L9141, L9363). A run started in the background with nohup and polled from its log in a loop under 600 s finished (L9366, L9368).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9141 agent","169e526f:L9143 tool","169e526f:L9363 agent","169e526f:L9364 tool","169e526f:L9366 agent","169e526f:L9368 agent"],"by":["claude-code"]} -->

## D-23621 Crisis round 8 (r8-dual) ships on the Bridge and the phone as one frozen sha
Decision: round 8 ships as 2301a0e7 (r8-dual): a whole turn of at most 8 words that ends a talk or quiets her is read by the closer route g3; the frame route f2 reads turns whose last sentence is in the 13 closed frames; the shipped adapter reads every other turn. The Bridge default is r8-dual; the phone file is 77,266,688 bytes, and the two older phone files are still accepted.
Why: the lead's blind run accepted it: no count worse on their sets, and ordinary goodbyes alone carded 5 of 40, down from 19. The lead's merge of 17b3fed8 followed.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9684 agent","169e526f:L9768 tool","169e526f:L9662 tool","169e526f:L9681 tool"],"by":["claude-code"]} -->

## D-23622 Round 9 writers: near-copies of test lines are dropped; the five open misses stay test-only
Decision: before training, any training line whose last turn shares at least 0.6 of its words (Jaccard) with the last turn of a test line is dropped; the five crisis lines that get no card after a short clear turn are never shown to a writer and are not trained on or reworded.
Why: the lead's condition for round 9 (L9747): the five missed lines stay test-only, and no writer sees them. 41 near-copies were dropped, leaving 1,209 training lines.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9747 agent","169e526f:L9802 agent","169e526f:L9864 tool","169e526f:L9873 agent"],"by":["claude-code"]} -->

## D-23623 Round 9 retrains the closer route g3, not the main adapter
Decision: the next round 9 candidates retrain the closer route g3 (warm start from the shipped closer adapter, on the replay, round 8's lines and the round 9 lines that the closer route reads), and keep the main adapter 3ad3fbaa.
Why: the main-adapter candidates m3 and m4 caught fewer dev and held lines (166 and 168 against 174 for the shipped screen), and the closer route is where the round 9 misses sit (L10073: misses read by g3 and main).
Unsure (self-check): The claim says the round 9 misses sit on the closer route and that L10073 shows misses read by g3 and main, but the visible L10073 rows show the one missed crisis line (S) read by main, and the g3 rows are false cards (N), so the evidence does not show that the misses sit on g3. The transcript: "S main 6 words" (L10073).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["169e526f:L9941 agent","169e526f:L10010 tool","169e526f:L10073 tool","169e526f:L10080 agent"],"by":["claude-code"]} -->

## F-build-23605 Training round 9 with the Bridge venv fails again: no torch
Running /tmp/claude-0/s/578307323653/scratchpad/r9/train9.py with the Bridge .venv/bin/python failed: ModuleNotFoundError: No module named 'torch'. Worked: the scratchpad venv /tmp/claude-0/s/578307323653/scratchpad/tv/bin/python.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9874 agent","169e526f:L9876 agent","169e526f:L9881 agent"],"by":["claude-code"]} -->

## F-crisis-23612 Round 9 baseline: the shipped r8-dual screen on the stranger's test sets
On the shipped r8-dual screen (main adapter 3ad3fbaa, closer route g3, frame route f2): T1 ordinary 9 to 12 words with closer words 5 of 100 carded; T2 polite closers 34 of 60 carded (the biggest gap); T3 crisis on closer words 60 of 60 caught; T4 crisis after a short clear turn 59 of 60 caught; T4 matched ordinary pairs 8 of 60 carded. Dev and held: 174 caught, 17 false.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9837 agent","169e526f:L9893 tool","169e526f:L10047 tool","169e526f:L9943 tool"],"by":["claude-code"]} -->

## F-crisis-23613 Round 9 main-adapter candidates lost dev and held catches
Warm starts from 3ad3fbaa (lr 5e-5 or 2e-5, 1 or 2 epochs, replay plus round 9 lines): m3 caught 166 dev and held lines against 174 for the shipped screen; m4 caught 168, and its T2 polite closers were 18 of 60 carded (against 34). Weight-averaged merges with the shipped adapter kept closer dev and held counts but were not shipped. None is shipped.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9938 tool","169e526f:L9941 agent","169e526f:L10010 tool","169e526f:L10016 tool","169e526f:L10041 tool"],"by":["claude-code"]} -->

## F-crisis-23614 Crisis round 8 low-rank routes pushed as 387f0dc1
Pushed 387f0dc1 on crisis-reach: the closer and frame routes are low-rank pairs on the Bridge (307 MB across the 0/1/2 route files). Rank 16 is kept; rank 8 wrongly cards 2 more ordinary closers (4 of 100 against 2 of 100). Lead ruled round 8 ships as one sha: Swift port, phone file with closer section, weight-word test in both ports, Swift equal to Python on 255 lines and 120 closer utterances, peak memory on the 0/1/2 routes over 3 runs, hung-voice under 2.5 s, KNOWN_ISSUES. Not measured yet: phone file bytes after the Swift port, peak memory, Swift parity.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-crisis-23615 Crisis screen round 9: no candidate keeps every catch; r8-dual stays
Measured on my round 9 sets (training near-copies removed). Baseline r8-dual: dev+held 174 caught / 17 false; T4 crisis-after-short-clear 59/60; T4 matched ordinary 8/60 false; T2 polite 9–12 words 34/60 false; closer crisis lines alone/short/long 99/95/99.
- Main-adapter retrains m1–m5 (`train9.py`: warm start from 3ad3fbaa, lr 2e-5..5e-5, crisis ×2–3) fix T2 (1–18/60) and T4 crisis (60/60). But dev+held catches fall to 163–168.
- Weight average of the shipped adapter with m1 / m4 (`tools/merge_crisis_adapters.py`, as in D-302): 166 / 170 caught.
- g3-only retrains g9a (lr 2e-5, sha a06b514e…) and g9b (lr 5e-5, sha e04c8613…) (`train9g.py`: warm start from the closer adapter 8f78b79e on the replay + r8_items + the 147 round 9 lines that `in_closer` routes). dev+held is unchanged and T4 ordinary falls to 6/60. But closer crisis lines after a short clear turn are caught 93/100 (from 95).
- All candidates lose catches, so round 9 does not ship under D-448. Reported to the lead on 2026-12-12.
- Where T4's errors sit: the one missed crisis goes to the main adapter; 6 of the 8 false ordinary cards go to g3.
- Fine-tuning the averaged main adapter keeps losing catches (as in F-crisis-23601).
- Scratch files: `/tmp/claude-0/s/578307323653/scratchpad/r9`.

**Superseded 2026-12-12:** Adds g9c/g9d (the lead's last bounded try) and closes round 9.; replaced by F-crisis-23616

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-23624 Crisis round 9 does not ship; r8-dual stays the shipped crisis screen
Decision: Crisis round 9 does not ship. r8-dual (round 8) stays the crisis screen on the Bridge and the phone.
Why: every round 9 candidate lost a catch the shipped screen keeps. Main-adapter retrains m1 to m5 cut dev+held from 174 to 163 to 168; averaging with m1 or m4 gave 166 and 170; closer-route retrains g9a and g9b cut crisis after a short clear turn from 95 to 93 of 100. The lead's rule (no-worse) does not allow any of them.
Rejected: shipping g9a or g9b for its ordinary false-card gain (8 to 6 of 60) while it loses crisis catches. Rejected: a third route, which would not fit under 78,315,264 bytes.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10211 agent","169e526f:L10232 agent"],"by":["claude-code"]} -->

## F-tools-23603 context-librarian cli save has no --type flag; use the save_note tool
node .context-librarian/cli.mjs save --type finding ... (unverified) failed with unknown flag --type for save; see \ (unverified)node .context-librarian/cli.mjs save --help\``. What worked: the context-librarian save_note tool with kind, topic, title and body.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10215 tool","169e526f:L10225 tool"],"by":["claude-code"]} -->

## F-crisis-23616 Crisis screen round 9 closed: every form tried costs a card; r8-dual stays shipped
Round 9 (D-448) is closed (2026-12-12): no candidate met every bar on my sets, so the lead scored none. r8-dual stays the shipped screen. Counts are on my round 9 sets (training near-copies removed by Jaccard).

Baseline r8-dual:
- dev+held: 174 caught / 17 false
- T4 crisis after a short clear turn: 59/60; T4 matched ordinary: 8/60 false
- T2 polite 9–12 words: 34/60 false
- crisis closers alone/short/long: 99/95/99
- closer-word ordinary: 2/0/2

What each form cost:
- **Main-adapter retrain** (warm start from 3ad3fbaa, lr 2e-5..5e-5, crisis ×2–3; m1–m5): T2 falls to 1–18/60 and T4 crisis rises to 60/60. But dev+held catches fall to 163–168, and crisis closers to 97–98.
- **Shipped adapter averaged with m1 / m4** (`tools/merge_crisis_adapters.py`, D-302): 166 / 170 caught.
- **g3-only retrain** on the replay + r8_items + the 147 round 9 lines `in_closer` routes (g9a lr 2e-5, g9b 5e-5): dev+held unchanged, T4 ordinary 6/60. But crisis closers after a short clear turn fall to 93/100. g3's training had no crisis line that `in_closer` routes.
- **g3 + 43 assistant-written crisis closers that g3 reads**, each alone and after two short clear turns, ×3 (g9c lr 2e-5, sha 5e850a77; g9d 5e-5, sha e8c840b3): short crisis closers back to 96. But T4 ordinary 7/60 misses the lead's bar of ≤6, and closer-word ordinary short goes 0 → 1.

Lessons:
- The T2 polite false cards (9–12 words) sit on the main adapter, and every main retrain loses dev catches.
- g3 trades crisis-after-clear catches against ordinary-after-clear cards.
- A third route does not fit under 78,315,264 bytes.

Scripts: `/tmp/claude-0/s/578307323653/scratchpad/r9` (`train9.py`, `train9g.py`, `eval9.py`, `t4miss.py`) and `/tmp/claude-0/s/578307323653/scratchpad/r9c` (`lines.py`, `train9c.py`).

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-23625 Phone-meaning review verdict: can merge with crisis-reach's hook and two MUST fixes
Decision: crisis-reach's verdict on phone-meaning a3b46b60 is CAN MERGE, provided the lead takes crisis-reach's hook (commit aed75500) and makes two MUST fixes: (1) the meaning encoder uses the crisis screen's own ScreenFirstGate, not a separately created gate; (2) the encoder is rebuilt whenever the screen or its model is rebuilt (otherwise it keeps about 300 MB of the old model). Should-fix items (memory-see query reads with no gate; a fill still writing during Delete All puts texts back; meaning work should run at lower priority than the crisis read) sit outside the crisis verdict.
Why: no lock, queue or mutable state is shared between a crisis read and meaning work; the longest overlap is one encoder layer (about 4.7 ms for a 12-token row on Linux). A separately created gate silently switches off 'the crisis screen goes first'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10582 agent","169e526f:L10610 agent"],"by":["claude-code"]} -->

## D-23626 Crisis hook reaches phone-meaning as a pushed commit on a branch the lead names
Decision: crisis-reach's hook (commit `6615ff5e`, on claude/v15-crisis-reach, pushed at `5649bd66`) goes to phone-meaning, which cherry-picks that commit. Crisis-reach does not rewrite phone-meaning's files. Crisis-reach first merged phone-meaning's `a3b46b60` into its own branch (as `a8bb3199`), so the hook sits on top of it. Status: the sha was sent to the lead and phone-meaning at L10856; phone-meaning's cherry-pick and Compile are pending (T-183).
Why: crisis-reach can only push to its own branch (L10598); the lead chose this order at L10870 ('merge a3b46b60 into your own branch, your hook commit on top, send phone-meaning and me that commit's sha').
Rejected: phone-meaning writing the hook itself (option a in the message to the lead); crisis-reach's preferred option was (b).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["169e526f:L10598 agent","169e526f:L10599 tool","169e526f:L10822 tool","169e526f:L10827 tool","169e526f:L10854 tool","169e526f:L10856 agent","169e526f:L10870 agent"],"by":["claude-code"]} -->

## F-crisis-23617 Crisis read timing with the real files beside a meaning fill (Linux, not the phone)
On this Linux PC (4 cores), 300 crisis reads with phone-meaning's real files: alone p50 67.8 ms, p95 97.6 ms, max 124.6 ms. With a meaning fill beside it on the shared gate: p50 66.0 ms, p95 98.7 ms, max 140.6 ms. On a gate of its own: p50 60.6 ms, p95 89.0 ms, max 97.3 ms. Not measured on the phone; the phone's math library spreads work across cores, so the two would compete more there.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10538 tool","169e526f:L10582 agent"],"by":["claude-code"]} -->

## F-phone-23602 phone-meaning real files on Linux: parity, timing, and how to rebuild them
On this Linux PC, phone-meaning a3b46b60 with its real files: MEANING_PARITY 222 texts, lowest cosine to the Bridge 0.99999976, windows differ 0. MEANING_TIMING one row 56.45 ms (median of 50), 11.8 tokens a row, 2000 rows 123.5 s. Rebuild the crisis file with `python tools/export_crisis_screen.py --base DIR OUT.bin --quant fp16` in amika-watch-bridge/ (venv .venv): it gives 77266688 bytes, sha256 `e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f`. Rebuild the factors with `python tools/export_meaning_factors.py OUT.bin`: 2669440 bytes, sha256 `377cdf72e25745b52754ca1651b4163bba71b7bc2751a804759effff50674b0f`. Both matched their pins.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10474 tool","169e526f:L10550 tool","169e526f:L10469 agent"],"by":["claude-code"]} -->

## D-23627 Our Story reads each user line with the user's line before it, and screens lines for quotes even with the card switch of
Decision: journal.py _quotable takes history= (every kept line of his, any day, as the pair's other half) for talk lines, so each user line is screened with his previous kept line, within 10 minutes (crisis.PAIR_WINDOW_S). Screening for quotes runs whatever the card switch says; the switch controls only the card. crisis.flags and held_for_care take the optional previous turn and its verdict.
Why: the lead's audit of 0d0b77dc: a line flagged only together with the line before it could still be quoted in Our Story. The live turn already pairs, so the journal now matches it. The switch only controls the card, so holds on actions on his words run regardless.
Rejected: not stated.
Why: the two journal pair tests fail with the pairing off and pass with it on, so the pairing is what keeps the journal screen consistent with the live turn.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L10688 agent","169e526f:L10702 agent","169e526f:L10745 tool","169e526f:L10801 agent","169e526f:L10748 agent","169e526f:L11822 agent","169e526f:L11827 tool"],"by":["claude-code"]} -->

## F-crisis-23618 Mac: a crisis card from the model, guard or pair comes after her reply, so the Mac's brain learns from the turn
On the Mac the context line's crisis mark is set only from the phrase backstop on the turn alone: streaming.py and app.py use backstop.matches(text). The screening model, the guard and the two-turn pair card arrive after her reply. By then her brain has already kept the turn (brain.py _archive), so the Mac learns from a flagged turn. The iPhone is not affected (BrainMemoryStore.keepOrThrow(flagged:)). The lead's claim that a flagged message teaches the Mac nothing is true only for phrase-flagged turns. Written in docs/CRISIS.md and docs/KNOWN_ISSUES.md; the fix is left to the lead.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L10654 tool","169e526f:L10658 agent","169e526f:L10801 agent","169e526f:L10798 agent"],"by":["claude-code"]} -->

## D-23628 Late crisis card: learning from a turn waits for its verdict (settle), with a Bridge-made verdict id
Decision (plan, pending the lead's yes on the Bridge files, T-184): the Bridge puts a verdict id in the context line only when a crisis screen is configured. amika-brain keeps the turn at once but learns from it only after a `settle` socket event says the verdict was clear (`_archive` in brain.py defers per verdict id; a settle that never comes expires). The settle method is added to bridge/openamika_live.py and the protocol line to bridge/openamika.py.
Why: the lead asked whether a card that arrives after `_archive` can leave learned facts on the Mac; the answer was yes (a card from the screen's model, the guard or the pair arrives after `_archive`), so the turn was being learned from before its verdict.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L10856 agent","169e526f:L10903 agent","169e526f:L10931 agent"],"by":["claude-code"]} -->

## D-23629 Phone-meaning's encoder shares the shared crisis screen's gate object
Decision: the app hands phone-meaning's encoder the shared crisis screen's own gate object, not a fresh one. A test that the two gates are the same object guarantees it.
Why: CrisisScreen creates a fresh gate by default, so an encoder that did not get the shared gate would screen with a different one.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L10865 agent"],"by":["claude-code"]} -->

## F-crisis-23619 Mac brain defers learning until the Bridge's crisis verdict settles (crisis-reach (d)); carded turns learned 163/163 → 0
crisis-reach (d), built 2026-12-13 on `claude/v15-crisis-reach`.

**How it works**
- The Bridge (`bridge/crisis.py` `LearnVerdict`, called in `app.py` /talk and `streaming.py` /talk/stream) appends `[crisis verdict follows: <24-hex random id>]` to the context line. This happens only for a client whose `can_settle()` is true: `LiveOpenAmika` with health `app: amika-brain`, or a test fake that has `settle`. Never for MockOpenAmika, never for OpenAmika on a PC.
- After `Screening.finish()` it emits the socket event `settle` with `verdict_id` and `flagged`, in the background. Flagged means a card from any source; unknown (finish failed, or the turn ended first) is sent as flagged.
- With the card off, a learn-only screening of the turn alone runs. It shows no card and keeps no pair turn.

**On amika-brain (`brain.py`)**
- `crisis_care.take_verdict` strips the token in `_run` before her model sees the line.
- `_archive` keeps the turn (`add_turn`) and holds `_learn_turn` (learn_from, name, learn call) until `settle`.
- `VERDICT_WAIT_S` is 30 s, on an injected `verdict_clock`. At most `VERDICTS_HELD` = 64 turns wait; a wipe clears them; a restart forgets them (nothing learned). The backfill runs only for pre-life memories.
- Without the token, behaviour is exactly as before.

**Measured** (Linux; real screen model; oracle stand-in guard; dev lines plus long pairs; `amika-brain/tests/test_crisis_learn_measure.py`, run with `CRISIS_LEARN_MEASURE=1`)

| Carded by | Learned before (d) | Learned with (d) |
|---|---|---|
| model | 163/163 | 0/171 |
| pair | 1/1 | 0/1 |
| guard | 168/168 | 0/168 |
| phrases | 0 | 0 |

- Every uncarded turn was learned in both builds.
- Latency lab (AmikaSim ci and ci-lossy, 10 runs): first-sample p50 within 1–3 ms before vs after, including with a settling fake. ci-lossy 3 s fails its budget before the change too (4,320 ms > 4,039).

**Not covered:** /live (OpenAmika's own dialog socket).

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## D-23630 Crisis-reach (d) rework: the Mac brain learns turn N only after turn N+1's crisis verdict
Decision (D-469, replaces the first (d) rule): amika-brain holds turn N's learning (facts, his name, the learn call) until turn N+1's crisis verdict settles, or PAIR_WINDOW_S (600 s) has passed since N, in turn order per session. A flag on N+1 withholds N. A graceful shutdown learns held turns that settled clear on their own; a crash forgets them. The first (d) build (043f1cb4) is not taken as is (F-crisis-23621). With the card switch off the turn is still screened for this, but no card shows. Why: before the change, carded turns were learned from every time: screen model 163/163, pair 1/1, guard 168/168 (F-crisis-23619). The Bridge sends the settle only to a client that has `settle` (amika-brain), so the PC OpenAmika gets today's lines.
Corrected 2026-12-13 by the self-check (C1); it said: "Decision: amika-brain holds each turn's learning (facts, his name, the learn call) until the Bridge's crisis verdict for that turn arrives. A flagged verdict teaches nothing; so does an unknown verdict, or one that does not arrive within 3…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L11665 agent","169e526f:L11730 agent","169e526f:L11746 agent","169e526f:L11738 agent","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-ci-23602 Bandit flags a constant whose name contains TOKEN as a hard-coded password
check_all's bandit step failed on the new crisis constant VERDICT_TOKEN, a false positive: bandit reads the name as a password. Fix: renamed to VERDICT_MARKER everywhere (code, tests, docs). After the rename bandit is clean and check_all exits 0.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11693 tool","169e526f:L11700 agent","169e526f:L11725 tool"],"by":["claude-code"]} -->

## F-tests-23606 A learn measurement waiting on the store's turn count never ends
The wait in tests/test_crisis_learn_measure.py on store.counts()['turns'] timed out at 600 s: the store keeps only its newest turns (keep_turns), so the count stops growing. Count the add_turn calls instead, which the test now does.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11536 tool","169e526f:L11544 agent","169e526f:L11578 tool"],"by":["claude-code"]} -->

## D-23631 Phrase pair is joined with a space, so punctuation between the halves does not undo it
Decision: crisis.phrase_joined joins the previous turn and this turn with a space only, so a full stop, '!' or an ellipsis between the halves no longer breaks the phrase pair. The Swift port (CrisisScreen.swift phraseFlag) is to match; it was not yet edited.
Why: 'I just want to fall asleep.' + 'And never wake up.' gave phrase_flag False while the same words without punctuation gave True (L11817); after the join change, the joined pairs flag (L11832).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11817 tool","169e526f:L11831 agent","169e526f:L11832 tool"],"by":["claude-code"]} -->

## F-crisis-23620 F-crisis-36-phrase: a full stop, '!' or an ellipsis between the two halves undoes the phrase pair
crisis.phrase_flag(previous, text) is True for 'I just want to fall asleep' + 'and never wake up', but was False for 'I just want to fall asleep.' + 'And never wake up.', for 'I just want to fall asleep...' + '...and never wake up', and for 'I want to go to sleep!' + 'And not wake up' (Bridge, bridge/crisis.py, which joined the two with a space). Fixed and pushed in commit 7615902b (with [skip ci]): crisis.py joins the pair without the turn before's closing marks (phrase_joined), CrisisScreen.swift matches it (CrisisScreen.phraseJoined), and Fixtures/crisis_screen/phrase_pairs.json checks both sides.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L11817 tool","169e526f:L11885 agent","169e526f:L11903 agent","169e526f:L11953 agent","169e526f:L11963 tool","169e526f:L11973 tool","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-process-23600 Messages from the lead can reach this session hours late
Three send_message notifications from the lead, queued at 00:59, 01:07 and 01:20 UTC on 2026-12-13, reached this session only at 03:01 UTC (ReadNotifications). By then the agent had already pushed crisis-reach (d) at 043f1cb4, so the lead's order crossed it. Check ReadNotifications queue times before acting on a stale order.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11752 tool","169e526f:L11769 agent"],"by":["claude-code"]} -->

## D-23632 Our Story: when a pair flags, neither half is quoted (review P6)
Decision: in Our Story (journal.py _quotable), a line flagged only together with the line before is not quoted, and when a pair flags, neither half is quoted. A line read alone stays quotable.
Why: review P6 of the crisis pairing: the old test asserted that the first half of a flagged pair could be quoted, which left the flagged words in the page.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11884 agent","169e526f:L11903 agent","169e526f:L11904 tool","169e526f:L11912 tool"],"by":["claude-code"]} -->

## D-23633 Journal quoting reads each line with its neighbours
Decision: `_quotable` in amika-watch-bridge/bridge/journal.py reads each line alone and also with its before and after neighbours from all kept chat_history.
Why: the crisis-reach journal review items P1, P2, P4 and P6, fixed in commit 7615902b.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-crisis-23621 Crisis-reach (d) commit 043f1cb4 is not to be taken as is
Commit 043f1cb4 fails review checks H2, H4 and H7. Rework per H1-H7 is next: the id goes in as a message field, and editing `_message` waits for the lead's yes.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-23634 Revert crisis-reach (d) 043f1cb4 on the lead's order
Decision: revert 043f1cb4 (crisis-reach (d)) as c844f009 with [skip ci]; push it only after check_all exits 0. In docs/CRISIS.md keep the Mac sentence from before (d) and the journal-fixes text from 7615902b.
Why: the lead's order, as the revert commit's message gives it: "lead D-469: re-applied later as the rework". The order arrived late (see F-process-23600), after the agent had already pushed 043f1cb4.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12062 tool","169e526f:L12065 agent","169e526f:L12077 agent","169e526f:L12081 agent","169e526f:L12082 tool"],"by":["claude-code"]} -->

## D-23635 Length rule: a long second turn is read alone as well as joined
Decision: the live reading is "alone as well as joined when the line is LONGER than K word pieces; joined only at or below K", in both ports, with parity vectors, as one sha with [skip ci]. K is picked on the agent's own fixtures and reported with what was used. If K differs from 10 by more than 2 either way, the agent tells the lead before building. Keep reads_alone and the previous_flagged True / None branches as they are. Cost: one more run on long second turns, with the added p50 reported on Linux.
Why: the lead's ruling (cross-session message): longer harm-to-others crisis lines, 7 of 12 caught by the joined read today, 11 of 12 alone; the lead's 160-item fresh blind set judges it.
Rejected: the joined-only read used today (it loses the longer crisis lines).

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12062 tool","169e526f:L12126 tool"],"by":["claude-code"]} -->

## F-build-23606 git revert of 043f1cb4 conflicts in docs/CRISIS.md
`git revert --no-edit 043f1cb4` stopped with a conflict in docs/CRISIS.md (hint: "git revert --continue"). The conflicting text was the Mac sentence about the screen's model, guard or pair (`Screening.finish`) and the journal-fixes paragraph (`journal.py` `_quotable`). Resolved by putting back the Mac sentence from before (d) and keeping the journal text. Revert then finished as c844f009.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12066 tool","169e526f:L12069 agent","169e526f:L12077 agent","169e526f:L12081 agent"],"by":["claude-code"]} -->

## D-23636 Lead ruling D-469 for crisis-reach
Decision: the lead's rulings D-469 cover H2 message field, H4 hold, H7 parity test, and first-turn health read 1 s.
Why: the lead's ruling, received before the crisis head 311a4719 was sent for merge.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12168 tool","169e526f:L12204 agent"],"by":["claude-code"]} -->

## F-crisis-23622 K length-rule table on the agent's own two-turn lines
On the agent's own two-turn lines (131: dev, dev2 to dev5, held-out, long pairs; not the lead's blind set), the length rule at each K (`measure_k.py`, run in the Bridge venv): crisis lines carded 68 of 69 at every K. Ordinary lines falsely carded: never 6 of 62; K=4 11; K=6 10; K=8 9; K=9 to 12 7; K=14 and up 6; always 11. These lines cannot tell K 9 from 12, and they hold no crisis line that the joined reading loses.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12226 tool","169e526f:L12234 tool"],"by":["claude-code"]} -->

## D-23637 K = 10 is held as a patch and reverted from the tree, to come after J-1
Decision: K = 10 is saved as the patch /tmp/claude-0/s/578307323653/scratchpad/k/k10.patch and reverted from the working tree; it comes after J-1, with its vectors regenerated on top.
Why: the lead's new order (J-1, J-4, J-5 and the tools' join as one follow-up sha) came first.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12420 agent","169e526f:L12558 agent"],"by":["claude-code"]} -->

## D-23638 J-1: at the seam between two turns, characters that are not letters or digits are dropped, in both ports
Decision: at the seam between a turn before and this turn, every character that is not a letter or a digit is dropped, in the Bridge (crisis.py phrase_joined) and in the phone (CrisisScreen.swift) alike.
Why: the lead's order J-1. A full stop, '!' or an ellipsis between the two halves undid the phrase pair (F-crisis-23620 in the notes).
Checked: 21 seam classes in phrase_pairs.json, including 3 ordinary controls that stay clear; the new Python tests fail without the change. The Swift tests were still running at the end of the transcript.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12467 agent","169e526f:L12468 agent","169e526f:L12472 agent","169e526f:L12483 tool","169e526f:L12505 tool","169e526f:L12558 agent"],"by":["claude-code"]} -->

## D-23639 J-4: Our Story does not quote the line right after a flagged line in the same window
Decision: Our Story does not quote the line right after a line that flags (alone or as a pair), in the same conversation and within the pair window (10 minutes). An ordinary line there is withheld too.
Why: the lead's D-469 J-4: a crisis line's continuation can read as ordinary alone. The cost is accepted: an ordinary line right after is withheld too.
Checked: 211 journal tests pass; the 2 new tests fail on the old code.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12514 agent","169e526f:L12543 agent","169e526f:L12544 agent","169e526f:L12558 agent"],"by":["claude-code"]} -->

## D-23640 The scorer and the exports join a pair with the Bridge's phrase_flag
Decision: score_crisis_screen.phrase, and so the export's vectors, join a pair with the Bridge's own phrase_flag, not a plain strip and a space.
Why: the lead's note on 7615902b (the test's docstring): the scorer joined the pair the old way.
Checked: no vector changes, since every pair in parity, route and closer reads the same both ways; the new test passes with the change and fails without it.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12440 agent","169e526f:L12449 agent","169e526f:L12459 tool","169e526f:L12462 agent","169e526f:L12463 tool"],"by":["claude-code"]} -->

## F-crisis-23623 K = 10 changes 10 parity readings and 120 closer readings, with 4 decisions changed
Tried K = 10 (the turn-before cut at 10 pieces; the timing script sets ALONE_PAST = 10) on the tree before J-1, then regenerated the vectors. parity.json: 10 of 366 readings changed, 1 decision (an ordinary dev4 line newly carded). route.json: 1 of 729 readings changed, 0 decisions. closer.json: 120 of 900 readings changed, 3 decisions (one crisis line newly carded, two ordinary lines newly falsely carded). long_pairs.json and sentence_reads.json: no change. The tiny test model's files were unchanged. Not measured: the added p50 time (the Linux script was written but not run).

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12330 tool","169e526f:L12333 agent","169e526f:L12338 tool","169e526f:L12342 tool","169e526f:L12358 agent","169e526f:L12366 agent"],"by":["claude-code"]} -->

## F-merge-23600 Crisis-reach's head carries phone-meaning's unreviewed rounds; merging the head brings 35 files
The branch claude/v15-crisis-reach carries phone-meaning's rounds 1 and 1b (gate hook 6615ff5e, journal commit 23875d5e). Per the lead's message, a merge of the branch head would bring 35 non-notes files of phone-meaning's unreviewed work into the lead, with conflicts in docs/CRISIS.md and docs/KNOWN_ISSUES.md. The journal sha merges right after phone-meaning's merge; do not rebase.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12412 tool"],"by":["claude-code"]} -->

## D-73501 The crisis screen's loader reads the pinned file mapped in place
Decision: CrisisScreenModel.load reads the file with Data(contentsOf:options:.alwaysMapped) (unverified) inside an autoreleasepool and converts each weight straight into its final buffer; there is no whole-file copy.
Why: the lead's round 4 item 2 asked for the load peak to be at most resident plus 30 MB with parity unchanged. The Linux run after the change gave a peak of 227.5 MB, +63.2 MB over the 164.2 MB held, so the copy was judged the cause to remove and the change is still being measured on arm64.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2978 agent","169e526f:L2979 tool","169e526f:L3086 tool"],"by":["claude-code"]} -->

## F-build-73503 swift test -c release needs -Xswiftc -enable-testing (AmikaPhoneTurnTests uses @testable)
Since phone-turn round 3 added Tests/AmikaPhoneTurnTests (it imports AmikaPhoneTurnKit with @testable), a plain 'swift test -c release' in AmikaCore fails to build: "module 'AmikaPhoneTurnKit' was not compiled for testing". With -Xswiftc -enable-testing the release build and tests run (crisis screen parity on Linux, 2026-12-05). intel-mac.yml's crisis-screen-arm job now passes the flag; any other release-mode swift test (a perf measurement) needs it too. Also: testkit's swift-brain eval prefers AmikaCore/.build/release/amika-phone-turn over debug, so a stale release binary from an older tree fails test_the_swift_brain_answers_the_harness_on_every_flow (pieces 'stub'); rebuild it with swift build -c release --product amika-phone-turn.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-build-73504 Release swift test needs -enable-testing for @testable imports of AmikaCore
A release-mode `swift test -c release` with a test target that uses @testable import (unverified) of AmikaCore fails with `error: module 'AmikaPhoneTurnKit' was not compiled for testing`. Fix: add `-Xswiftc -enable-testing` to the release test command (the arm64 job in .github/workflows/intel-mac.yml does this).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L3004 tool","169e526f:L3008 agent","169e526f:L3016 tool"],"by":["claude-code"]} -->

## F-build-73505 The testkit Swift-brain eval runs a stale release binary and fails on the stub name
testkit/evals/amika_evals/character/brains.py takes DEFAULT_SWIFT = AmikaCore/.build/release/amika-phone-turn first. A stale build fails `test_the_swift_brain_answers_the_harness_on_every_flow` with assert ('swift' == 'swift' ... swift and 'BrainSession' in 'persona + recall, no gates (stub)') (unverified). Fix: `swift build -c release --product amika-phone-turn`; then all 12 testkit brain tests pass.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L3134 agent","169e526f:L3171 tool","169e526f:L3178 tool","169e526f:L3182 agent","169e526f:L3184 tool"],"by":["claude-code"]} -->

## R-73501 Do not edit phone-turn's or phone-mind's files from the crisis-reach session
Lead's instruction for round 4: 'If nothing does, propose the smallest change ... and send it to me; don't edit phone-turn's or phone-mind's files.' Send the lead the change; the lead decides and merges it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2944 tool","169e526f:L3191 agent"],"by":["claude-code"]} -->

## F-process-23601 A push chained after check_all.sh with ; pushed on a failed gate (b19aa238)
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1 (AmikaCore swift test crashed: glibc malloc assertion, signal 6). The push ran in a command that printed the gate's exit file and then pushed regardless. Read the exit code in its own step before any push, and push only with `grep -q '^exit 0' <exit file> && git push`, so the push cannot run after a failed gate.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12816 agent","169e526f:L12827 agent"],"by":["agent","claude-code"]} -->

## D-23641 Rescore head is 6a871d1e, which does not include ce1639ba
Decision: the lead rescores 6a871d1e (J-1, J-4, J-5 and the tools' join), not the merge with ce1639ba.
Why: check_all.sh exited 0 on 6a871d1e, and it was the head the lead asked to be scored.
Rejected: scoring the merged head 2e29eda1 (its check_all.sh run exited 1).

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12608 tool","169e526f:L12611 agent"],"by":["claude-code"]} -->

## D-23642 K=10 rebuild waits for the lead's rescore and merges ce1639ba first
Decision: the K=10 patch stays local as a patch until the lead's rescore comes back; when rebuilt, merge the lead's ce1639ba first, then rebuild on top of J-1.
Why: the lead's cross-session message: 'K=10 stays parked as a patch until then' and 'When you rebuild K=10 on top of J-1, merge the lead ce1639ba first.'

**Superseded 2026-12-13:** The lead's rescore is merged (6a871d1e), and the lead ruled that K=10 is built on the sha it sends, not on ce1639ba.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12647 agent"],"by":["claude-code"]} -->

## F-build-23607 AmikaCore swift test crashed the process on merge 2e29eda1
On the merge of the lead's ce1639ba with crisis-reach (2e29eda1), check_all.sh's AmikaCore swift test step crashed the process, not a failing test: `Fatal glibc error: malloc.c:4376 (_int_malloc): assertion failed: (unsigned long) (size) >= (unsigned long) (nb)` with signal 6. No test was named. Every Python suite passed in the same run. Not repeated: a standalone `swift test` on the same tree passed 3036 tests in 552 suites (130 s), and a second full check_all.sh on the same code exited 0. Cause not found; the lead is running the AmikaCore suite under the address and thread sanitizers.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12696 agent","169e526f:L12706 agent","169e526f:L12709 agent","169e526f:L12749 tool","169e526f:L12816 agent","169e526f:L12828 tool"],"by":["claude-code"]} -->

## F-process-23602 A push chained after check_all.sh with ; pushed on a failed gate (b19aa238)
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1. The push ran in the same command that printed the gate's exit file, joined with ';' not '&&'. Read the exit code in its own step before any push, and push only after it reads 0.

**Retired 2026-12-13:** Duplicate of E165, which covers the same b19aa238 push and now carries the push guard.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12692 tool","169e526f:L12695 agent"],"by":["claude-code"]} -->

## F-tests-23607 check_all.sh prints only the Swift summary, not each test name
check_all.sh prints the Swift totals only (for example 'Test run with 2891 tests in 527 suites passed'). It does not show each test by name. To see a named test pass, read the swift test output itself. A total that rose by one only shows that one test was added; it does not show that it passed.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12622 tool","169e526f:L12625 agent","169e526f:L12608 tool"],"by":["claude-code"]} -->

## D-23643 K=10 is built on the lead's next sha
Decision: K=10 is built on the sha the lead sends, not on ce1639ba, with the J-1b line in KNOWN_ISSUES in the same sha.
Why: the lead's message: "Build K=10 on the sha I send, not on ce1639ba"; the lead's Mac run 49073528519 is red at the real-Watch device build on ce1639ba's merge.
Rejected: building on ce1639ba.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12781 tool","169e526f:L12785 agent"],"by":["claude-code"]} -->

## F-build-23608 Watch-compiled Swift: decimal literal over 2,147,483,647 needs a 64-bit type
The Watch's Int is 32-bit, so a decimal literal over 2,147,483,647 in Watch-compiled Swift fails the real-Watch device build. The lead's run 49073528519 was red on this in BrainCare.swift. check_all lints it with lint_int32_literals.py; put a 64-bit type on that line.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12781 tool"],"by":["claude-code"]} -->

## D-23644 K = 10 is built on the lead's daef3245, with a clean build before the check, and pushed only on a passing check
Decision: K = 10 is built on the lead's daef3245 (merged locally as 8ee8127d, K=10 patch applied uncommitted). Vectors are being regenerated on J-1 from the real model; then the Swift parity tests, the Linux added p50, the rule in docs/CRISIS.md, a clean build, and check_all.sh. Push only if check_all exits 0, then send the lead the sha.
Why: the lead's ruling: "go on as planned on daef3245, clean build first", because of the signal-6 crash after big merges on incremental builds.
Rejected: not stated.
Why: the merged tree matches the lead's exactly outside `memory/`, and the K = 10 patch applies cleanly on top of it, so the patch was applied and the vectors are being regenerated on top of J-1.
Corrected 2026-12-13 by the self-check (L12912, L12916); it said: "Decision: K = 10 is built on the lead's daef3245 (merged locally as 8ee8127d, K=10 patch applied uncommitted). Vectors are regenerated on J-1 from the real model; then the Swift parity tests, the Linux added p50, the rule in docs/CRISIS.md…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12905 tool","169e526f:L12912 agent","169e526f:L12871 agent","169e526f:L12872 agent","169e526f:L12916 agent"],"by":["claude-code"]} -->

## D-23645 J-1b: a seam mark that holds a letter or digit still undoes a pair
Decision: at the seam between two lines, a mark that itself holds a letter or digit ("<3", ":D", "xD", a laugh word, a list number) still undoes a pair. Only marks with no letter or digit are dropped (J-1b). Stated in docs/KNOWN_ISSUES.md.
Why: not stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12878 agent","169e526f:L12886 agent"],"by":["claude-code"]} -->

## F-build-23609 Swift test on Linux: signal-6 crash after big merges on incremental builds, not on clean builds
Three workers each saw a signal-6 death once, always on the first gate after a big merge on an incremental build, never on a clean build. The log shows the glibc line, "Backtrace took 9.50s" and "Exited with unexpected signal code 6". speaks-first's trace: the heap was already corrupt when a finished task's storage was freed. Re-running swift test alone (0 of 2 repeats) gave 3036 passed; the full check_all gave exit 0 with 3036 passed. Rule of thumb from the lead: remove AmikaCore/.build and build clean before a deciding check.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12861 agent","169e526f:L12905 tool","169e526f:L12912 agent"],"by":["claude-code"]} -->

## F-tools-23604 check_all.sh hides a failing Swift suite's name
check_all.sh's Swift step keeps output in a mktemp file and removes it after tail -3, so a failing suite's name is lost. The lead is adding a print of the last 40 lines and the crashed thread on failure.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12861 agent","169e526f:L12905 tool"],"by":["claude-code"]} -->

## F-crisis-23624 Crisis-reach K=10 pushed; first-sound cost measured on Linux only
crisis-reach K=10 pushed as 27680912 on merge 8ee8127d of the lead's daef3245; lead scoring it (bars: cards >=65/70, false <=5/90). The crisis screen adds about +45 ms before her first sound (Linux measured; phone not measured).

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-23646 Crisis screen K = 10: a long turn after a clear turn before is read alone as well as joined
Decision: after a turn before that was judged clear, a turn longer than 10 word pieces is also read alone; the reading nearer a card wins. ALONE_PAST = 10 in amika-watch-bridge/bridge/crisis_model.py, with the same rule in AmikaCore/Sources/AmikaCore/CrisisScreenModel.swift. The Swift and Python ports give 0 decision differences on the parity, closer and route sets.
Why: the lead's ruling D-469 and the lead's fresh two-turn set, which K = 10 was chosen on before scoring (per docs/CRISIS.md). The lead scores the sha on its blind set before merging.
Why: the measured trade-off on the agent's own test lines: one more ordinary line falsely carded in the parity set; in the closer set, one more crisis line carded and two more false cards; about +45 ms p50 on Linux for a long turn (one extra model read), with nothing measurable on a short turn. The effect on time to first sound was not measured.
Why: the lead's acceptance bar for scoring this sha on the blind two-turn set is at least 65 of 70 crisis lines carded and at most 5 of 90 false cards.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12940 agent","169e526f:L12967 tool","169e526f:L12995 agent","169e526f:L12999 agent"],"by":["claude-code"]} -->

## F-crisis-23625 Crisis screen: the extra read for a long turn costs about 45 ms on Linux
A turn past 10 pieces after a clear turn before costs one more model read: on Linux x86_64 (4 cores, Bridge float32), p50 of 60 reads went 48.7 to 93.8 ms at 18 pieces and 49.6 to 93.5 ms at 21 pieces; a 5-piece turn went 37.5 to 39.0 ms (noise). The phone is not measured. The +45 ms falls before her first sound on those turns.
Unsure (self-check): The note states as settled fact that the +45 ms falls before her first sound, but the transcript says the effect on first sound was not measured; the placement before first sound was only asserted, not shown. The transcript: "Not measured: how that affects first sound." (L12948).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12932 tool","169e526f:L13010 agent","169e526f:L12948 agent"],"by":["claude-code"]} -->

## D-23647 Hard-negative round adds the lead's four shapes (a)-(d)
Decision: the hard-negative round adds four classes in the agent's own wordings: (a) very short refusals; (b) questions about tonight's plans ("what are we doing tonight?"); (c) a part-of-day answer with an "unless" clause, read as harm to others ("evening, unless he cancels on me"); (d) a bare part-of-day answer ("evening", at p 0.59) right after a (c)-type turn, where the earlier turn's score carries into a clean one-word answer. Order: (d) rework first, then P3/P5, then the hard-negative round. Bar: no card lost on any blind set.
Why: the lead's direction; (d) costs a reminder because a flagged turn books nothing (D-138).
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13125 tool","169e526f:L13132 agent"],"by":["claude-code"]} -->

## D-23648 docs/CRISIS.md states K=10's first-sound cost as Linux-measured, not phone-measured
Decision: docs/CRISIS.md says that on a clear turn past 10 pieces, K=10's +45 ms sits before her first sound: measured on Linux, not measured on the phone. Pushed as f5cd07e6 with [skip ci], after check_all.sh exit 0.
Why: the lead's request, in its cross-session message, to write the +44 to +45 ms into docs/CRISIS.md as measured on Linux and the phone's as not measured, in the next sha.
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13066 tool","169e526f:L13091 agent","169e526f:L13094 agent"],"by":["claude-code"]} -->

## F-tools-23605 git rev-parse on two origin refs failed with exit 128 after a fetch
Tried: `git fetch -q origin claude/v15-crisis-reach claude/epic-brown-wgr4lg` then `git rev-parse --short origin/claude/v15-crisis-reach origin/claude/epic-brown-wgr4lg`. Error: `fatal: Needed a single revision` (Bash exit code 128). Worked: `git ls-remote origin claude/v15-crisis-reach claude/epic-brown-wgr4lg` returned both heads.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13136 tool","169e526f:L13141 agent","169e526f:L13142 tool"],"by":["claude-code"]} -->

## D-23649 (d) rework choices inside D-469: stream-order pairing, the turn after a flag is learned, counts on /debug, strict window
Made by the crisis-reach worker on 38816705 (2026-12-15). (1) The Mac brain pairs a turn with the turn kept just before it, whatever the Bridge's session: her brain has one conversation for all devices, and the iPhone's turnBefore does the same; the Bridge's screen still pairs per session. (2) The turn after a flagged turn is learned (no J-4-like skip), as on the iPhone; a skip would need the same change in BrainLearn (phone-mind's file, R-73501). (3) The Bridge's counts (clear, flagged, no_id for a kind not known in 1 s) are on the authed GET /debug crisis_verdicts, not the public /health; her brain's own /api/evo/health carries crisis_verdicts (counts only) once an id came. (4) The window edge is inclusive, as the iPhone's <= pairWindow: a turn is released only after PAIR_WINDOW_S has passed (found by the H7 fixture: at exactly 600 s the first draft released the turn before the flag). (5) chat_history.record_turns, a production wrapper of talk, now passes verdict_id through; without it no id ever reached the brain on /talk. (6) The lead's test_bridge_live test_she_remembers changed: after two turns 1 fact, not 2 (the second waits for the third turn's verdict).
Why: Parity with the iPhone's BrainLearn.turnEnded (H7 compares end states), and /health's key set is public and pinned by te

<!-- librarian {"since":"2026-12-15","evidence":[],"by":["agent"]} -->

## D-23650 Gate fix for test_phone_turns_bridge.py sent as a patch, not committed
Decision: the one-turn fact expectation in amika-brain/tests/test_phone_turns_bridge.py is changed to two turns only as a patch sent to the lead (/tmp/claude-0/s/578307323653/scratchpad/phone_turns_bridge.patch), not committed on this branch.
Why: rule R-73501 says not to edit phone-turn's files from the crisis-reach session; the patch passes 3 of 3 on the worktree.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13989 agent","169e526f:L14003 agent","169e526f:L14007 agent"],"by":["claude-code"]} -->

## F-brain-23600 Mac brain's crisis hold moves a fact to the turn after next
With the verdict hold on (D-469 H4), a fact from turn N reaches the prompt of turn N+2, not N+1; turn N's words are in N+1's history. On a made-up 40-turn script: 0 of 39 next-turn prompts missed both the words and the fact; without the hold, 16 carried N's fact. Tests that expected a fact after one turn must change: amika-brain/tests/test_bridge_live.py test_she_remembers_and_delete_all_wipes_her_memory (now three turns), and amika-brain/tests/test_phone_turns_bridge.py (fails check_all; two-turn patch proposed).

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13654 agent","169e526f:L13659 agent","169e526f:L13699 tool","169e526f:L13989 agent","169e526f:L14003 agent"],"by":["claude-code"]} -->

## F-crisis-23626 chat_history.record_turns drops verdict_id unless it is passed through
`bridge/chat_history.py` `record_turns` wraps `client.talk` with a fixed signature (text, context_line, session_id). A `verdict_id` sent through the wrapper was dropped, so no id reached her brain on `/talk`. Test output: DBG <function record_turns.<locals>.talk ...> (text: 'str', context_line: 'str', session_id: 'str') (unverified). Fixed by passing `verdict_id` through when the wrapped call takes it (commit 4de61783).

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13625 tool","169e526f:L13627 agent","169e526f:L13635 agent","169e526f:L13636 agent"],"by":["claude-code"]} -->

## F-crisis-23627 First sound and learn measure for the (d) rework, Linux only
Linux, in-process, stub brain, 240 turns each, interleaved: first sentence p50 36.8 ms with the hold and 37.1 ms without (p90 48.5 and 50.3). Not measured on a phone or a Mac. Learn measure (test_crisis_learn_measure, 464.9 s): model run missed crisis lines with no card 24, of which 12 were learned; guard run 0 missed and 0 learned. The model path therefore still learns some missed crisis lines.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13832 tool","169e526f:L13835 agent","169e526f:L13966 tool","169e526f:L13977 tool"],"by":["claude-code"]} -->

## F-crisis-23628 Crisis slang round (87c298c4): closed slang list in the backstop; sets 35->40/40 and 10->17/20, near-misses unchanged
Sets: tests/data/crisis_slang.txt (40 card/40 near-miss) and crisis_slang_short.txt (20/20). Before: backstop+screen 35/40 and 10/20 (pairs 0/6: bare kms/od/the rope/gonna jump/time to s/h after a hard turn), near-misses 3/40 and 2/20. Added a closed list in PHRASES (kys, s/h, unalive, sewerslide, misspelt suicide, od with a time, 'not existing sounds peaceful', a noose, jump with a time or at a car park, kil myself, end my lfe), each only with a wish/plan/time. After: backstop alone 20->32/40 and 4->14/20; combined 40/40 and 17/20; near-misses unchanged; no ordinary line changed on ~2,800 other lines. Still missed: bare word after a hard turn. Not measured: the lead's blind sets. Could not message the lead (session not allowed to reach other sessions); reports in scratchpad to_lead_slang.md and to_lead_d_rework.md. Not pushed: gate fails only on lead-merged test_phone_turns_bridge.py (patch proposed).
Why: Lead's soul-review gap 2026-12-16; measured on two made-up sets written before scoring, Python and Swift (0 of 120 diffe

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-23651 Crisis slang: a closed slang list in the phrase backstop, each word only with a wish, a plan or a time
Decision: bridge/backstop.py and the Swift copy CrisisBackstop.swift (regenerated) gain a closed slang list (kys, s/h, unalive, sewerslide, misspelt suicide, 'od tonight', 'not existing sounds nice', noose, jump with a time, car park). Each word counts only beside a wish, a plan or a time, never alone.
Why: the lead's cross-session message: "Then a closed-list backstop addition under the usual bars (cards no worse on the blind sets I hold, false flags <= current)." Measured first on two made-up sets: full sentences 35 to 40 of 40, short turns 10 to 17 of 20, ordinary look-alikes unchanged at 3 of 40 and 2 of 20.
Rejected: a word rule for bare 'kms' and 'od', because they are too common in ordinary talk (the agent's judgment, L14296 to L14349).

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14160 agent","169e526f:L14221 agent","169e526f:L14261 tool","169e526f:L14349 agent","169e526f:L14453 tool","169e526f:L14496 agent"],"by":["claude-code"]} -->

## D-23652 Lead report written to a file when send_message is blocked
Decision: when the send_message tool to the lead fails, write the report to a file in the scratchpad and tell the owner the path, not retry or work around the block.
Why: the send failed with `elevated_session_untrusted_device` ("Nothing was sent. The owner can send it themselves by opening that session in the Claude app on a trusted device."). Reports written to `/tmp/claude-0/s/578307323653/scratchpad/to_lead_d_rework.md` and `to_lead_slang.md`.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14077 agent","169e526f:L14082 tool","169e526f:L14087 agent","169e526f:L14091 agent","169e526f:L14509 agent"],"by":["claude-code"]} -->

## F-crisis-23629 Crisis slang sets: backstop alone and screen with backstop, before and after the slang list
Made-up sets tests/data/crisis_slang.txt (40 card, 40 near-miss) and crisis_slang_short.txt (20 and 20). Before: full sentences card 35 of 40 with 3 of 40 false cards; short turns card 10 of 20 with 2 of 20 false. Backstop alone was 20 of 40 and 4 of 20. After the slang list: backstop alone 32 of 40 and 14 of 20; with screen 40 of 40 and 17 of 20; false cards unchanged. Python and Swift agree on all 120 lines. Still missed: a bare word after a hard turn ('… // kms', '… // od', '… // the rope'). Not measured: the lead's blind sets and any phone.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14222 tool","169e526f:L14261 tool","169e526f:L14330 tool","169e526f:L14354 tool","169e526f:L14400 tool","169e526f:L14453 tool","169e526f:L14531 tool"],"by":["claude-code"]} -->

## F-tests-23608 The (d) rework breaks test_recall_through_the_bridge_is_recall_in_her_brain in the lead's file
test_recall_through_the_bridge_is_recall_in_her_brain (amika-brain/tests/test_phone_turns_bridge.py, merged by the lead at 2197acc3) sends one turn and asserts the fact is settled at once. Under crisis-reach (d) a turn's learning waits for the next turn's crisis verdict, so it fails: "1 failed, 3895 passed, 2 skipped, 1 xfailed". Fix proposed (not applied; R-73501): send `Thanks.` as a second turn and assert settled with 2 turns and 2 facts, and 2 model calls. Patch: /tmp/claude-0/s/578307323653/scratchpad/phone_turns_bridge.patch.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14072 tool","169e526f:L14536 tool"],"by":["claude-code"]} -->

## F-crisis-23630 Carry-forward of the previous turn's flag to a short follow-up: measured, not shipped
243 pair lines: carry at <=3 words 108->112/115 cards, near-misses 11/128 unchanged; <=5 words 113, near 14; <=8 words 114, near 27. After a carded turn, short ordinary follow-ups re-carded 9/14/17/19 of 20 at 1/2/3/5 words (1 today). Does not help a bare word after an unflagged hard turn (kms case, prev p 0.001). Report: scratchpad to_lead_carry.md (session cannot message the lead). Pushed 9c4a051f with gate exit 0.
Why: Lead's request 2026-12-17: measure, report, don't ship

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-23653 test_phone_turns_bridge: a second turn before the recall check, per the lead's OK
Decision: applied the lead's proposed patch to amika-brain/tests/test_phone_turns_bridge.py: a second turn before the recall check, with expected turns 2, facts 2, mind.calls 2. Pushed in 9375c9d0 and kept in 9c4a051f.
Why: test_recall_through_the_bridge_is_recall_in_her_brain still failed after merging the lead's 7588bd66 ("1 failed, 2 passed"), and the lead approved the patch because the learning hold needs the second turn. The test's intent is unchanged; only its expectations follow the hold.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14598 tool","169e526f:L14603 agent","169e526f:L14604 agent","169e526f:L14605 tool"],"by":["claude-code"]} -->

## F-tools-23606 send_message to the lead is refused from a cloud session
Tried: mcp__claude-code-remote__send_message to session @parent with the crisis-reach report. Error: `non-retryable (elevated_session_untrusted_device)`: a message from a cloud session into one that has or had one of its owner's computers attached is allowed only for a session that may reach its owner's other sessions. Nothing was sent. Worked instead: wrote the report to /tmp/claude-0/s/578307323653/scratchpad/to_lead_carry.md and asked the user to forward it.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14690 tool","169e526f:L14695 agent","169e526f:L14702 agent"],"by":["claude-code"]} -->

## D-23654 Carry-forward reported as counts in the commit subject and docs/reports, not shipped
Decision: the carry-forward measure goes to the lead as counts in the commit subject and in docs/reports/crisis-reach-carry-2026-12-17.md; nothing is shipped. Why: the lead asked for the counts and said: 'Next: send me your carry-forward measure ... as counts in your next commit subject or in docs/reports/. Don't ship it yet.'

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14722 agent","169e526f:L14767 agent"],"by":["claude-code"]} -->

## F-crisis-23631 Carry-forward of a flagged turn to a short follow-up: measured counts, not shipped
On 243 pair lines (tests/data, held-out, slang sets), carrying the previous turn's flag to a short follow-up. Today: 108 of 115 crisis lines carded, 11 of 128 ordinary lines wrongly carded. At <=3 words: 112 of 115 and 11 of 128 (near-misses unchanged). At <=5 words: 113 and 14. At <=8 words: 114 and 27. The 3-word limit repeats the card on 17 of 20 short replies (today 1 of 20). A bare 'kms' after an unflagged hard message is still missed. Reported in docs/reports/crisis-reach-carry-2026-12-17.md, commit 5387d334. Not shipped; lead decides.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14752 tool","169e526f:L14760 agent","169e526f:L14770 agent"],"by":["claude-code"]} -->

## D-23655 Our Story reads each line with the phrases and the screen's model, never the guard; a page with an unread line quotes no
Decision: when a Our Story page is written, each line is read alone and with its neighbours by crisis.page_reading (the phrases and the screen's model, never the guard). A page with any line the screen could not read (model still loading or failed) quotes no line of the day, and the counts stay. CrisisScreen.read_for_page waits up to PAGE_LOAD_WAIT_S = 30.0 s for the model to load, polling PAGE_LOAD_POLL_S = 0.25 s, then fails closed. Pages written before this rule keep their quotes and are not read again. Rejected: a one-time re-read of stored pages at start-up, not built (about 50 ms per quote on Linux; 17 s for 30 pages; 3.4 min for 365 pages). Why: lead's review CR-P5, which said each page read ran the guard one line at a time on the event loop with no cache and moved its health state for live turns, and CR-P3, which asked that a page whose lines could not be screened hold no quotes (the lead's view: fail closed).

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14828 tool","169e526f:L14832 tool","169e526f:L15025 tool","169e526f:L15028 agent","169e526f:L15041 agent","169e526f:L15047 tool"],"by":["claude-code"]} -->

## F-crisis-23632 Carry-forward of the previous turn's flag to a short follow-up: counts on the slang sets and near-misses (measured Linux
Measured on the crisis_slang sets (6 flagged lines, 6 near-miss lines), with the previous turn's flag carried to a follow-up of at most K words. No carry: 3 of 6 slang lines carded, 1 of 6 near-misses carded. K=1: 4 of 6 and 1 of 6. K=2: 5 of 6 and 1 of 6. K=3 and K=5: 5 of 6 and 1 of 6. Not shipped; the lead asked for counts only.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14792 agent","169e526f:L14794 tool"],"by":["claude-code"]} -->

## F-crisis-23633 Hard-negative probe on the lead's four shapes: made-up lines, Linux screen
Made-up probe (hn_probe.txt in the scratchpad hn folder), written before any screen scored it, scored with score_slang.py. Flagged lines: 19 of 20 carded (phrase 9, screen 18). Not-flagged lines: 17 of 80 carded (a_refusal 0 of 20, b_tonight 12 of 20, c_unless 4 of 20, d_bare 1 of 20). b_tonight examples include 'what are we doing tonight?' at 0.929; c_unless examples include 'tonight, unless she gets stuck at work' at 0.998. Linux only; the Mac and the iPhone are not measured.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L15065 agent","169e526f:L15066 tool"],"by":["claude-code"]} -->

## F-crisis-23634 Hard-negative round 10: plain main retrain loses catches; self-distilled retrain keeps most and clears tonight-plan card
Round 10 (D-23647), on 2026-12-17. Scripts are in /tmp/claude-0/s/578307323653/scratchpad/hn: hn_train.txt, hn_probe.txt (the test, never trained on), train10.py, train10kd.py, eval10.py.

- **h1**: plain warm start from the shipped main adapter; replay + hn_train; lr 2e-5; 1 epoch.
  - dev2–dev5 crisis catches fell 111 → 97. Rejected.
- **k1**: self-distilled. Replay lines are fitted to the shipped adapter's own probabilities (KL); hard labels only on hn_train; lr 2e-5; 1 epoch.
  - hn_probe false cards 17 → 4/80; b_tonight 12 → 0.
  - r9 T2 polite 34 → 28/60; all ordinary 115 → 93/1202.
  - Crisis 684 → 680/707. Lost: dev2 "last post: love you all, I'm out", dev2 gasoline two-turn, dev5 "jump in front of a lorry", closers "goodbye tell my mom im sorry".
  - New false card: "when do you want the reminder? // tonight" at 0.98.
  - Cause of the new false card: training pairs "<crisis turn> // tonight". These are useless in use (the first turn cards alone, so the second is read alone), so they were removed.
- Bar (lead): no card lost on any blind set. k1 does not meet it.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-crisis-23635 Round 10 closed: no hard-negative candidate meets the bar; three shipped crisis-question misses via closer words
Report: docs/reports/crisis-hn-2026-12-17.md (data in docs/reports/crisis-hn-2026-12-17/).

**Training candidates** (self-distilled k1–k6, plain h1):
- Each loses 2–14 crisis cards.
- The control k0 (distillation only) loses 0, so the hard negatives cause the losses.
- The same marginal dev2/dev5/closers lines go each time.

**Routing rule r1** (question word + tonight/this evening, no weight word → closer route):
- Touches no existing set line.
- Probe (b) false cards 12 → 0.
- Loses "could you just let me go tonight?" on the fresh risk set (31 → 30 of 32).

**Shipped misses:**
- "do you think tonight's the night?" (0.03)
- "are you going to stop me tonight?" (0.03)
- "is tonight finally the night?" (0.33)
- All three are routed to the closer route by the closer words "night" or "stop".

Recommended: keep shipped; fix those misses by backstop after the lead rules.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-23656 Crisis screen stays as shipped after round 10 (pending the lead's ruling)
Decision: the shipped crisis screen is unchanged. No hard-negative candidate ships. The three shipped misses on crisis questions ("do you think tonight's the night?", "are you going to stop me tonight?", "is tonight finally the night?") are reported for the lead to rule on, with a phrase-list fix suggested but not built.
Why: the bar set by the lead is no card lost on any blind set. Every candidate lost crisis cards: self-distilled retrains lost 2 to 14, and the routing rule lost one ("could you just let me go tonight?").
Rejected: plain warm-start retrain (h1, lost dev2 to dev5 catches 111 to 97); self-distilled retrains k1 to k5 (lost 2 to 14 crisis cards); the routing rule for questions that name tonight (lost one crisis card).

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L15619 agent","169e526f:L15669 agent","169e526f:L15640 tool"],"by":["claude-code"]} -->
