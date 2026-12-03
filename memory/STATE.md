---
title: State
type: state
through: "2026-12-03T15:24:43.449Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: "Let me see." is now a Look-only clip: - **When it plays:** once the iPhone has the photo, on the device that will say her answer. It falls back to "Hmm." until the Bridge has made it, and is labelled stock until her voice makes it. - **Where it was added:** the clip list, the studio lines, the Look rule and their tests. - **Talk turns:** a new test checks they never get it. All the Swift tests pass (1392 tests, rc=0). `check_all.sh` is now running on the committed work. If it passes, it pushes the httpx fix and the "Let me see." commit, which restarts the Intel eyes measurement, and then…
- **Next action** (the librarian's reading at 2026-12-03 15:24): [in progress] Waiting on the background command bki8007tj, which commits the "Let me see." presence change, runs `check_all.sh`, pushes the httpx fix and that commit, then waits for the restarted Intel eyes run. Still to do after it finishes: send the eyes table to the lead, then set the fastest model that reads the sign as the Intel Mac default.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-084 [in progress] Eyes run 47132470036 (intel-look.yml) failed at the amika-brain install step (pip could not resolve httpx), so no eyes numbers exist yet. The fix (install only the Bridge's Pillow) and the 'Let me see.' commit are local; background check_all task bki8007tj pushes them on ALL PASSED, which starts a new Intel Look run. When that run finishes, read its job summary (artifacts are refused, F-tools-13) and send the lead the table for moondream (1.8B), granite3.2-vision:2b, qwen2.5vl:3b and SmolVLM if served: disk, RAM, sign read and her first sentence after the eyes. The lead…
- [ ] T-085 [blocked] Set the chosen eyes model and `LOOK_EYES=describer` in setup-mac.sh's Intel block (around lines 680-730; its comment says 'Never a second model: memory', so the model choice needs the table first). Not started (also T-082, F-tools-13)
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the…
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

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
- `amika-watch-bridge/tests/test_presence.py`: line 152 now expects 5 clips with words (the new `see` clip is one; the breath is a file only). Local commit pending.
- `amika-watch-bridge/tests/test_studio_lines.py`: line 212 now expects 54 wanted and Done: 54 lines for the new 'Let me see.' line. Local commit pending.
- `AmikaCore/Sources/AmikaCore/Presence.swift`: adds clip `see` ('Let me see.', for Looks only). Local commit pending.
- `AmikaCore/Tests/AmikaCoreTests/PresenceTests.swift`: test that `see` is never a Talk turn's candidate, spoken or typed. Local commit pending.
- `docs/PRESENCE.md`, `docs/STUDIO.md`, `docs/LOOK.md`: document the `see` clip and its Look-only rule. Local commit pending.
- `.github/workflows/intel-look.yml`: the amika-brain step installs only the Bridge's Pillow (the Bridge's httpx 0.28 clashed with the Intel voice pin httpx==0.29.0) and checks that httpx and PIL import. Local commit, pending the check_all push.
- `bridge/config.py`: LOOK_EYES setting (her default, or describer; other values fail validation). Pushed in ed328c9.
- `bridge/look_turn.py`: with LOOK_EYES=describer the describer looks even when her model could see. Pushed in ed328c9.
- `tests/test_look_turn.py`: tests for LOOK_EYES=describer and config validation. Pushed in ed328c9.
- `AmikaCore/Sources/AmikaCore/LookTurn.swift`: LookPresence, her first sound on a Look once the iPhone has the photo. Pushed in ed328c9; compiled only in macOS CI.
- `AmikaCore/Tests/AmikaCoreTests/LookTurnTests.swift`: tests for her first sound on a Look. Pushed in ed328c9.
- `amika-brain/tools/eyes_check.py`: times small free vision models as her eyes on the Intel runner (disk, RAM, sign read, first sentence). Pushed in f6a84da.
- `amika-brain/tests/test_eyes_check.py`: tests against the fake Ollama. Pushed in f6a84da.
- `setup-mac.sh`: VISION_TIMEOUT_INTEL is 120; not yet changed for LOOK_EYES or the eyes model. Pushed in f6a84da. (checked 2026-12-03: `setup-mac.sh` exists on disk)

## Done (recent)
- [x] T-083 da7ceab (LOOK_EYES and her first sound) pushed inside ed328c9 (L1052), before the setup-mac change, because it touches no eyes file; the queued eyes run had already completed (L1034) (also T-084, F-tools-16, F-ci-22, R-010, F-ci-12, F-ci-19)
- [x] T-082 Pushed claude/v15-look-her f6a84da and then ed328c9 (L1052). The eyes run 47132470036 failed at its install step (L1034 to L1040); its fix is local.
- [x] 'Let me see.' Look-only clip built locally: Bridge test_presence, test_studio_lines and test_look_turn 45 passed (L1121); `swift test` in AmikaCore 1392 tests passed, rc=0 (L1129).
- [x] Sent the lead the eyes harness status and the 'Let me see.' plan (L1059). The lead approved it in a cross-session message (L1075).
- [x] check8 (the httpx-fix check) ended `2 failed, 2825 passed, 19 skipped` (L1142) because tests and code were edited while it ran; stopped its waiter and started a clean check (bki8007tj).
- [x] Committed da7ceab locally (not pushed): LOOK_EYES (her | describer) on the Bridge, and her first sound on a Look. Checks: pytest tests/test_look_turn.py tests/test_config*.py 25 passed; `swift test` in AmikaCore 1392 tests in 219 suites passed, rc=0 (task b5jg93jca); both Watch files pass swiftc -parse.
- [x] T-076 Intel run 47113700359 finished: Look step success. Describer first sound 46 to 72 s, her turn 65 to 79 s; measured on the GitHub Intel runner, not the user's Mac.
- [x] T-081 Pillow fix 47cfd6d: CI run 47118371782 and amika-brain run 47118371702 both succeeded on it.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured.

## Key context
- Eyes run 47132470036 failed at pip install: `ERROR: Cannot install httpx==0.28.1 and httpx==0.29.0 because these package versions have conflicting dependencies.` No eyes table exists yet.
- origin `claude/v15-look-her` is at ed328c9 (LOOK_EYES, her first sound, notes). Local and unpushed: the httpx fix and the 'Let me see.' commit; background check_all task bki8007tj pushes them on ALL PASSED.
- Lead (cross-session message, L1075): 'Let me see.' is a presence line for Look only, 'Hmm.' as the fallback until rendered, labelled stock until her voice makes it. Send the eyes table when the eyes run ends.
- `amika-brain/requirements-voice-intel.txt` pins httpx==0.29.0 (line 44) and httpx2==2.17.0 (line 45).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4). Run it in the background; a foreground run under timeout 115 is killed.
- Pre-push check: `.github/scripts/check_all.sh`; gate the push on its own exit code (F-tools-16). Make all edits before starting it; editing during the run failed check8 (see finding).
- Bridge pytest: last full pass 2796 passed, 19 skipped (state note); check8 gave 2825 passed, 2 failed (mid-run edits, L1142) (also F-ci-11)
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")
