---
title: Notes from branch claude/v15-her-skills
type: branch-notes
branch: claude/v15-her-skills
---
# Notes from branch `claude/v15-her-skills`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-22000 Multi-step held-out set sealed before any tuning
Decision: the multi-step held-out set (cases_multistep_heldout.jsonl: 40 tasks + 15 talk lines, sha256 047019513e178474d86564b81aa351ec61b99fa762dae7199dca82402a48b8f1) is recorded in SEAL and scored once, at the end. Pushed in 69907b0.
Why: the commit says it was sealed 'before any tuning on the multi-step set; scored once', the same practice as cases_heldout.jsonl.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L498 agent","7874e387:L504 tool","7874e387:L509 agent","7874e387:L515 agent"],"by":["claude-code"]} -->

## D-22001 Apple's on-device planner is a probe in compile.yml core-mac, not a scored run
Decision: Apple's on-device model is not scored in this container. A probe step in compile.yml core-mac (continue-on-error, gates nothing) prints `APPLE-PLAN not measured: <reason>` when Apple Intelligence is absent, else runs tools/skills_bench/apple_plan.swift on evals/real_tasks/apple_inputs_multistep.json. The probe is not committed yet.
Why: the Linux container has no Foundation Models, and core-mac is macos-15; GitHub's macOS VMs report deviceNotEligible (F-phone-03).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L345 agent","7874e387:L388 agent","7874e387:L560 agent"],"by":["claude-code"]} -->

## D-22002 Planner guards in the bench scorer (plan_score.py)
Decision: plan_score.py applies guards to the model's plan: a buy or book ask goes only through the deed gate (amika-brain deed_care.gate); a Home thing must exist; a calendar move needs an event on their calendar, else nothing happens; the model's own follow-up questions are not acted on.
Why: talk taken on the bench dev set fell to 0/102 with the v3 run (L687: 'Guards ... brought talk taken to 0/102 on the bench dev set'). The calendar guard was added because 'a move whose event isn't on the calendar must do nothing' (L693).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L661 agent","7874e387:L670 agent","7874e387:L687 agent","7874e387:L693 agent","7874e387:L694 agent"],"by":["claude-code"]} -->

## D-22003 Planner request check uses REQUEST_PROMPT_V4
Decision: run_plan.py's request check uses REQUEST_PROMPT_V4 (tool-mind's v3 is not used).
Why: the comment in run_plan.py says tool-mind's v3 named only the bench's skills and read most asks as requests; v4 was tuned on the multi-step and bench dev sets. Effect on the bench dev set: model alone 208/309 to 224/309 right tool, talk taken 0/102 to 1/102.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L522 agent","7874e387:L526 tool","7874e387:L671 tool","7874e387:L753 tool"],"by":["claude-code"]} -->

## F-build-22000 Swift 6.2.4 fetched into a fresh container without a refusal
In this container /opt/swift did not exist and `swift` was not on PATH (`/bin/bash: line 1: swift: command not found`). Fetched swift-6.2.4-RELEASE-ubuntu24.04.tar.gz and its .sig from download.swift.org, imported keys from https://www.swift.org/keys/all-keys.asc, gpg said 'Good signature', then extracted with tar xzf ... -C /opt/swift --strip-components=1 (unverified). `/opt/swift/usr/bin/swift --version` printed Swift version 6.2.4. The extraction ran without the auto-mode refusal recorded in F-build-114. run_swift.sh on cases_dev and cases_heldout took 8m35s.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L100 agent","7874e387:L101 tool","7874e387:L121 agent","7874e387:L122 tool","7874e387:L125 agent","7874e387:L126 tool","7874e387:L130 agent","7874e387:L310 tool"],"by":["claude-code"]} -->

## F-hands-22000 Multi-step planner numbers for her-skills step 1 (Linux CPU)
Multi-step dev set (cases_multistep.jsonl, 60 tasks + 20 talk lines), scored by plan_score.py. The rules alone get 7/60 all right. Qwen3-4B-Q4_K_M planning alone, with request prompt v3 and threshold 0.0 / request 0.5: 39/60 (65%), talk taken 1/20. After request prompt v4 and the guards: 44/60 (73%), talk taken 2/20. Gemma 3 4B it Q4_K_M, model alone: 26/60 (43%), talk taken 11/20. Granite 4.0 1B (tool-mind's shortlist router): 5/60 (8%). Bench dev set (439 cases), Qwen3-4B with v4: model alone 224/309 right tool (72%), talk taken 1/102; rules_model 291/309 (94%), talk taken 1/102. With v3 the model alone was 208/309 and talk taken 0/102. Qwen3-4B on Linux CPU, 4 threads: median 5.94 s, p90 9.09 s a turn; peak RSS 13.1 to 13.5 GB of 15 GB; the 439-case run took 3436 s. The scorer changed during the session, so compare numbers only within one run.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L480 tool","7874e387:L624 tool","7874e387:L639","7874e387:L670 agent","7874e387:L671 tool","7874e387:L714 agent","7874e387:L753 tool","7874e387:L767 tool","7874e387:L811 tool","7874e387:L546 tool"],"by":["claude-code"]} -->

## F-tools-22000 run_plan.py needs the bridge's Python requirements (httpx)
Running run_plan.py with the system `python3` fails: `ModuleNotFoundError: No module named 'httpx'` from amika-watch-bridge/bridge/crisis.py (run_router.py imports it). What worked: a venv in the scratchpad, pip install -r amika-watch-bridge/requirements.txt (unverified) plus pytest, then running everything with that venv's python.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L282 tool","7874e387:L288 agent","7874e387:L289 tool"],"by":["claude-code"]} -->

## F-tools-22001 llama.cpp b13004 built directly with cmake in the background, no refusal
llama.cpp b13004 was built here by hand: `git clone -q --depth 1 --branch b13004 https://github.com/ggml-org/llama.cpp src` (commit a105b192467c08611c1a00aec4f322bb947275ee), then `cmake -B build -DGGML_NATIVE=ON -DLLAMA_CURL=OFF -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF` and `cmake --build build -j2 --target llama-server`, run in the background. llama-server appeared in build/bin. The auto-mode refusal in F-tools-1909 was for tools/mind/build_llama_linux.sh and llama-cpp-python, not this build. The GGUFs came by curl from huggingface.co resolve URLs at pinned commit hashes.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L142 agent","7874e387:L153 agent","7874e387:L247 tool","7874e387:L275 tool","7874e387:L468 agent"],"by":["claude-code"]} -->

## F-tools-22002 send_message to the lead is refused from the her-skills worker (elevated_session_untrusted_device)
claude-code-remote send_message from the her-skills worker session to the lead (session_01E2FzvjPCNsxtP78UEcVy68's lead, session_01E2Fzvjg9MPV57DYBrUApSA) fails as non-retryable: elevated_session_untrusted_device (as F-tools-2701). Step reports go in the commit subject, evals/real_tasks/HER_SKILLS.md and the session's final message instead.
Why: Seen 2026-12-21 in session_01E2FzvixSM8yffumhxLnEvA when sending step 1's report

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-24 known_failure"],"by":["agent"]} -->

## D-22004 Her-skills held-out sets are scored once and not used to tune
Decision: the sealed held-out multi-step set (cases_multistep_heldout.jsonl) was scored once for the rules and Qwen3-4B, with no change to the scorer or planner after the result; the held-out bench row was read after the run and kept as is.
Why: the set is sealed before tuning (SEAL sha256 recorded, and the agent's own test pins it), so a second look would spend it. Rejected: tuning the planner on the misses shown in the held-out report.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L888 agent","7874e387:L897 agent","7874e387:L1033 agent"],"by":["claude-code"]} -->

## D-22005 Gate run held until the Qwen held-out run had memory room
Decision: the check_all.sh gate was stopped while the Qwen bench held-out run was using memory, and restarted after it had room.
Why: `free -g` showed 12 GB used of 15 GB with 0 swap, and the gate's pytest run slowed the bench. The gate then ran again from a clean start once PyYAML was installed.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1134 tool","7874e387:L1139 agent","7874e387:L1106 agent"],"by":["claude-code"]} -->

## F-hands-22001 Her-skills multi-step held-out set: rules and Qwen3-4B results, dev vs held-out
On the multi-step set (cases_multistep.jsonl, 60 tasks + 20 talk lines, dev): the rules scored 10/60 all right (talk taken 0/14); Qwen3-4B (model way, threshold 0.0, request 0.5) scored 42/60 (70%) all right, talk taken 1/20. On the held-out multistep set (40 tasks + 15 talk lines, scored once): the rules 5/40 all right, talk taken 0/15; Qwen3-4B 16/40 (40%) all right, talk taken 1/15. Made-up lines only, Linux CPU, not phone-measured.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L959 agent","7874e387:L963 tool","7874e387:L1029 tool","7874e387:L933 agent"],"by":["claude-code"]} -->

## F-hands-22002 score.py --set heldout needs run_python.py output for the held-out cases
`python3 score.py --set heldout` failed with `KeyError: 'e-002'` (score.py line 330, `p = py[c["id"]][-1]`) until python output for the held-out cases existed. Running `run_python.py cases_dev.jsonl cases_heldout.jsonl` wrote out/python.json (728 cases) and the score ran.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L933 agent","7874e387:L945 agent"],"by":["claude-code"]} -->

## F-tools-22003 check_all.sh lint_plists needs PyYAML in the system python3
Gate run failed at lint_plists with `ModuleNotFoundError: No module named 'yaml'` (lint_plists.py line 46, import yaml). Fix: `python3 -m pip install -q --break-system-packages pyyaml`. The Bridge venv (amika-watch-bridge/.venv) was already complete, so only the system python3 needed it.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1072 tool","7874e387:L1102 agent","7874e387:L1103 tool"],"by":["claude-code"]} -->

## F-tools-22004 Qwen3-4B bench run on this 15 GB Linux box uses about 13.5 GB RSS; parallel jobs slow it
run_plan.py with Qwen3-4B-Q4_K_M.gguf peaked at 13502 MB RSS (llama-server at 78.7% of RAM). A pytest run alongside it left 3 GB available, and the bench slowed to about 20 s per case. Run one heavy model job at a time on this box.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1130 tool","7874e387:L1134 tool","7874e387:L1166 tool"],"by":["claude-code"]} -->

## D-22006 Her hands brain: Qwen3-4B Q4_K_M planner after the rules (multi_model), chosen on dev, held-out scored once
Chosen: Qwen3-4B Q4_K_M (Apache-2.0, free, R-001), no-think, planner v1 (up to 4 grammar-gated calls) + request check v3 (>=0.5), the rules first and the model's plan only when it has 2+ skills, more than the rules and all of theirs (multi_model), with guards (deed gate buy/post, known home thing, known calendar event, no model follow-ups). Bench held-out 159/202 (79%) vs rules 125/202 and Granite 1B shortlist 135/202; talk 0/68 (D-459 holds); multi-step held-out 16/40 vs rules 5/40, talk 1/15 (dev 39/60: held-out drops). Rejected: Granite 1B shortlist (one call a turn, 14/60 multi-step dev); gemma-3-4b (11/20 talk lines taken on multi-step dev); request v4 (1/102 talk on dev). Not measured: Apple Foundation Models (deviceNotEligible on GitHub Macs; core-mac probe tools/skills_bench/apple_plan.swift), phone speed and memory (about 3.0 GiB loaded on llama.cpp). Step 2 must make home lock/unlock and calendar cancel ask-first: those are held-out's 3 wrong acts.
Why: her-skills step 1 (docs/briefs/her-skills.md): numbers in evals/real_tasks/HER_SKILLS.md

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-merge-22000 A sha from a branch fetch may be missing; fetch all remotes before merging a lead sha
`git fetch -q origin claude/v15-batch52` did not bring the lead's sha 26b92e056; `git merge --no-edit 26b92e056` failed with `fatal: Not a valid object name 26b92e056`. `git branch -r --contains 26b92e056` showed it on origin/claude/v15-batch58 and origin/claude/v15-crash-proof. After `git fetch -q origin` (all branches), `git merge --no-edit 26b92e056` merged cleanly.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1226 agent","7874e387:L1229 tool","7874e387:L1234 agent","7874e387:L1235 tool","7874e387:L1245 tool"],"by":["claude-code"]} -->

## D-22007 Lead's ruling for her-skills steps 2-5: swift-sdk allowed pinned; AnyLanguageModel only if it removes code and passes th
modelcontextprotocol/swift-sdk (MIT to Apache-2.0) may be a pinned SwiftPM dependency for step 3's MCP client. huggingface AnyLanguageModel (Apache-2.0) only if it removes code otherwise written and passes the crisis gate on every tool call; else take only the delegate-gate idea. Either way: exact pinned version, licence in docs/THIRD_PARTY.md, .ipa under 200 MB (check_ipa), no network call the person did not turn on. Steal-sweep ideas to fit after step 1, smallest first, each gated (R-28900), crisis first on every tool call (R-022): SKILL.md folder format with gated imports (#15), interactive App Intents snippets for approval (#23), python-apple-fm-sdk to score Apple's model (#13), Mac apps as MCP server with read/change/send ladder (#16), skill wording trained on the bench later (#14). Source list: docs/research/STEAL_2026-12-21.md on claude/v15-steal-sweep. The lead says the final message is the report (send_message from this session is refused).
Why: Lead's cross-session message to her-skills, 2026-12-21 05:42 UTC (R-017 leaves dependencies to the lead)

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-22008 Lock, unlock and calendar cancel are ask-first in the skill registry
Decision: the registry's lock and unlock skills (home) always ask first and are never done from the Watch; the calendar cancel skill is ask-first. Why: the held-out set's three wrong actions were on "can't do" asks, and those two skills plus calendar cancel cover them.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1472 agent","7874e387:L1768 agent"],"by":["claude-code"]} -->

## D-22009 Plan runner runs the phrase crisis screen itself before any step
Decision: SkillPlan's runner reads the user's words with the phrase screen (and the turn before) itself before any step, and also honours the caller's flag. Why: so the crisis check cannot be skipped by a caller (the worker's stated reason, L1604).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1604 agent","7874e387:L1605 agent","7874e387:L1768 agent"],"by":["claude-code"]} -->

## D-22010 Model's plan is taken over the rules' only when it adds to them
Decision: PlanChoice.take uses the model's plan only when it does two or more things and covers every step the rules did; otherwise the rules' plan is used. Why: the bench's `more()` rule that was scored, kept so the model only adds to the rules (L1768).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1581 agent","7874e387:L1768 agent"],"by":["claude-code"]} -->

## F-build-22001 Swift test helper closure must be @Sendable to avoid a data-race error
Tried: in AmikaCore/Tests/AmikaCoreTests/SkillRegistryTests.swift a `let wired: (@Sendable (String, String) async -> CareNotice?)? = verdict.map { answer in { _, _ in answer } }` failed `swift build --build-tests` with `error: converting non-Sendable function value to '@Sendable (String, String) async -> CareNotice?' may introduce data races`. Worked: declare `var wired` and assign `wired = { @Sendable _, _ in answer }` inside `if let answer = verdict`. The build then passed.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1645 tool","7874e387:L1650 agent"],"by":["claude-code"]} -->

## F-build-22002 Editing a test file during swift build --build-tests stops the build
Tried: a Python edit to AmikaCore/Tests/AmikaCoreTests/SkillRegistryTests.swift while `swift build --build-tests` was running in the background. The build stopped with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/SkillRegistryTests.swift' was modified during the build`. Worked: rerun `swift test` after the edits finished; the filtered run then passed (17 tests in 4 suites).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1704 tool","7874e387:L1714 agent"],"by":["claude-code"]} -->

## F-hands-22003 Qwen3-4B hands-brain numbers on Linux CPU (step 1)
Qwen3-4B Q4_K_M planning after the rules (llama.cpp b13004, Linux CPU, not on a phone): bench held-out right tool on 159 of 202 requests against the rules alone at 125 of 202; no ordinary talk taken as an order on 0 of 68; multi-step held-out 16 of 40 tasks fully right against 5 of 40 for the rules, with 1 of 15 talk lines taken as an order. Granite 1B and Gemma-3-4B lost on the dev sets. Apple's on-device model, and speed and memory on a phone, are not measured.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1472 agent","7874e387:L1456 agent"],"by":["claude-code"]} -->

## R-22000 Keep the hands planner model-agnostic behind one interface
Lead's words, relayed to the her-skills worker: "Keep your planner model-agnostic (the model behind one interface), so swapping to the shared model is a config line." Put the bench how-to at the top of evals/real_tasks/HER_SKILLS.md so mind-up can score its candidate.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1404 tool"],"by":["claude-code"]} -->

## F-ci-22000 Apple on-device planner probe prints 'not measured' on core-mac (macOS 15.8.3)
Compile 50743887673 on claude/v15-her-skills (step 1) ran the Apple model probe on the core-mac job. The runner's ProductVersion is 15.8.3, so the probe printed `APPLE-PLAN not measured: this OS is older than macOS 26`. The Apple planner cannot be measured on core-mac; it needs a macOS 26 runner. Recorded in evals/real_tasks/HER_SKILLS.md.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1786 tool","7874e387:L1790 agent","7874e387:L1791 agent"],"by":["claude-code"]} -->

## F-tests-22000 Her-skills SkillPlanTests 5-second verdict wait fails under full-gate load
In AmikaCore/Tests/AmikaCoreTests/SkillRegistryTests.swift the crisis-verdict helper waited `within: 5`. In the full gate (about 4,422 tests running at once) the verdict arrived late, so the plan failed closed: 'Expectation failed: await runPlan([compose], verdict: .some(care), hands: flaggedHands) == [.held(nil)]' and askFirstStopsAtHerReadBackAndRunsOnlyOnTheirYes returned held. Gate exit 1 on 'Test run with 4422 tests in 784 suites failed after 420.806 seconds with 3 issues'. Fixed by raising the bound to 600 s per R-97200 in 7d3a29845; the gate then passed with exit 0.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L1799 tool","7874e387:L1809 tool","7874e387:L1814 agent","7874e387:L1836 tool","7874e387:L1847 tool"],"by":["claude-code"]} -->

## D-22011 What I did log keeps nothing of a flagged turn
her-skills step 2 part 2: DidLog (AmikaCore/Sources/AmikaCore/DidLog.swift) files every act of the phone's hands per registry skill: done / failed / asked / refused, source, turn, a booking's short name. A flagged turn files nothing; a late flag removes its turn's entries (forget(turn:)) rather than marking them taken back; a SkillPlan step held by the crisis rules files nothing. Details that look like secrets are dropped (DidLog.clean). Private file PrivateFiles.did, out of backups, removed by Delete All; kept 30 days / 500 entries. Rejected: 'held' and 'taken back' results, which would show a crisis turn in Settings > What I did.
Why: A log anyone holding the phone can open must not reveal a crisis turn (R-022, D-009).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-build-22003 Phone-side Swift cannot be compiled on Linux; only the Mac Compile checks it
Edits to AmikaPhone/Services/PhoneHands.swift and AmikaPhone/Views/SoulViews.swift cannot be compiled on this Linux box. The AmikaCore package builds and its tests run here (`swift test` after `export PATH=/opt/swift/usr/bin:$PATH`), and the phone files are checked only by the Mac Compile.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2105 agent"],"by":["claude-code"]} -->

## D-22012 On a flagged turn no skill step runs, not even a read
Decision: on a flagged turn no step of a her-skills plan runs, reads included. A read may send their words off the phone (Maps, Wikipedia, their Mac) or read what is theirs (contacts, Health), and her reply on that turn is only the care line (D-27801, D-27802, in the SkillPlan.swift header).
Why: the lead's review-65 MUST 1 and 2 (cross-session message, review-65 of c51c09e73). The earlier rule held only steps that were acts, so a read could still run on a flagged turn; the control test showed a home read ran and the plan went on.
Rejected: holding only acts (removed in SkillPlan.gate).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2321 agent","7874e387:L2371 agent","7874e387:L2376 tool","7874e387:L2380 agent","7874e387:L2411 agent","7874e387:L2422 tool","7874e387:L2426 tool"],"by":["claude-code"]} -->

## D-22013 place_remind waits for the model's verdict
Decision: the `place_remind` skill has `waits: true` in SkillRegistry, so a late crisis flag holds it until the model's verdict (LateFlag.waitsForVerdict), like Maps lookups and messages.
Why: Maps finds the place first, so the step sends their words off the phone (code comment in SkillRegistry). The test aSkillWaitsForTheVerdictExactlyWhenTheRulesActionsDo failed at SkillRegistryTests.swift:127 after the lead merge because this was missing ("↳ place_remind").

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2389 agent","7874e387:L2555 tool","7874e387:L2560 agent","7874e387:L2580 tool"],"by":["claude-code"]} -->

## F-build-22004 live3d springcheck builds only some AmikaCore files
`tools/live3d/springcheck` (run by check_all.sh as step "live3d springcheck") compiles only some of AmikaCore's source files. A reference in `PrivateFiles.swift` to `DidLog.fileName` failed the full gate with `error: cannot find 'DidLog' in scope` (gate exit 1, Swift tests themselves passed 4431). Fix: the log's file name is the literal `what-i-did.json` in PrivateFiles, with a test that it equals DidLog.fileName. Springcheck then passed 19 tests and the rerun gate exited 0. Do not reference types from files springcheck does not build.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2173 tool","7874e387:L2177 tool","7874e387:L2182 agent","7874e387:L2184 tool","7874e387:L2215 tool"],"by":["claude-code"]} -->

## F-build-22005 Restored source files after a merge can run stale code in swift test
After a git merge or checkout, restored source files can keep older timestamps, so `swift test` ran stale code and a guard-removal check looked wrong. Fix: `touch` the restored source files (for example AmikaCore/Sources/AmikaCore/SkillPlan.swift and SkillRegistry.swift), then rerun the filtered tests; with fresh timestamps each guard test failed on its own and the 57 tests passed on a clean build.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2549 tool","7874e387:L2571 agent","7874e387:L2577 agent","7874e387:L2580 tool"],"by":["claude-code"]} -->

## F-tests-22001 SwiftUI Form switches in UI tests: tap the inner switch; the keyboard hides Settings
In AmikaPhoneUITests, a Form row's switch flips only when its inner switch is tapped (`toggle.switches.firstMatch`), not its label (ListeningUITests pattern). After a Chat send the keyboard hides the tab bar, so `settings.did` could not be tapped ("Failed to tap \"settings.did\" Button: No matches found"). Fix that worked: terminate and relaunch the app (the log is a file, so it survives), then open Settings. A switch found after scrolling down must be searched for in list order, or the test must scroll back up; otherwise Failed to get matching snapshot ... "skills.weather" IN identifiers (unverified) (Compile 50895742335).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L2676 tool","7874e387:L2680 agent","7874e387:L2685 tool","7874e387:L2690 agent","7874e387:L2707 agent"],"by":["claude-code"]} -->

## F-ci-22001 phone-memory's `MemoryStore parity and speed, release` step ends by its 25-minute timeout, not by a test assertion
The step in .github/workflows/ci.yml (unverified) (lines 711-717, timeout-minutes 25) runs `swift test -c release --filter "MemoryStoreTests|MemoryParity"`. On CI run 50912286850 (claude/v15-her-skills at dbae30d) it started 22:17:00Z and was killed at 22:42:00Z with `The action 'MemoryStore parity and speed, release' has timed out after 25 minutes.` Step durations on other runs: successes took 1078 to 1446 s (e.g. run 50809852398 on be1084391 took 1436 s; run 50803164988 took 1078 s); failures hit the 1500 s limit (e.g. run 50833785594 on be1084391, the same sha that passed earlier). So the step sits near its limit; it is a timing problem, not a failed assertion. Not measured: whether her-skills' changes add time to it.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L2831 agent","7874e387:L2834 tool","7874e387:L2839 tool","7874e387:L2820 tool"],"by":["claude-code"]} -->

## F-tests-22002 Her-skills new UI tests hit the known SwiftUI Form switch and keyboard failures (F-tests-22001) again
Compile run 50895742335 failed in the apple job: the weather switch could not be found after scrolling past it, and the keyboard hid the Settings tab bar. This is the same failure F-tests-22001 records. The tests were fixed before dbae30dfa, which is green on Compile 50912286843.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L2793 agent"],"by":["claude-code"]} -->

## F-build-22006 AmikaCore swift test link error after a MindGovernor change: stale test object
After the lead changed `MindPolicy.init` in `Sources/AmikaCore/MindGovernor.swift` (adds `cores`), `swift test` in AmikaCore failed at link time: `undefined reference to '$s9AmikaCore10MindPolicyV17idleUnloadSeconds7threads10hotThreads12gpuAvailable010resignWaitG0ACSd_S2iSbSdtcfC'` (from Tests/AmikaPhoneTurnTests/GovernorTests.swift:32). Cause: a test object in AmikaCore/.build/x86_64-unknown-linux-gnu/debug was older than the source edit. What worked: clear AmikaCore/.build/x86_64-unknown-linux-gnu/debug, then rerun the full gate (4747 Swift tests passed, 1 known issue). Same family as F-build-71.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L2900 tool","7874e387:L2906 agent","7874e387:L2907 tool","7874e387:L2917 agent","7874e387:L2935 tool"],"by":["claude-code"]} -->

## F-ci-22002 pip-audit fails the gate on Pillow CVE-2026-137940 (no fixed release); known, hits every branch
`pip-audit` fails the full gate on Pillow 13.0.0, `CVE-2026-137940` (no fixed release). It hits every branch. Report it as `exit 1 on pip-audit (CVE-2026-137940, known)` and do not change the check (lead's instruction). The fix (a reasoned ignore list plus a guard test, RT-12) is on `claude/v15-audit-pillow` at 36b14ccb2 and lands on the lead after its gate. Her-skills review-65 was pushed on this basis at 9902e7de6: 4747 Swift tests pass, 1 known issue.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L2878 tool","7874e387:L2935 tool","7874e387:L2955 agent"],"by":["claude-code"]} -->

## D-22014 A plan's step asks first unless it is a pure read; a model's plan always asks; a yes is a digest
In SkillPlan, a model-proposed plan (HandsPlan.proposer == .model) is read back whole, reads included, and runs only on a yes to exactly that plan. A rules' plan asks for every step but a pure read, whatever its AGENT.md switch: acts, and reads that send words off the phone (places, facts, mac). Approval is SkillApproval, a SHA-256 of skill plus arguments, used once. Not in the app yet; the rules' own turns are unchanged. When wiring: resolve 'which: 1' to the booking before asking. When merging her-messages, PrivateFiles.all keeps both herMessages and did.
Why: the lead's inject-redteam findings 1-3 (cross-session message, 2026-12-22): 'alarm 3am' on 'read me my new mail' ran una

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-ci-22003 pip-audit ignore for CVE-2026-137940 is on the lead (RT-12)
Lead commit 36b14ccb2 (RT-12) ignores CVE-2026-137940 (Pillow ImageMath, unreachable) in pip-audit with a guard test; 8d784bf42 makes one script read the ignore list for both the gate and CI. Her-skills gets it by merging the lead at 5ffe331cd. Before that merge, the gate on claude/v15-her-skills exited 1 only on this CVE (9902e7de6).

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L2967 tool","7874e387:L2997 tool"],"by":["claude-code"]} -->

## F-hands-22004 Watch refusal of lock/unlock missed capitalised words
Before the red-team fix, "UNLOCK" in capitals got past the rule that locks are never worked from the Watch. The registry check now matches lock and unlock in any letter case. Found while fixing the red-team holes on the plan gate.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L3094 agent"],"by":["claude-code"]} -->

## F-merge-22001 Merging the lead aborts while memory/.records.jsonl has uncommitted changes
`git merge origin/claude/epic-brown-wgr4lg --no-commit` on claude/v15-her-skills failed with "Please commit your changes or stash them before you merge. Aborting. Merge with strategy ort failed." because memory/.records.jsonl had changes. What worked: `git add memory` and commit it, then run the merge again. The only conflict was docs/compile/REQUEST.md, resolved by keeping both sides.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L3022 agent","7874e387:L3028 tool","7874e387:L3031 agent"],"by":["claude-code"]} -->

## D-22015 Her-skills Compile 50967370934 cancelled and held until the lead says to request again
Decision: cancel Compile 50967370934 on `ac229fba3` and do not request another until the lead says so; the inject-redteam fixes wait without a green Compile.
Why: the lead's message: "her-skills isn't wired into the app yet, so please cancel your Compile 50967370934 and hold"; the release fixes need the macOS runners first (R-27801). Cancel run returned completed/cancelled.

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L3175 tool","7874e387:L3180 agent","7874e387:L3195 tool","7874e387:L3203 tool"],"by":["claude-code"]} -->

## F-tests-22003 Before/after probe of hostile inputs: run on an old-sha worktree with a temporary test file
Tried: to compare old and new behaviour, git worktree add --detach <scratch>/old 815ac914d (unverified), a temporary AmikaCore/Tests/AmikaCoreTests/HostileProbeTests.swift run with swift test --filter HostileProbe (unverified), then the file removed and `git worktree remove --force` run.
Worked: each probe printed one PROBE line with what ran and the reply, on both the old worktree and the new code, with no change to the branch left behind (git status clean after).

<!-- librarian {"since":"2026-12-22","evidence":["7874e387:L3180 agent","7874e387:L3195 tool","7874e387:L3201 agent"],"by":["claude-code"]} -->

## F-build-22007 Swift on this Linux PC is at /opt/swift/usr/bin
Swift is not on the default PATH here. Run `export PATH=/opt/swift/usr/bin:$PATH` before `swift build` or `swift test` in AmikaCore/, and before run_swift.sh (it sets SWIFT=/opt/swift/usr/bin). Without it, the shell reports `swift: command not found` (see F-tools-55).

<!-- librarian {"since":"2026-12-23","evidence":["7874e387:L3503 agent","7874e387:L3545 agent","7874e387:L3553 agent"],"by":["claude-code"]} -->

## F-hands-22005 Phone-alone asks: 29 of 40 on the old code, 40 of 40 after one fix (not a clean held-out number)
The 40 sealed phone-alone asks (evals/phone_alone/asks_40.jsonl, SEAL sha256 0bfb41a8b88d44c9b54d84e6e00f07f90de2abbc5b0d6ceba2ebe0343249a6f0) were scored on old code (fe5f4175b): 29 of 40. The new grammar scored 39 of 40 on its first scored run; the miss 'push my alarm back to 7:30' was fixed in HandsChange.swift (optional back/forward/up/out before to/for/until/till) and the set was rescored: 40 of 40. The set was scored and tuned on once, so 40 of 40 is not a clean held-out number. IntentDevGauge: hands requests 123 (right family 38, wrong 3, nobody 82, unchanged); mac requests 142 (right family 57, wrong family 16 -> 11, nobody 69 -> 74); talk taken 5 of 141, all by MacNeed.of.

<!-- librarian {"since":"2026-12-23","evidence":["7874e387:L3546 tool","7874e387:L3552 agent","7874e387:L3559 tool","7874e387:L3560 tool"],"by":["claude-code"]} -->

## F-tests-22004 Guard check by breaking each guard once: every guard tested fails a test when removed
To check the phone-alone guards bite, each one was broken in turn with a scripted edit to the Swift source (act without the read-back, care episode not held, date guessed, passed time still changes, no wait for the verdict, calendar.add off ignored, App Intent leaves it waiting, contact name kept in history, contacts not gated, any answer is a yes). Each break made at least one test fail (exit 1). The title-reads-like-orders guard had no failing test until one was added; it then failed when that guard was removed from HandsCalendarChange.swift and passed when restored.

<!-- librarian {"since":"2026-12-23","evidence":["7874e387:L3586 tool","7874e387:L3591 agent","7874e387:L3602 agent","7874e387:L3604 tool"],"by":["claude-code"]} -->

## D-22016 Phone alone: she moves or cancels one calendar event, tells a contact's number, and says what she did, asked in words
HandsCalendarChange, HandsContacts and HandsDidToday, through Hands.intent. An event is read back and changed only on a whole yes on the next turn; one event, never a series; only while still exactly as read; never one with other people on it (saving it would write to them); never in a care episode. A number is said and never filed. 'What did you do today' without 'for me' stays talk. 40 sealed made-up asks (evals/phone_alone): 29 before, 39 on the first scored run, 40 after one fix. The iPhone code (EventKit, Contacts) is not compiled or run yet.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-merge-22002 docs/compile/REQUEST.md conflicts when merging a batch branch into a worker branch
Merging origin/claude/v15-batch69 into claude/v15-her-skills conflicted in docs/compile/REQUEST.md (both sides appended dated lines at the same place, `UU` in git status). Resolved by deleting only the three marker lines (`<<<<<<< HEAD`, `=======`, `>>>>>>> origin/claude/v15-batch69`) with sed and keeping both sides' lines. Check with grep for markers before committing.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L3777 tool","7874e387:L3790 agent"],"by":["claude-code"]} -->

## F-tests-22005 CoreTests.theSixFormsAreTakenOutOnHerPath breaks when a calendar move goes to her hands
`theSixFormsAreTakenOutOnHerPath` (AmikaCore/Tests/AmikaPhoneTurnTests/CoreTests.swift) expected her mind to answer 'move lunch with Bao on my calendar to friday'. After the phone-alone change that ask goes to HandsCalendarChange, and the test failed with `Expectation failed: (!mind.seen.isEmpty && !words.isEmpty → false) && (!words.lowercased().contains(gone.lowercased()) → <not evaluated>)` at CoreTests.swift:210:17. Fixed by using an ask she still cannot do (inviting someone) and checking that the move changes nothing and never says Done. `swift test --filter 'theSixForms|PhoneAlone'` then passed (24 tests in 5 suites). When a hands change alters what a test's ask does, update the test's ask, not the behaviour.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L3639 agent","7874e387:L3645 tool","7874e387:L3654 agent","7874e387:L3659 tool"],"by":["claude-code"]} -->

## F-tools-22005 A background gate's exit status can read 0 when the gate itself exited 1
A background run of `.github/scripts/check_all.sh` produced a notification saying exit code 0, while the gate's own output ended `gate exit 1` with `✘ Test run with 5779 tests in 920 suites failed after 537.491 seconds with 2 issues (including 1 known issue)`. The notification reflects the wrapper, not the gate. Read the gate's own gate exit N (unverified) line from its log before saying a gate passed; run it as .github/scripts/check_all.sh > LOG 2>&1; r=$?; echo "gate exit $r"; exit $r (unverified).

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L3635 tool","7874e387:L3638 agent","7874e387:L3685 tool"],"by":["claude-code"]} -->

## D-22017 Her hands are proven on the phone by the system's own store, never by her ledger (HandsCheck)
Each of 12 abilities does a made-up item, reads it back from AlarmKit, the pending notifications, EventKit, CLMonitor, MapKit, Contacts or the message sheet, and takes it back; a row is done, blocked (names each permission or switch) or failed (what the system answered). It runs in the checkup and by Test Her Hands, and never prompts: never asked counts as blocked. 'What can you do?' answers from the same table. release_device.py and storm_screens.py read the rows: BLOCKED is no failure, a failed hand is. Tests that wait on another task sleep between polls, never spin on Task.yield. Not measured on a real iPhone; whether her AlarmKit alarms show in Apple's Clock app is not known.
Why: The person could not find an alarm she said she booked, and nobody could tell from here which abilities work on that pho

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-22018 iPhone UI tests packed into nine shards, not eight
Decision: the iPhone UI test shards go from eight to nine in .github/scripts/phone_shards.py and .github/workflows/ci.yml, one more Mac per full CI run.
Why: the new HandsProofUITests pushed the packed shards past the 80-minute bound; eight would plan 81 minutes. The agent said: "Nine shards it is, as earlier merges that crossed the 80-minute bound did."
Rejected: not stated.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4630 tool","7874e387:L4633 agent","7874e387:L4668 agent"],"by":["claude-code"]} -->

## D-22019 Release scripts read the hands rows
Decision: .github/scripts/release_device.py and the screens job now read the hands rows, and a failed hand fails the screens job.
Why: the gate caught a real gap: "The release check quotes the person's checkup and couldn't have read the new rows." A failed hand would otherwise have passed the screens job unnoticed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4599 agent","7874e387:L4633 agent","7874e387:L4652 agent"],"by":["claude-code"]} -->

## D-22020 Core tests poll with a 10 ms sleep, not Task.yield spins
Decision: the two HandsCheckTests waits poll with Task.sleep(nanoseconds: 10_000_000), within the 600 s bound.
Why: "two of my tests spin on Task.yield() ... in a full suite that holds a core until their turn comes"; the suite had gone from 618 s to 847 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4772 agent","7874e387:L4782 agent","7874e387:L4783 agent"],"by":["claude-code"]} -->

## F-build-22008 A stale AmikaCore/.build crashes swift test after a merge; a clean copy passes
After merging batch69 into her-skills, `swift test` in the warm AmikaCore/.build ended with error: Exited with unexpected signal code 11 (unverified) (Swift Concurrency frames in libswift_Concurrency.so). The same merged tree copied with `git archive` into a fresh scratchpad folder ran 5,856 tests in 930 suites, exit 0. After a merge, verify in a clean copy rather than the warm build.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4125 tool","7874e387:L4135 agent","7874e387:L4144 tool","7874e387:L4149 agent","7874e387:L4150 agent","7874e387:L4405 tool","7874e387:L4414 agent"],"by":["claude-code"]} -->

## F-tests-22006 Core timing bars fail under full-suite load and pass alone
Full core `swift test` on this Linux PC took 709.9 s, 846.9 s and 854.6 s (5,885 tests). Under that load `PromptLeakTests` aLongMessageCostsLittle failed at 307 and 340 ms against its 300 ms bar, and `MemoryRekeyReviewTests` aStoreAtTheCapWithALongHistoryOpensQuickly recorded 4.85 s. Both pass when run alone. The agent's own two tests spun on Task.yield() and held a core; they were changed to Task.sleep(10 ms) polls, but the suite still took 855 s, so host load is the main cause.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4695 tool","7874e387:L4699 agent","7874e387:L4700 agent","7874e387:L4757 tool","7874e387:L4772 agent","7874e387:L4782 agent","7874e387:L4783 agent","7874e387:L4810 tool"],"by":["claude-code"]} -->

## F-tools-22006 No rsync in the sandbox shell
`rsync` is not available here: `/bin/bash: line 22: rsync: command not found`. Sync the warm copy with a cp loop over `git diff --name-only HEAD` plus untracked files instead.

<!-- librarian {"since":"2026-12-24","evidence":["7874e387:L4415 tool"],"by":["claude-code"]} -->

## F-place-reminders-22000 iOS shows no Always prompt after While Using when NSLocationDefaultAccuracyReduced is true
Compile 51550877693 (iOS 26.2 simulator): location allowed While Using through Amika's approximate prompt, then requestAlwaysAuthorization showed no prompt. A search summary of Apple forum thread 845158 reports the same on iOS 26.6.1 and the 26.4 simulator, and that without the key in AmikaPhone/Info.plist the prompt comes; the thread itself could not be opened (HTTP 429). Not checked on a real iPhone. The Location always line in What she can do opens Settings when no prompt came. The key stays (D-3910); dropping it is the lead's decision.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-hands-22006 Her hands in the simulator: 10 of 12 read back; three things Compile 51562499848 showed
Compile 51562499848 (587d5233c, third try, iOS simulator): with permissions granted, alarm, timer, reminder, urgent reminder, calendar event, read today's events, place search, leave-time nudge, place reminder and contact lookup were done and read back, 0 made-up items left. Drive time answered "Maps found no place" (it had passed in Compile 51550877693). Message draft is blocked: Messages is not set up on the simulator. testC passed: each refusal in turn is named, 0 left.
1. After a real "Don't Allow" the calendar line stayed "Not asked yet" for 600 s in the same process; the next launch read "refused". The cause inside iOS is not known. Fix: the answer to the question is kept (PhoneHandsDevice.refusedNow) and the line is read again a second after the app is active.
2. Drive time: Maps can give no place in reach when addresses are in the search. Why it did here is not known. Fix: places alone are searched before she says there is nothing.
3. openSettingsURLString opened Settings at its top, not at Amika's page. Apps > Amika > Location worked, so the lines name that way. Not tried on a real iPhone.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-hands-22007 EventKit's status can stay 'never asked' in the process that asked, after Allow too; drive time falls back to the near s
Compile 51585095433 (3db8ba30a, iOS simulator): after "Allow Full Access" the calendar line stayed "Not asked yet" for 600 s; the next launch read it right. The refused case (F-hands-22006) passed. Every check of hers now goes by PhoneCalendarAccess.status, which keeps iOS's answer to the question for as long as iOS's own status still says never asked. Not known: whether a real iPhone does this.
Drive time failed again with places alone searched over 200 km, so that fix of F-hands-22006 was not enough; now the 10 km search of the near ask, which passed in every run, comes before "nothing".
Settings opened at its top page on a second tap too. testD (text sizes) did not finish in 11 minutes.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-hands-22008 11 of 12 of her hands read back in the simulator, in the process that was just allowed; rows fit at ten text sizes
Compile 51605267470 (70d1ac435, iOS simulator): testA passed in 416 s with no relaunch after the permissions: every ability read back but the message draft (Messages is not set up there), 0 made-up items left; the calendar line read Allowed 2 s after the answer, and drive time passed with the near search behind it. testD: the rows were whole and worded at ten sizes, XS to AccessibilityXL, 19 minutes; the probe's 31 minutes ended it before the two largest, now in testE. Nothing here was measured on a real iPhone.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-hands-22009 Her hands' rows pass at all twelve text sizes; the full gate on 028f5ddbe stopped only on a timing limit
Compile 51627259878: testE passed at AccessibilityXL, XXL and XXXL (840.949 seconds), so with 51605267470 all twelve sizes pass in the iOS simulator.
Full gate on 028f5ddbe: exit 1 on aLongMessageCostsLittle alone (306.86529399998835 against a bar of 300.0, in the whole suite's run). The whole core suite alone on the same commit: exit 0. Every other step passed. Gates before it stopped on aStoreAtTheCapWithALongHistoryOpensQuickly and twice on aQuestionNoOneAnswersNeverKeepsTheNextTextUnread (its own 300 s, now 600 s; shown to fail with the guard taken out). No bar was changed. Last full gate with exit 0 in one run: 6c48d8a5c.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-22021 Calendar access uses the remembered answer, not EventKit's status
Decision: PhoneCalendarAccess keeps the answer from the request and uses it for every calendar check, instead of reading EventKit's `authorizationStatus(for: .event)`.
Why: Compile 51562499848 showed the Calendar line 'Not asked yet' after a real Don't Allow, and Compile 51585095433 kept 'never asked' for about 10 minutes after Allow Full Access; the next launch read it right.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["7874e387:L5670 agent","7874e387:L5704 agent","7874e387:L5682 agent"],"by":["claude-code"]} -->

## D-22022 Drive time tries a 10 km place search before saying nothing was found
Decision: when the 200 km Maps search returns nothing, she runs the 10 km search (the one place search that passes every time) before reporting that Maps found no place.
Why: Compile 51562499848 showed 'Maps found no place' for drive time, while the 10 km place search passed in the same runs. Maps results varied between runs, so one pass is not proof.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["7874e387:L5552 agent","7874e387:L5494 agent","7874e387:L5704 agent"],"by":["claude-code"]} -->

## F-ci-22004 Compile runs can wait with no Mac assigned; re-queue with rerun-failed-jobs
Compile 51562499848 and 51585095433 had no Mac assigned by GitHub; the Apple job was dropped after about 15 minutes with conclusion cancelled. gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/rerun-failed-jobs (unverified) re-queued it; the third try got a Mac. Compile 51440908558 on claude/v15-batch69 had been queued since the evening before.

<!-- librarian {"since":"2026-12-27","evidence":["7874e387:L5365 agent","7874e387:L5408 tool","7874e387:L5538 agent"],"by":["claude-code"]} -->
