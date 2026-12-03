---
title: State
type: state
through: "2026-12-03T02:45:36.346Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Still waiting on the background test run and the research agent; I'll continue when they report.
- **Next action** (the librarian's reading at 2026-12-03 02:45): [in progress] Device-day continuation on claude/v15-device-day-c: done so far are the merge of claude/v15-device-day and claude/epic-brown-wgr4lg, the new .github/workflows/testflight.yml with its test (6 passing), and a draft tools/device_ready.py. Still to do: the background check_all run (log in the scratchpad) and the iOS 27 research agent, then resideload.sh and its tests, the --check lines in setup-mac.sh, docs/INSTALL.md and docs/BUILD_ON_MAC.md, one ipa.yml run on the branch, and shellcheck. The agent is waiting on the Monitor and the research agent before it continues.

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
- [ ] T-043 [in progress] On claude/v15-device-day-c: check_all.sh is running into the scratchpad log /tmp/claude-0/-home-user-Amika-Watch/bc738fe8-f203-5917-8e21-12a199451178/scratchpad/check1.log (background task bykoijtu1; Monitor brd13uhox waits for ALL PASSED or FAILED). When it passes, commit and push .github/workflows/testflight.yml, .github/scripts/test_testflight_workflow.py and tools/device_ready.py; then wire tools/device_ready.py into resideload.sh and setup-mac.sh --check, with tests (R-003).
- [ ] T-044 When research agent ac1149508f69e19b7 reports (wait for its notification; do not read its output file through the shell), write the iOS 27 install-route facts into docs/INSTALL.md's device section with source and date, the ordered try-list with each failure's exact message, and 'not measured' wherever unchecked.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-045 Run ipa.yml once on claude/v15-device-day-c (default Xcode 26.3): does the archive succeed, and what does the .ipa hold per check_ipa.py. Report the run id and result.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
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
- `tools/device_ready.py`: new, untested and not yet wired. Reads `xcrun devicectl` output and prints one verdict on whether this Mac's Xcode has developer services for the iPhone's iOS; meant for resideload.sh and setup-mac.sh --check (L168). (checked 2026-12-03: `tools/device_ready.py` exists on disk)
- `.github/workflows/testflight.yml`: new, way 3 (paid Apple Developer account, TestFlight) as an option only. Without its secrets the first Linux job says so and stops; the macOS job never starts (L136).
- `.github/scripts/test_testflight_workflow.py`: new, 6 tests; test_one_missing_secret_is_enough_to_stop was fixed by removing the output file before the run, then 6 passed (L139, L147, L148).
- `resideload.sh`: not changed yet; it needs the device_ready verdict and PROBLEM lines (L73, L83).
- `setup-mac.sh`: not changed yet; the brief allows only --check lines to be added (L81).
- `docs/INSTALL.md`: not changed yet; device section needs the try-order with exact messages and the iOS 27 sources (L79, L89).
- Branch claude/v15-device-day-c: merge 024a82b on dd8db6e, merging origin/claude/v15-device-day (e194dda, ipa.yml archives with a named Xcode 26.3) and origin/claude/epic-brown-wgr4lg. memory/rules.md conflict taken from the lead (L57-L68). Not pushed; the three new files above are uncommitted.
- `amika-watch-bridge/.venv`: filled with `.venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt` so check_all.sh can run (L112).
- claude/v15-mac-brain: commit 8b26da9 (keep_alive as JSON number), merge 3ababe6 with origin/claude/epic-brown-wgr4lg; pushed.
- amika-brain/ollama.py (unverified), amika-brain/tests/conftest.py (unverified), amika-brain/tests/test_first_evening.py (unverified), amika-brain/tools/first_evening.py (unverified), amika-brain/tests/test_main.py (unverified): keep_alive and first-evening fixes (8b26da9, L3111-L3142).
- `.github/workflows/ci.yml`: log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines (other session, 7897cfec).

## Done (recent)
- [x] Merged origin/claude/v15-device-day and origin/claude/epic-brown-wgr4lg into claude/v15-device-day-c (merge 024a82b); read resideload.sh, ipa.yml, the setup-mac.sh --check section, docs/INSTALL.md device sections and the two install test files (L37-L84).
- [x] Ran the Bridge venv setup for check_all.sh (L112) and wrote the three new device-day files (L136, L139, L168).
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (3ababe6); Bridge 2732 passed, amika-brain 348 passed; pushed; Intel run 47012242010 queued on 3ababe6 (L3156, L3160, L3163).
- [x] keep_alive fix: Ollama 0.40.19 refused the string "-1" with HTTP 400; fixed in 8b26da9 (L3102, L3108, L3153).
- [x] T-036 Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; CI run 47007130930 passed (other session).
- [x] Test results at 8b26da9: Bridge pytest 2732 passed, 19 skipped (314 s); amika-brain 348 passed, 1 skipped (L3160).
- [x] test_main keep_alive check moved to wire_keep_alive, so it passes on Linux runners that report the Intel tier (L3142).
- [x] first_evening now fails when she never becomes ready; the earlier run 47005251901 passed with her stuck in waiting (L3102, L3134).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- User: take a paid Apple Developer account for TestFlight (way 3, $99/year) or not? testflight.yml does nothing until its secrets exist.

## Key context
- Branch claude/v15-device-day-c is not pushed. Checks: `.github/scripts/check_all.sh` (about 10 minutes; 'quick' skips the Bridge pytest and AmikaCore swift test). Bridge tests: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
