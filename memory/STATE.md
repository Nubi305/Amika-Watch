---
title: State
type: state
through: "2026-12-03T02:55:10.854Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Waiting for the full checks to finish before pushing.
- **Next action** (the librarian's reading at 2026-12-03 02:55): [in progress] Full checks (`.github/scripts/check_all.sh`, log at check2.log) are running on the committed Install-on-iOS-27 work; the agent is waiting on the Monitor for "ALL PASSED" or "FAILED". Done: the resideload.sh, setup-mac.sh, device_ready.py, INSTALL.md and test changes, committed. Next: push the branch once checks pass, then start the `ipa.yml` workflow (id 438497007) on that branch.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-043 [in progress] On claude/v15-device-day-c: testflight.yml and its test are committed locally (95edbe8). tools/device_ready.py is wired into resideload.sh and setup-mac.sh --check, with tests, and committed in the 'Install on iOS 27' commit. Full check run bfvb5con3 (scratchpad check2.log) is running; when it passes, push the branch (R-003) and then run ipa.yml.
- [ ] T-045 Run ipa.yml once on claude/v15-device-day-c (default Xcode 26.3): does the archive succeed, and what does the .ipa hold per check_ipa.py. Report the run id and result.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.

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
- `docs/INSTALL.md`: the section "When Xcode refuses your iPhone or Watch" rewritten as the ordered list of ways to try, with each failure's exact message and the iOS 27 facts from the research (sources and dates given; unchecked items marked not measured) (L341-L344).
- `resideload.sh`: adds --check (cheap checks only: iPhone and Watch versions and the verdict from tools/device_ready.py) and --way-1b (sign on this Mac, zip Amika.ipa, install it without Xcode's installer); a PROBLEM block whenever Xcode refuses a build or install (L229-L368). Not shellcheck-ed here.
- `setup-mac.sh`: --check prints the Xcode line, one line per iPhone and Watch, and an Install way line; device_ready.py runs with python -I (L295-L325).
- `tools/device_ready.py`: verdict helper (works, no-services or unknown) reading `xcrun devicectl` output; its DDI strings come from Apple's forums (threads 812754 and 847600); committed in the install commit with tests (L199-L214, L370).
- `amika-watch-bridge/tests/test_install_resideload.py`: 31 tests for resideload.sh (L256-L267, L362-L368); 47 passed together with test_device_ready.py.
- `amika-watch-bridge/tests/test_device_ready.py`: 16 tests for the verdict helper, all pass (L327-L332).
- `amika-watch-bridge/tests/test_setup_mac_sh.py`: install-way test added; its phone UDID set to a unique value so the Watch line does not collide (L324-L325).
- `.github/workflows/testflight.yml` and `.github/scripts/test_testflight_workflow.py`: way 3 (paid Apple Developer account, TestFlight) as an option only; inert without its secrets. Committed locally as 95edbe8 (L184), not pushed.
- `amika-watch-bridge/.venv`: filled by pip so check_all.sh can run (L112).
- Branch claude/v15-device-day-c: merge 024a82b on dd8db6e (origin/claude/v15-device-day e194dda and origin/claude/epic-brown-wgr4lg); two commits on top (95edbe8 and the install-on-iOS-27 commit). Not pushed.
- `/tmp/claude-0/-home-user-Amika-Watch/bc738fe8-f203-5917-8e21-12a199451178/scratchpad/patch_install.py`: written (L342)
- `/tmp/claude-0/-home-user-Amika-Watch/bc738fe8-f203-5917-8e21-12a199451178/scratchpad/patch_setup.py`: written (L293)
- `/tmp/claude-0/-home-user-Amika-Watch/bc738fe8-f203-5917-8e21-12a199451178/scratchpad/patch_resideload.py`: written (L229)

## Done (recent)
- [x] T-044 Wrote the iOS 27 install routes into docs/INSTALL.md from research agent ac1149508f69e19b7 (L196-L198, L341-L344): sources and dates given; the unchecked parts are marked not measured.
- [x] Committed 95edbe8 (TestFlight workflow and its test, 6 passing) on claude/v15-device-day-c (L184-L185).
- [x] Committed the install-on-iOS-27 work (device_ready verdict, resideload --check and --way-1b, setup-mac --check Install way line, docs/INSTALL.md) and started check_all.sh on it (L370-L371).
- [x] Merged origin/claude/v15-device-day and origin/claude/epic-brown-wgr4lg into claude/v15-device-day-c (merge 024a82b); memory/rules.md conflict taken from the lead (L37-L84).
- [x] Merged origin/claude/v15-device-day and origin/claude/epic-brown-wgr4lg into claude/v15-device-day-c (merge 024a82b); read resideload.sh, ipa.yml, the setup-mac.sh --check section, docs/INSTALL.md device sections and the two install test files (L37-L84).
- [x] Ran the Bridge venv setup for check_all.sh (L112) and wrote the three new device-day files (L136, L139, L168).
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (3ababe6); Bridge 2732 passed, amika-brain 348 passed; pushed; Intel run 47012242010 queued on 3ababe6 (L3156, L3160, L3163).
- [x] keep_alive fix: Ollama 0.40.19 refused the string "-1" with HTTP 400; fixed in 8b26da9 (L3102, L3108, L3153).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- User: take a paid Apple Developer account for TestFlight (way 3, $99/year) or not? testflight.yml does nothing until its secrets exist.

## Key context
- Checks: `.github/scripts/check_all.sh` (about 10 minutes; 'quick' skips the Bridge pytest and AmikaCore swift test). Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider`; the system python3 has no fastapi, so use the venv. The 80% coverage gate is in .github/workflows/ci.yml:72.
- amika-brain tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`. Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). The iPhone and Watch app code cannot be compiled here; macOS CI is the compile check.
- shellcheck is not installed on this PC. Two attempts to install it (pip install -q shellcheck-py into the Bridge venv, and into a scratchpad venv) were denied by the Claude Code auto mode classifier (L238, L242); the agent did not retry.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "[in progress] On claude/v15-device-day-c: check_all.sh is running into the scratchpad log /tmp/claude-0/-home-user-Amika-Watch/bc738fe8-f203-5917-8e21-12a199451178/scratchpad/check1.log (background task bykoijtu1; Monitor brd13uhox waits f…" became "[in progress] On claude/v15-device-day-c: testflight.yml and its test are committed locally (95edbe8). tools/device_ready.py is wired into resideload.sh and setup-mac.sh --check, with tests, and committed in the 'Install on iOS 27' commit.…" (self-check, L184, L187, L219, L293, L327, L370: "When it passes, commit and push .github/workflows/testflight.yml, .github/scripts/test_testflight_workflow.py and tools/device_ready.py; then wire tools/device…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
