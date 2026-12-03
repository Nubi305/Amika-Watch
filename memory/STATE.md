---
title: State
type: state
through: "2026-12-03T01:08:01.117Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session e2f266b5, 2026-12-02 23:57, branch `claude/v15-art-proof`): Use opus
- **Last step**: I've committed and pushed the stage 2 readiness changes as 90c3679 on `claude/v15-art-proof`. Stage 1 run 47004745570 is still going, so stage 2 hasn't run yet. **What 90c3679 adds:** this is the lead's readiness contract. - Before her model is ready, the workflow sends one message and checks the reply is "I'm still waking up", marked "warming", within 3 s. If she's already ready by then, the step says "not measured" instead. - It then waits for her brain's health check to report "ready" before the first Chat message. - When the results are judged, a "warming" reply is counted separately…
- **Next action** (the librarian's reading at 2026-12-03 01:08): [in progress] Waiting on the background watcher (bash ID bxd66cmno) for stage 1 run 47004745570; stage 2 readiness changes are pushed as 90c3679, and the lead has been told about the xcodegen test failure. Once the run completes, read its result; if green, start stage 2 (her real brain, pairing through the app, then the three Chat messages).

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so the iPhone hook is not compiled or run yet.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-041 Lead: make `tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` pass on claude/epic-brown-wgr4lg. It asserts install_xcodegen.sh appears 2 times in ci.yml, but ci.yml now has 3, so the Bridge pytest run shows 1 failed until this is fixed.

## Next
- [ ] T-039 [in progress] Poll run 47004745570 to its end; a background watcher (task bxd66cmno) waits for it. When it is green, read GET http://127.0.0.1:5202/api/evo/health for mind_state 'ready' before the first message, then dispatch art-proof.yml with stage 'evening' (lead's instruction, L966). Also check that an early Talk gets 'I'm still waking up' (error 'warming').
- [ ] T-037 [blocked] The only Bridge failure is `tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` (2718 passed, 1 failed), on the lead's ci.yml. 90c3679 was pushed with this inherited failure; it waits on the lead's fix above. Re-run the Bridge suite once it is fixed.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-040 Fix the duplicate R-007 id in memory/rules.md (two rules, both 'use the Opus model'), which the librarian flag at L1001 reported.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck waits for them): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead, since the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`, and the transcript shows none of them read.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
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

## Files
- `.github/scripts/evening.py`: stage 2 helper, committed in 90c3679. Has warming (sends a Talk before ready, expects "I'm still waking up" with error 'warming' within 3 s, reports 'not measured' if already ready) and ready (waits for mind_state 'ready'); the judge counts a talk_fallback with error_kind warming apart from real fallbacks.
- `.github/scripts/test_evening.py`: tests for warming/ready, committed in 90c3679; the .github/scripts suite passed 161 (L1145).
- `.github/workflows/art-proof.yml`: stage input (both, art, evening); the readiness steps were committed in 90c3679.
- `memory/` (notes): after merging the lead's FETCH_HEAD 59e555c, the conflicted files memory/ARCHIVE.md and memory/findings/merge.md were resolved and then the memory/ files were reset to HEAD (L1123). Whether the merge commit landed is not confirmed: check `git status` and `git log` before the next push. stash@{0} still holds the librarian's note edits from before the merge; they were not popped.
- `memory/rules.md`: still has two rules with id R-007 (one from e2f266b5, one from e544daad); see T-040.

## Done (recent)
- [x] T-038 Pushed 90c3679 to claude/v15-art-proof: stage 2 readiness (warming and ready in evening.py, art-proof.yml), following the lead's contract D-036 (L1148-L1149). Sent the lead a message (delivered, L1154).
- [x] Local checks before the push (L1145, L1144): AmikaCore `swift test` 1251 tests in 196 suites passed; .github/scripts 161 passed; lint_isolation and lint_unwrapped_self clean; the Bridge suite had 2718 passed and 1 failed (the xcodegen count test, which also fails on the lead's branch).
- [x] Merged the lead's FETCH_HEAD 59e555c (ci-guards 8305fff: reply flows run as tests, Demo Mode reply no longer reaches the Bridge) into claude/v15-art-proof (L1110-L1123).
- [x] Merged the lead origin/claude/epic-brown-wgr4lg (d150f01) into claude/v15-art-proof as df8830d. Local only, not pushed. Notes conflicts resolved (L976-L991).
- [x] Stage 2 helper: evening.py gets warming/ready subcommands and tests; the judge counts the deliberate warming Talk apart from fallbacks (L1013-L1027).
- [x] Stage 1 run 46999081091 (4f6db07): 9 of 11 tests passed. Fixes pushed as 13a7205; run 47004745570 dispatched and in progress.
- [x] Stage 2 (her first evening) pushed as 1f241cc; local checks passed earlier (AmikaCore 1197 tests, Bridge pytest 2687 passed, .github/scripts 152 passed, bandit clean).
- [x] Stage 1 run 46999081091 (4f6db07): 9 of 11 tests passed. iPhone: Home showed the pack's art from the real Bridge, she blinked, her mouth moved; the no-pack check failed as it should. Watch: the pack was drawn, survived a relaunch, blinked, and Delete All brought the drawn face back. The iPhone failure was a test-harness race (keyboard tip). The Watch mouth failure is not explained yet: the fix scrolls her face into view, but the cause is unconfirmed.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branch: claude/v15-art-proof (pushed at 90c3679). Lead is claude/epic-brown-wgr4lg at 191720c (CI), with 59e555c merged from FETCH_HEAD.
- Stage 1 run 47004745570 is in progress (dispatched after the fixes pushed as 13a7205). Previous stage 1 run 46999081091 (4f6db07): 9 of 11 tests passed.
- Bridge tests: run from amika-watch-bridge/ with the venv in the session scratchpad (`python -m pytest tests -q -p no:cacheprovider -rf`, about 251 s). The venv's pytest rejects `-n` and `--lf`. System python3 lacks fastapi. The gate: `--cov=bridge --cov=main --cov-fail-under=80`. Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Repo-root tests: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q` (amika-brain and CI tools).
- Swift on this Linux PC: run `swift test` from AmikaCore/ with PATH=/opt/swift/usr/bin:$PATH (L1144). Last run: 1251 tests in 196 suites passed. An earlier toolchain (6.2.4) was unpacked in the session scratchpad.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Ollama 0.40.19, all models on CPU. The user's Mac is a 2019 15-inch MacBook Pro, 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Data: `AMIKA_BRAIN_HOME` defaults to `~/Library/Application Support/AmikaBrain`; speech models cache in `~/.cache/huggingface` (HF_HOME moves it).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is the recommendation for Intel (not applied).

## Changed by the checks
- 2026-12-03: "Branches: claude/v15-phone-brain at 3d74b75 (this session); claude/v15-mac-brain at e22191b (mac-brain); lead is claude/epic-brown-wgr4lg at 5b9e5fa." became "Branches: claude/v15-phone-brain at 3d74b75 (this session); claude/v15-mac-brain at e22191b (mac-brain); lead is claude/epic-brown-wgr4lg at 1c4245a." (self-check, L750: "1c4245a D-72: Bridge calls to Ollama keep her model and her cached persona on Intel [skip ci]")
- 2026-12-03: "Swift on this Linux PC: 6.2.4 toolchain unpacked in the session scratchpad (swift/tc/usr/bin). Run `swift test` from AmikaCore/ with that bin on PATH; last full run 1238 tests in 192 suites passed." became "Swift on this Linux PC: 6.2.4 toolchain unpacked in the session scratchpad (swift/tc/usr/bin). Run `swift test` from AmikaCore/ with that bin on PATH; last full run 1197 tests in 183 suites passed." (self-check, L954: "✔ Test run with 1197 tests in 183 suites passed after 68.953 seconds.")
- 2026-12-03: "Stage 1 run 46999081091 (4f6db07): 9 of 11 tests passed. iPhone: Home showed the pack's art from the real Bridge, she blinked, her mouth moved; the no-pack check failed as it should. Watch: the pack was drawn, survived a relaunch, blinked,…" became "Stage 1 run 46999081091 (4f6db07): 9 of 11 tests passed. iPhone: Home showed the pack's art from the real Bridge, she blinked, her mouth moved; the no-pack check failed as it should. Watch: the pack was drawn, survived a relaunch, blinked,…" (self-check, L664, L688: "The Watch mouth needs a closer look at the app code.")
