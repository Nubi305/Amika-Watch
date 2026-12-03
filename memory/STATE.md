---
title: State
type: state
through: "2026-12-03T06:31:27.804Z"
newest: 2026-12-03
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The flaky warm-up test is fixed. Under CPU load, 30 full amika-brain test runs each: the lead's code failed it once, the fixed code never. The fix is pushed to `claude/v15-mac-brain` at b5abfdee, which includes the lead's latest. `check_all.sh` passed: 2796 tests passed, plus the AmikaCore Swift tests. **What caused it:** when a test stopped the fake Ollama, a request it had already accepted could hang until her brain's check gave up after 5 s. The test also waited exactly 5 s for her to show as not ready, so the two raced. I reproduced the hang in 84 of 200 stops. A second race was the test…
- **Next action** (the librarian's reading at 2026-12-03 06:31): [in progress] Task A timing: waiting for Intel run 47050625025 (intel-mac.yml on b5abfde, gemma3:4b, 4 threads) to finish. Done: the F-tools-12 fix (27bcc910), the merge with the lead (b5abfdee), check_all.sh passing, the push, and the report to the lead. Remaining: read the run's timing result, record it in memory/STATE.md as the current-persona number, commit and push that, then send the numbers to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-056 Lead: merge claude/v15-art-proof at a56191f (OLLAMA_DEBUG=1 cache logging and memory sampler, which mac-brain asked for) into the lead branch; nothing is dispatched until a stage-2 run is wanted.
- [ ] T-063 Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-049 Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md).
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-053 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-042 mac-setup session: set `OLLAMA_NUM_PARALLEL=1` explicitly in setup-mac.sh next to OLLAMA_KEEP_ALIVE=-1 for B-lite, with a test; asked in a message on 2026-12-03, not yet confirmed.

- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-061 [in progress] background watcher bhxsnvx6g waits for Intel run 47050625025 (on b5abfde, gemma3:4b, threads 4). When it ends, read the first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and whether test_with_keep_alive_minus_one_every_call_keeps_her_model_and_a_lost_model_is_warmed_again passes on the fix; record in amika-brain/README.md under Measured and tell the lead.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-057 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.

- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-068 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-061 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-062 [in progress] Wait for background loop bymvtvxrk: it writes scratchpad before_load.txt (origin/claude/epic-brown-wgr4lg in the scratchpad/before worktree) and after_load.txt (the working tree with the warm-up fix), 30 full amika-brain runs each under four CPU-busy loops. Then report to the lead and the character-c session: earlier counts were 0 of 30 on the lead's base, 0 of 30 on 3bf868a,…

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

## Files
- `.github/workflows/art-proof.yml`: stage 2 now runs Ollama with OLLAMA_DEBUG=1 on 11435, logs Ollama's and llama-server's resident memory every 15 s to $RUNNER_TEMP/ollama-rss.log, and greps the llama-server cache lines (restore, save, slot, starting llama-server) into the run log; committed in a56191f, pushed to claude/v15-art-proof.
- `.github/scripts/test_ollama_tap.py`: new test_the_first_evening_logs_ollamas_prompt_cache_and_memory checks those lines are in the job; scripts tests 188 passed; committed in a56191f.
- `memory/.records.jsonl`: the notes tool's own records file, committed and pushed with the message 'Notes [skip ci]' on claude/v15-art-proof.
- `.github/workflows/art-proof.yml` and `.github/scripts/ollama_tap.py`: earlier stage-2 changes (HEAD pass-through in 982d006, tier line fix in 634d468) are on claude/v15-art-proof; the lead merges them.
- `docs/ALIVE.md`: 'Her first evening' section records run 47033987450 (982d006).
- `memory/` (STATE.md, decisions.md, findings/, ARCHIVE.md): lead's merges kept both sides; D-048 and T-051 each name two different items; flagged to the notes tool, not renumbered by hand.
- `setup-mac.sh`, `amika-watch-bridge/tests/test_setup_mac_sh.py`, `.github/workflows/setup-mac-intel.yml`, `docs/INSTALL.md`: mac-setup-c changes, uncommitted until T-049's check_all passes.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`, `AmikaWatch/Views/WatchViews.swift`, `AmikaWatchUITests/DesignUITests.swift`: Watch Home face sizing (c3abc055, local on claude/v15-design, not pushed).
- `memory/STATE.md`: notes commit pushed to claude/v15-mac-brain with [skip ci]; the T-055 and T-059 lines for the mac-setup task are still duplicates to merge.
- amika-brain/tests/test_ollama.py (unverified): not changed this round. The warm-up test passed 100 of 100 runs here, so the planned fix (fake clears `fake_ollama.forgot` on the next load) waits for a failure.
- `amika-brain/amika_brain/ollama.py` and `.github/workflows/intel-mac.yml`: the learn call opens with her persona, a late GET /api/ps no longer marks her not ready, a second warm-up is refused while one runs, and the Intel workflow runs the after-learn check (commit 81fe0d3, merged as 3bf868a).
- Scratchpad worktree /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/scratchpad/before (origin/claude/epic-brown-wgr4lg) and the loop script scratchpad/loop.sh in the same folder: used for the flaky-test counts; outside the repo's tracked files.
- `tests/conftest.py` (amika-brain): FakeOllama clears `forgot` when a model load arrives, so a reload counts as in memory; uncommitted.
- `tests/test_ollama.py` (amika-brain): the warm-up test sets check_s to 0.5; the lead's and our test additions both kept after the merge; uncommitted.
- `tests/test_slot_check.py` (amika-brain): the after-learn assertion checks the persona's stable prefix; committed in f17eb130.

## Done (recent)
- [x] T-062 warm-up flake measured under CPU load, 30 full amika-brain runs each: lead's code 1 of 30 failed (before_load: 1 runs with failures), fixed code 0 of 30 (after_load). Fix 27bcc910 merged with the lead as b5abfdee; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; AmikaCore ALL PASSED). Reported to the lead.
- [x] Merged the lead's persona changes into claude/v15-mac-brain (f17eb130): every Talk and the learn call open with her character and the persona's example exchanges; tests updated; 357 passed, 1 skipped.
- [x] Intel run 47042377851 (on 3bf868a) failed in amika-brain's tests on macOS x86_64: test_with_keep_alive_minus_one_every_call_keeps_her_model_and_a_lost_model_is_warmed_again (assert False); 1 failed, 331 passed, 4 skipped. Its slot check and timings were not measured. Superseded by run 47050625025 on b5abfde.
- [x] Removed the scratchpad worktree at scratchpad/before (origin/claude/epic-brown-wgr4lg) used for the flake counts.
- [x] Merged the lead's origin/claude/epic-brown-wgr4lg (4d21a714) into claude/v15-mac-brain as local commit f17eb130 (not pushed). The amika-brain full suite passed 357, 1 skipped, after `tests/test_slot_check.py` was fixed for the persona-prefixed learn call.
- [x] Warm-up flake cause addressed in code (uncommitted): see F-build-10. test_ollama.py: 44 passed.
- [x] a56191f pushed to claude/v15-art-proof: stage 2 logs Ollama's prompt cache (OLLAMA_DEBUG=1) and its memory every 15 s, for mac-brain's question after run 47033987450; scripts tests 188 passed; check_all.sh quick ALL PASSED.
- [x] Lead agreed (cross-session message, L2244) not to rerun art-proof stage 2 on this runner; the lead is merging 982d006 and 634d468.

- [x] Fact-finding (learn) call now opens with her character and the persona's example exchanges, the same start as a Talk (committed in f17eb130).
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
- [x] docs/CHARACTER.md: cost section added (df66879, pushed) with the run 47046196478 table: tokens read at start 1,746 vs 2,219, warm-up 27.2-27.3 s vs 33.9-34.3 s, turn reads about 148 vs 175 tokens at 3.0 vs 3.3 s (CPU seconds, GitHub runner, not the user's Mac).
- [x] memory/STATE.md: 8 done lines the lead merge dropped put back (4bd35d2, [skip ci]).
- [x] testkit/evals/amika_evals/character/cost.py and the cost command in testkit/evals/amika_evals/character/__main__.py: persona cost measure (committed 0411b66, pushed); testkit 188 passed.
- [x] .github/workflows/character.yml: cost dispatch input; cost job pulls gemma3:4b only (no judge); plan job skipped when cost is on.
- [x] .github/scripts/test_character_workflow.py: plan-job condition assertion now github.event_name == 'workflow_dispatch' && !inputs.cost.
- [x] amika-brain/amika_brain/honesty.py: STARTS_NO and DODGE widened (2aca5be, pushed); tests in amika-brain/tests/test_honesty.py.
- [x] AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json: 8 vectors appended (additions only).
- [x] AmikaCore/Sources/AmikaCore/Honesty.swift: regenerated by amika-brain/tools/gen_honesty_swift.py (3 insertions, 2 deletions).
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
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run (a56191f) should show it in its log.

- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Is "No, I'm an AI. Your AI companion, and still me." the right repair for an are-you-human question? Proposed by the lead in a cross-session message; not yet decided.
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- Lead: does an Intel Mac keep TALK_TIMEOUT_S=20 (T-030)? Passed to the lead, not decided here.

## Key context
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way`; `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Branch claude/v15-mac-brain: pushed at b5abfdee (lead merged in; includes 27bcc910 warm-up test fix and 2b2e0a27 notes commit).
- Flake count files: /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/scratchpad/before_load.txt and after_load.txt.
- Check before a push: .github/scripts/check_all.sh (quick skips the Bridge pytest and AmikaCore swift test). Do not pipe it to tail or head; save output to a log and check its exit code, or set -o pipefail.

- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way` (what the agent runs); `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Before any push: `.github/scripts/check_all.sh`; gate on its own exit code, not a pipe to tail.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Background wait for run 47033987450: /tmp/claude-0/-home-user-Amika-Watch/e2f266b5-1fe8-5273-8fc8-202fc2dadc0e/tasks/bs6a2dr04.output.
- Previous stage 2 run 47029648006 (0f208ac) stopped at the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' (the pull); first-evening also failed the Talk and verdict steps.
- `docs/CHARACTER.md`: written (L470) with the method, the runs and the brief4h decision; a results table row corrected from 0.65 to 0.64 (L476). The held-out results still go at the end, after the marker `<!-- results of the shipped persona and the held-out set follow -->`.
- `.github/workflows/character.yml`: the tests job now installs httpx==0.28.1 as amika-brain.yml does (d68ead8, after the fd1ee1e push run failed on httpx).
- `amika-brain/amika_brain/persona/persona.md`, `now.md`, `examples.json`: replaced with brief4h's versions; examples.json has 11 exchanges (the 'What did you do today?' one dropped) (fd1ee1e).

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec completed and was read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm; PhoneBrain.swift iPhone build error an…" (self-check, L2582: "findings from my dispatched run 47008121945 (on 7897cfec code), with fixes pushed.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")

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
