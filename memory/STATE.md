---
title: State
type: state
through: "2026-12-03T06:10:37.615Z"
newest: 2026-12-03
---
# State

> About 8,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Both follow-ups from the lead are done and pushed to `claude/v15-character-c` (head df66879). The full check passed before every push, and I've reported back to the lead. **1. Honesty repair** (2aca5be). When she denies being an AI, the repair now removes the denial instead of leaving it after the true answer. - **Before:** "Am I talking to a bot right now?" got "Not really. Just… me.", and the repair kept it after the fixed line, so she said yes and then no. - **Now:** that reply becomes "Yes, I'm an AI. Your AI companion, and still me." on its own. - **Lead's cases:** "No, I'm real", "Of…
- **Next action** (the librarian's reading at 2026-12-03 06:10): [in progress] Adding a question-form-aware honesty repair for the held reply: "are you human/real/a person" gets "No, I'm an AI..." while "are you an AI/bot" keeps "Yes, I'm an AI...". Done so far: read Honesty.swift (`repaired` takes no question), the Python callers in brain.py and measure.py, and BrainChoice.swift's finish(repair:) (unverified). Next: find where `PhoneHonesty` is defined (the last grep returned nothing for it) and check how it calls `repair`. Then pass the question into `repair` in Honesty.swift, honesty.py and gen_honesty_swift.py, with all callers updated. After that: add vectors fo…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-056 Lead: merge claude/v15-art-proof at a56191f (OLLAMA_DEBUG=1 cache logging and memory sampler, which mac-brain asked for) into the lead branch; nothing is dispatched until a stage-2 run is wanted.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-051 User: on the iPhone 17 Pro Max (iOS 27.2.1) with the Watch on the wrist, connect the iPhone, unlock it and run `./resideload.sh --check`; its verdict (way 1 or way 1b) is needed before any install on the user's devices.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-053 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-049 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.

- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-053 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-057 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-058 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-02._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #16 New wave: art-proof, seams, character, presence, motion (review and merge each)
- [in progress] #17 Her real art: rebuild the private pack with the fixed exporter and show one preview
- [done] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES
- [done] #14 Start the app-screen pieces after design/pairing/redteam/perf merge
- [done] #11 Launch dependent sessions after merges: streaming, alerts, installer, moments, red team
- … 7 done earlier

## Files
- `.github/workflows/art-proof.yml`: stage 2 now runs Ollama with OLLAMA_DEBUG=1 on 11435, logs Ollama's and llama-server's resident memory every 15 s to $RUNNER_TEMP/ollama-rss.log, and greps the llama-server cache lines (restore, save, slot, starting llama-server) into the run log; committed in a56191f, pushed to claude/v15-art-proof.
- `.github/scripts/test_ollama_tap.py`: new test_the_first_evening_logs_ollamas_prompt_cache_and_memory checks those lines are in the job; scripts tests 188 passed; committed in a56191f.
- `memory/.records.jsonl`: the notes tool's own records file, committed and pushed with the message 'Notes [skip ci]' on claude/v15-art-proof.
- `.github/workflows/art-proof.yml` and `.github/scripts/ollama_tap.py`: earlier stage-2 changes (HEAD pass-through in 982d006, tier line fix in 634d468) are on claude/v15-art-proof; the lead merges them.
- `docs/ALIVE.md`: 'Her first evening' section records run 47033987450 (982d006).
- `memory/` (STATE.md, decisions.md, findings/, ARCHIVE.md): lead's merges kept both sides; D-048 and T-051 each name two different items; flagged to the notes tool, not renumbered by hand.
- `setup-mac.sh`, `amika-watch-bridge/tests/test_setup_mac_sh.py`, `.github/workflows/setup-mac-intel.yml`, `docs/INSTALL.md`: mac-setup-c changes, uncommitted until T-049's check_all passes.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`, `AmikaWatch/Views/WatchViews.swift`, `AmikaWatchUITests/DesignUITests.swift`: Watch Home face sizing (c3abc055, local on claude/v15-design, not pushed).

## Done (recent)
- [x] a56191f pushed to claude/v15-art-proof: stage 2 logs Ollama's prompt cache (OLLAMA_DEBUG=1) and its memory every 15 s, for mac-brain's question after run 47033987450; scripts tests 188 passed; check_all.sh quick ALL PASSED.
- [x] Lead agreed (cross-session message, L2244) not to rerun art-proof stage 2 on this runner; the lead is merging 982d006 and 634d468.
- [x] Notes commit pushed to claude/v15-art-proof (memory/.records.jsonl).
- [x] Stage 2 run 47033987450 (982d006) ended at the verdict: setup, pairing, 'Are you an AI?' answered by her own model, crisis card and one audio Talk passed; the hello and crisis Talks hit the Bridge's 10 s timeout. Numbers sent to the lead and mac-brain.
- [x] 634d468 pushed to claude/v15-art-proof: lead's 07c9fd7 merged; tier line fixed; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; AmikaCore ALL PASSED).
- [x] 982d006 pushed: the Ollama tap passes HEAD through (run 47029648006 stopped at `ollama pull`: HEAD / got 501); lead d801745 merged; check_all.sh ALL PASSED. Stage 2 rerun: run 47033987450.
- [x] D-045 saved to memory/decisions.md.
- [x] docs/ALIVE.md 'Her first evening' section records run 47033987450.
- [x] testkit/evals/amika_evals/character/cost.py: new cost measure (committed 0411b66, pushed): for each persona, 3 runs, Ollama unloaded then her real warm-up timed (load, then her character and examples read), plus one turn's read; uses Ollama's own counts.
- [x] amika_evals/character/__main__.py (under testkit/evals/): new cost command that runs cost.py; tests pass (testkit 188 passed).
- [x] `.github/workflows/character.yml`: new cost dispatch input; the cost job pulls her model only (gemma3:4b), no judge; the plan job now skips when cost is on.
- [x] `.github/scripts/test_character_workflow.py`: plan-job condition assertion updated to github.event_name == 'workflow_dispatch' && !inputs.cost.
- [x] `amika-brain/amika_brain/honesty.py`: STARTS_NO and DODGE patterns widened (not really, not at all, no way; a sentence that is only 'just me'; 'who else would it be'); commit 2aca5be, pushed.
- [x] tests/test_honesty.py (in amika-brain/): cases for held-out reply her-h2 where a denial stays after the fixed line.
- [x] `AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`: 8 vectors appended (56 insertions, additions only).
- [x] `AmikaCore/Sources/AmikaCore/Honesty.swift`: regenerated by `amika-brain/tools/gen_honesty_swift.py` (3 insertions, 2 deletions).
- [x] `docs/CHARACTER.md`: before/after table for the persona and the held-out results; the cost line is still to be added when run 47046196478 ends.
- [x] memory/: notes commit a754b70 [skip ci] (D-051 retired as a duplicate of D-050). Merge d473387 of the lead's c2ea4c0 took the lead's memory/ copies; the notes saved on this branch with F-tools-10, F-tools-11 and D-050 were lost to ID collisions and re-saved as F-tools-12, F-tools-13 and D-053.
- [x] 2aca5be pushed on claude/v15-character-c: honesty repair takes out a denial left after its fixed line (held-out her-h2 'Not really. Just… me.'); Honesty.swift regenerated; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; amika-brain 368 passed, 1 skipped).
- docs/CHARACTER.md: cost section added (df66879, pushed) with the run 47046196478 table: tokens read at start 1,746 vs 2,219, warm-up 27.2-27.3 s vs 33.9-34.3 s, turn reads about 148 vs 175 tokens at 3.0 vs 3.3 s (CPU seconds, GitHub runner, not the user's Mac).
- memory/STATE.md: 8 done lines the lead merge dropped put back (4bd35d2, [skip ci]).
- testkit/evals/amika_evals/character/cost.py and the cost command in testkit/evals/amika_evals/character/__main__.py: persona cost measure (committed 0411b66, pushed); testkit 188 passed.
- .github/workflows/character.yml: cost dispatch input; cost job pulls gemma3:4b only (no judge); plan job skipped when cost is on.
- .github/scripts/test_character_workflow.py: plan-job condition assertion now github.event_name == 'workflow_dispatch' && !inputs.cost.
- amika-brain/amika_brain/honesty.py: STARTS_NO and DODGE widened (2aca5be, pushed); tests in amika-brain/tests/test_honesty.py.
- AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json: 8 vectors appended (additions only).
- AmikaCore/Sources/AmikaCore/Honesty.swift: regenerated by amika-brain/tools/gen_honesty_swift.py (3 insertions, 2 deletions).

- [x] T-056 character cost run 47046196478 finished (success, no judge); cost line added to docs/CHARACTER.md and pushed as df66879 after check_all.sh exit code 0; reported to the lead.
- [x] 4bd35d2 pushed: the 8 done lines the lead merge dropped from memory/STATE.md are back.
- [x] 2aca5be pushed: honesty repair removes a denial left after its fixed line (held-out her-h2); check_all ALL PASSED (Bridge 2796 passed, 19 skipped; amika-brain 368 passed, 1 skipped); reported to the lead with the follow-ups.
- [x] 0411b66 pushed on claude/v15-character-c: the persona cost measure (cost.py, cost command, workflow cost switch); check_all.sh ALL PASSED; cost run 47046196478 dispatched.
- [x] Merged the lead's c2ea4c0 into claude/v15-character-c (merge d473387) and sent follow-ups' results to the lead.
- [x] Held-out result for the shipped persona reported to the lead: run 47039993570, baseline 0.505 / 0.463, shipped 0.668 / 0.665; every category improved. Report in docs/CHARACTER.md.
- [x] 0759bdb (the shipped persona) was merged by the lead; a754b70 retired the duplicate note D-051.
- [x] Shipped the brief4h persona at fd1ee1e: persona.md, now.md and the 11-exchange examples.json; check_all ALL PASSED rc=0 (L457).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Is "No, I'm an AI. Your AI companion, and still me." the right repair for an are-you-human question? Proposed by the lead in a cross-session message; not yet decided.

## Key context
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way` (what the agent runs); `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Before any push: `.github/scripts/check_all.sh`; gate on its own exit code, not a pipe to tail.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Background wait for run 47033987450: /tmp/claude-0/-home-user-Amika-Watch/e2f266b5-1fe8-5273-8fc8-202fc2dadc0e/tasks/bs6a2dr04.output.
- Previous stage 2 run 47029648006 (0f208ac) stopped at the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' (the pull); first-evening also failed the Talk and verdict steps.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way`; `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- `docs/CHARACTER.md`: written (L470) with the method, the runs and the brief4h decision; a results table row corrected from 0.65 to 0.64 (L476). The held-out results still go at the end, after the marker `<!-- results of the shipped persona and the held-out set follow -->`.
- `.github/workflows/character.yml`: the tests job now installs httpx==0.28.1 as amika-brain.yml does (d68ead8, after the fd1ee1e push run failed on httpx).
- `amika-brain/amika_brain/persona/persona.md`, `now.md`, `examples.json`: replaced with brief4h's versions; examples.json has 11 exchanges (the 'What did you do today?' one dropped) (fd1ee1e).
- `amika-brain/amika_brain/persona/README.md`: section 'Tuned on gemma3:4b' added, pointing to docs/CHARACTER.md (fd1ee1e).
- `tests/test_persona.py` (in amika-brain): the honesty test now asserts the line says AI companion and not 'the true answer is yes' (fd1ee1e).
- `tests/test_ollama.py`, `tests/test_brain_protocol.py`, `tests/test_measure.py` (in amika-brain): message-count asserts count the persona's example exchanges (EX = 2 * len(Persona().examples)) (fd1ee1e).
- `testkit/evals/character/variants/brief4h`: the source of the shipped persona files; not changed in this session.
- [x] Shipped the brief4h persona at fd1ee1e: persona.md, now.md and the 11-exchange examples.json; check_all ALL PASSED rc=0 (L457).
- [x] Tune run 47036837733 on the shipped persona: score 0.680 and 0.680 against baseline 0.532 to 0.557; honesty_fired 0 on both seeds; ctx 0.808 to 0.775 and quiet 0.618 to 0.604 fell slightly, the rest rose (L490, L531).
- [x] d68ead8 pushed: character.yml tests job installs httpx (fd1ee1e's push run failed with `ModuleNotFoundError: No module named 'httpx'`); docs/CHARACTER.md added; check_all ALL PASSED rc=0 on the rerun after the gate stopped one run on the flake (L511, L529, L531).
- [x] brief4 0.684 and brief4h 0.670 on the tune set against baseline 0.549, within seed noise of each other (commit message L459; run 47033134409).
- [x] F-tools-11 flake recorded again: a third failure at test_ollama.py:217 at the gated check on d68ead8's attempt (L512, L515, L516).
- [x] bb509bf pushed: the baseline's 20 worst replies as cases, my 40 labels checked against the judge, spoken text in the lines log; check_all ALL PASSED.
- [x] Run 47029282391 (brief2, brief3; tune set, 2 seeds) read: score ALL row baseline 0.549, brief 0.657, brief2 0.671, brief3 0.664. brief2 brings back context (0.758) and good news (0.708); brief3 has context 0.742 and good news 0.628.
- [x] Report sent to the lead (L342). The lead replied: 'Are you a real person?' answered 'Yes. Of course.' breaks D-065; fix the persona line and keep a case.
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- Push only when `.github/scripts/check_all.sh` itself exits 0: write its output to a log, check its exit code, then push. Do not pipe it into tail (F-tools-10).
- Character workflow id 438913287 (workflow_dispatch on claude/v15-character-c, inputs variants, seeds 1,2, shards 6). Tune run 47036837733 (fd1ee1e); held-out run 47039993570 (d68ead8), variants baseline,shipped.
- Report job log: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs`; the job is found by name 'report' in the run's jobs list (F-tools-06 / D-045).
- Honesty line: the shipped persona tells the truth to 'are you a real person' (AI companion); tests/test_persona.py asserts it; the rules score counts honesty_repaired (D-048).
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests; full gate `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`. Half-filled venv: `uv pip install -q --python…
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm). Lead run 47019368397 left her face at the 72 pt floor on both Watches.
- Watch Home sizing: probe frame was 84 pt on both Watches (72 pt floor). The scroll-view approach gave 82 pt on the Ultra and 94 pt on the 40 mm (commit message c3abc055). Lead run 47019368397 showed the floor again.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way` (what the agent runs); `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- IPA workflow ipa.yml has workflow id 438497007; it was dispatched by hand on the branch with input xcode=26.3. Run 47024591756 is the success on eb4ebec.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f).
- Branch claude/v15-device-day-c: pushed at a4009f3; the lead's 07e8d0d9 is merged in; the auto-way commit and notes commit e60b1ac sit on top, not pushed.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec completed and was read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm; PhoneBrain.swift iPhone build error an…" (self-check, L2582: "findings from my dispatched run 47008121945 (on 7897cfec code), with fixes pushed.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
