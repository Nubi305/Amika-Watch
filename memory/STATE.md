---
title: State
type: state
through: "2026-12-03T02:21:00.621Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The D-72 measurement worked: the Bridge's calls on her model do not make her re-read her persona, so the "fix" is a server setting, not code. Intel Mac run 47012242010 passed every step. **Her first evening, with keep_alive -1 now sent as a number and 4 threads:** - She was ready 172.5 s after her brain started. Run 47005251901 stayed stuck on "waiting"; this one didn't. - Talks during the warm-up got the "warming" answer at once (0.01 s or less). - Once she was ready, whole replies took 7.57, 9.16 and 10.05 s. All are inside the 20 s Intel timeout, but the last is just over 10 s. **Her…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-042 mac-setup session: set `OLLAMA_NUM_PARALLEL=1` explicitly in setup-mac.sh next to OLLAMA_KEEP_ALIVE=-1 for B-lite, with a test; asked in a message on 2026-12-03, not yet confirmed.

## Next
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-037 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion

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
- amika-brain/README.md: Measured section now has run 47012242010 (3ababe6) numbers and the one-slot vs two-slot table (515dad1, merged into 0531cd8).
- docs/OPENAMIKA_ON_MAC.md: one bullet on run 47012242010 (515dad1).
- amika-watch-bridge/bridge/ollama_options.py: ollama_body converts keep_alive through wire_keep_alive whichever caller passes it (402e5f0); lead's nosec triage for bandit kept by merge ac30cdb.
- amika-watch-bridge/tests/conftest.py: autouse fixture makes every httpx.MockTransport answer a unitless keep_alive string with the 400 Ollama 0.40.19 gives (402e5f0).
- amika-watch-bridge/tests/mail_fakes.py: FakeOllama refuses a unitless keep_alive string with the same 400 (402e5f0).
- amika-watch-bridge/tests/test_ollama_options.py: new test that a keep_alive without a unit goes as a JSON number (402e5f0).
- .github/scripts/test_ollama_keep_alive.py: new check that fails if a workflow, shell script or JSON file writes keep_alive as text without a unit (402e5f0).
- amika-brain/amika_brain/ollama.py: wire_keep_alive sends keep_alive as a JSON number (-1 stays -1) and other values as duration strings (8b26da9).
- amika-brain/tests/conftest.py: the fake Ollama rejects a string keep_alive as Ollama 0.40.19 does (8b26da9).
- amika-brain/tests/test_first_evening.py: new test that the run fails when she never becomes ready (8b26da9).
- amika-brain/tools/first_evening.py: exits 1 when she never becomes ready (8b26da9).
- amika-brain/tests/test_main.py: the keep_alive check compares with wire_keep_alive(THIS_TIER.keep_alive) (8b26da9).
- .github/workflows/amika-brain.yml: Ubuntu job for amika-brain tests and honesty-swift; last green run 46987813464 on 991b55b.
- .github/workflows/ci.yml: log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines (other session, pushed in 7897cfec).
- `../.github/scripts/test_ollama_keep_alive.py`: written (L3328)

## Done (recent)
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (3ababe6), ran the Bridge suite (2732 passed) and the amika-brain suite (348 passed), pushed; the Intel run 47012242010 on 3ababe6 was dispatched after that.
- [x] Merged the lead's bandit triage (ac30cdb) into claude/v15-mac-brain; check_all.sh ALL PASSED (Bridge 2734 passed, 19 skipped at that point; amika-brain 348 passed, 1 skipped; lints, guards, bandit, pip-audit, swiftc -parse). Lead's Swift merge e9420f6 then AmikaCore swift test 1248 tests passed.
- [x] keep_alive sweep pushed as 402e5f0 and merged as e9420f6: every Bridge call converts keep_alive; every fake Ollama refuses a unitless string; the new workflow check passes. check_all.sh passed on 402e5f0.
- [x] Intel run 47012242010 on 3ababe6: every step success. Numbers in amika-brain/README.md Measured and docs/OPENAMIKA_ON_MAC.md (515dad1, merged 0531cd8, pushed). Lead and mac-setup sent the numbers and the one-slot request.
- [x] keep_alive fix: Ollama 0.40.19 refused the string "-1" with HTTP 400 on every load; fixed in 8b26da9 (L3102, L3108, L3153).
- [x] Test results at 8b26da9: Bridge pytest 2732 passed, 19 skipped (314 s); amika-brain 348 passed, 1 skipped (L3160).
- [x] test_main keep_alive check moved to wire_keep_alive, so it passes on Linux runners that report the Intel tier (L3142).
- [x] first_evening now fails when she never becomes ready; the earlier run 47005251901 passed with her stuck in waiting (L3102, L3134).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- Lead: does an Intel Mac get TALK_TIMEOUT_S=20 (T-030)? Passed to the lead, not decided here. The whole reply of 10.05 s in run 47012242010 is inside a 20 s limit, not inside 10 s.

## Key context
- Still open, off the lists (see the notes for each): T-001 commit and push M1 Bridge, fast-forward main once tests pass; T-002 M2 Swift app code on the mock Bridge; T-003 ask the user vision route V1 or V2 (D-06); T-004 user runs docs/BUILD_ON_MAC.md and reports; T-005 M2b Look from Watch with iPhone locked; T-006 M3 WidgetKit complication and hourly notifications; T-007 after the usage reset…
- Branches: claude/v15-mac-brain pushed at 0531cd8 (merge of origin/claude/epic-brown-wgr4lg, after 402e5f0 and ac30cdb). claude/v15-design pushed at af0b2bb0. claude/v15-phone-brain at 3d74b75. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d as last stated by the lead (also T-036)
- Intel runner (GitHub macos-15-intel): Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, models on CPU. The user's Mac is a 15-inch 2019 MacBook Pro, 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Run 47012242010 (3ababe6, gemma3:4b, 4 threads): load 92.8 s; persona read 65.4 s for 1748 tokens (37.4 ms per token); warm-up 158.5 s; ready 172.5 s after her brain started. Talks during the warm-up got 'warming' at once (0.01 s or less). Whole replies after ready: 7.57, 9.16, 10.05 s.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3276: "Lead: 3ababe6 is merged (lead; check_all.")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
