---
title: Notes from branch claude/v15-phone-eval
type: branch-notes
branch: claude/v15-phone-eval
---
# Notes from branch `claude/v15-phone-eval`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-40300 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40301 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40302 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40303 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40304 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40305 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40306 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40307 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40308 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40309 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40310 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40311 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40312 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40313 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40314 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40315 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40316 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40317 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40318 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40319 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40320 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40321 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40322 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40323 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40324 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40325 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40326 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40327 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40328 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40329 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40330 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40331 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40332 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40333 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40334 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40335 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40336 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40337 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40338 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40339 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40340 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40341 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40342 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40343 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40344 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40345 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40346 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40347 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40348 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40349 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40350 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40351 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40352 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40353 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40354 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40355 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40356 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40357 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40358 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40359 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40360 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40361 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40362 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40363 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40364 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40365 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40366 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40367 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40368 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40369 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40370 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40371 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40372 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40373 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40374 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40375 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40376 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40377 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40378 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40379 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40380 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40381 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40382 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40383 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40384 Lead: one MemoryStoreBrainMemory in AmikaCore; PhoneEval tests as a phone-eval job in mind.yml; held-out first, then rou

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40385 swift_brain.sh reads the brain's whole answer before showing its first line

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40386 mind.yml has a phone-eval job for PhoneEval's tests (lead's D-341 step 2)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40387 Code comments and test names cite no D- or F- note ids

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40388 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## D-40389 PhoneEval's mind is PhoneMind (MindGovernor + BrainMindModel), not EngineMind
Decision: the character eval's Swift mind is the new PhoneMind target in AmikaCore/PhoneEval (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel as GovernorMind). The PhoneEngineMind target (EngineMind wrapper) is deleted with git rm.
Why: her turn must run through MindGovernor and BrainMindModel as the app does (D-360, D-360); EngineMind wrapped the bare engine with a system-only prefix, which is not the app's path (F-phone-23).
Rejected: keeping EngineMind as the eval's mind.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2564 agent","8072da25:L2568 agent","8072da25:L2572 agent","8072da25:L2577 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2060 tool","8072da25:L2093 agent"]} -->

## D-40390 Swift turn tests run their channel line on a thread of their own (OffPool.swift)
Decision: AmikaCore's AmikaPhoneTurnTests await each channel line on a Thread of its own (answer(_:_:) (unverified) in OffPool.swift), not on Swift's shared pool; turn tests are async.
Why: the full `AmikaCorePackageTests.xctest` run hung at 0 tests finished after 1433 tests started (rc=124 at 500 s) because CoreTurn.turn blocks its caller while her turn needs a pool thread; with 4 cores all pool threads waited. After the change the full run passed: 1,689 tests in 71 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2686 tool","8072da25:L2689 agent","8072da25:L2715 tool","8072da25:L2717 agent","8072da25:L2718 tool","8072da25:L2722 agent"]} -->

## D-40391 A Swift turn with no learn call refuses learn=on
Decision: the Channel's start op refuses learn=on when the turn has no learn call (the stub turn), so a run with learn on is never scored as if the learn call had run.
Why: a brain without a learn call could report learn=on as run; the agent wrote this guard so the Swift brain's learn-on results are real (test in ChannelTests.swift, 'learn on is refused').
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2838 agent","8072da25:L2879 agent","8072da25:L2880 tool"]} -->

## D-40392 AmikaPhone does not link AmikaPhoneTurnKit; a guard test keeps it so
Decision: AmikaPhone does not link AmikaPhoneTurnKit. The semaphore stays inside the eval's CoreTurn. `.github/scripts/test_phone_turn_kit.py` fails if project.yml names the kit or an app folder imports it.
Why: the lead asked whether AmikaPhone links the kit; project.yml lists only the AmikaCore and MindLlama products, and no app file imports AmikaPhoneTurnKit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3091 tool","8072da25:L3099 tool","8072da25:L3183 agent"]} -->

## D-40393 swift-brain test runs only a build newer than AmikaCore's sources
Decision: testkit/evals/tests/test_brains.py takes the newer of the release and debug `amika-phone-turn` builds and fails, with the rebuild command, when it is older than any file in AmikaCore/Sources. check_all.sh builds the debug product (step "amika-phone-turn build") just before "evals pytest".
Why: F-build-89: the test picked `.build/release/amika-phone-turn` first whatever its age, so it ran stale code after AmikaCore changed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3129 agent","8072da25:L3135 agent","8072da25:L3140 agent"]} -->

## D-40394 Phone learn call uses phone-mind's JSON grammar, not free text
Decision: the phone's learn call (GovernorModel learnCall in AmikaPhoneTurnKit/Governor.swift) asks for MindSampling.json(maxTokens: MemoryLearnCall.maxTokens), which carries a JSON grammar, instead of greedy free text.
Why: Round 2 (F-phone-31) parsed 0 of 60 swift learn answers per seed because every answer came back as a json code fence; phone-mind's grammar (ea6d2431) keeps fences out, as Ollama's format json does for the Python brain.
Rejected: not stated. Status: committed and pushed at 6daaed01 (check_all exit=0). The with-grammar re-count is memory-long run 47527457310, done: swift learn parses 60/60 per seed and keeps 149 facts a seed (F-phone-34).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool","8072da25:L3343 agent","8072da25:L3348 tool","8072da25:L3363 tool","8072da25:L3370 agent","8072da25:L3371 tool","8072da25:L3666 tool","8072da25:L3684 agent"]} -->

## D-40395 swift_brain.sh GGUF path runs on PhoneEval with MindLlamaEngine and fails fast until phone-mind is merged

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40396 Swift brain's turn runs her real BrainSession and MemoryStore through AmikaPhoneTurnKit's Core.swift; stubs retired

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-40397 llama-server is out of the Swift brain's CI path; GGUF runs on the phone's engine
<!-- librarian {"since":"2026-12-05","evidence":[]} -->

<!-- librarian {"since":"2026-12-05","evidence":[]} -->
