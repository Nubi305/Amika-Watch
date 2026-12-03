---
title: State
type: state
through: "2026-12-03T05:14:45.217Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed the project notes and pushed them along with the earlier local notes commit (b2a6da2). Everything pushed since 260bb41 is under `memory/`, which CI ignores, so the push starts no CI run of its own. Run 47040633621 still shows as queued after the push, not cancelled. The run is still waiting for a macOS runner, so none of the iPhone UI test fixes has been measured yet. A watcher is running again after the container restart and will summarise the iPhone tests (the `apple` job) when they finish. I'll send the lead the passed and failed counts then.
- **Next action** (the librarian's reading at 2026-12-03 05:14): [in progress] Waiting for background watcher b3uts1jmk to see the `apple` (iPhone UI test) job in run 47040633621 on 260bb41 finish; the notes commits are pushed, and once it ends, the watcher writes the CI summary to scratchpad run4.txt, then the agent reports the passed and failed counts to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-042 State: Lead: tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResilience.swift); claude/v15-phone-ui-green waits on the apple job passing and the lead's merge.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-053 [in progress] A new watcher, started after a container restart stopped b3uts1jmk, waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run4.txt. When it ends, read that file and send the lead the passed and failed counts for the iPhone UI tests.
- [ ] T-052 [blocked] Chat's system search field (UISearchBarTextField) measures 'Contrast nearly passed' in dark mode and is not addressed. Blocked on run 47040633621: decide then whether Chat replaces the system search bar as Digest did (D-25).
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-045 Still open, not started: T-001 to T-013, T-021, T-022, T-023, T-024, T-027 (Intel run 46977029603, Measure step; predates e22191b), T-040. See the older notes for each.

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
- `memory/`: notes committed and pushed to claude/v15-phone-ui-green in b2a6da2 and a second notes commit at L768 (memory-only, so no CI run started; run 47040633621 stayed queued).
- `AmikaPhoneUITests/LiteUITests.swift`: testSettingsOffersHerVoiceAndBargeIn scrolls up to 8 times until liteVoiceDownload and liteBargeIn exist; pushed in 260bb41.
- `AmikaPhoneUITests/FirstEveningUITests.swift`: the lead's file; line 59 uses map { $0.label } (72e6e27, merged in 54ebe5e).
- `AmikaPhoneUITests/AuditRules.swift`, `AmikaPhoneUITests/OnboardingUITests.swift`: audit settle raised 0.5 s to 1.2 s; Onboarding scrolls down before tapping Amika (af08741).
- `Shared/AmikaFace.swift`, `Shared/AmikaDesign.swift`, `Shared/AmikaComponents.swift`: 522110e fixes (sleeping 'z' hidden from accessibility, .amikaText style, StatusChip as HStack, scroll edges); not changed since.

## Done (recent)
- [x] T-043 Pushed 260bb41 on claude/v15-phone-ui-green (LiteUITests scroll fix). check_all.sh ALL PASSED: Bridge 2790 passed, 19 skipped; amika-brain 349 passed, 1 skipped; AmikaCore swift test passed.
- [x] Pushed 260bb41 while the lead's dispatched run 47039803356 (on 9ac9f9e) was queued; that run was cancelled. Told the lead.
- [x] Merged the lead again as 54ebe5e; check_all.sh passed on it. Run 47036494407 was cancelled by a push-triggered CI run on the same branch.
- [x] Run 47031433364 (af08741): the apple job's UI test target did not compile (FirstEveningUITests.swift:59), so 0 tests were measured. Fixed by the lead's 72e6e27.
- [x] Read the lead's run 47031428070 apple failures (LiteChat, PairingUITests, Chat search contrast, Digest clipped, Settings zero-frame contrast); reported to the lead.
- [x] T-049 mac-setup-c was merged by the lead as 7f1557a (lead commit 9e1398c: setup waits on her brain's readiness; Ollama settings on Intel kept across logins).
- [x] T-030 Lead's commit 9e1398c (merged as 'Lead: mac-setup-c 7f1557a merged ... Intel Talk time limit 30 s') set the Intel Talk time limit to 30 s, so the 10 s Bridge limit no longer applies on Intel. (L498)
- [x] T-050 Intel run 47023882878 on 7f1557a: launchctl setenv reached a launchd-started Ollama; brain ready 109 s after setup (F-setup-mac-01).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-033 (D-65) has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Run to watch: 47040633621 on 260bb41 (contains 9ac9f9e plus the LiteChat scroll fix). Its apple job is queued for a macOS runner. Pushes that change app code would cancel it (F-ci-16); memory-only pushes did not.
- Bridge tests: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/` from amika-watch-bridge/ (system python3 has no fastapi). Coverage gate: `--cov=bridge --cov=main --cov-fail-under=80` (ci.yml:72).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4). Run with run_in_background; a foreground run under timeout 115 is killed (Exit code 143).
- Before pushing the lead: `.github/scripts/check_all.sh` (F-ci-11).
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. iPhone 17 Pro Max on iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-phone-ui-green at 260bb41 (plus notes commits); claude/v15-design at af0b2bb0 (local HEAD a merge of origin/claude/epic-brown-wgr4lg, not pushed); claude/epic-brown-wgr4lg at 53eb4f0d; claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (also T-036)
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. amika-brain tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled or stale venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.

## Changed by the checks
- 2026-12-03: "[in progress] Watcher b3uts1jmk waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run4.txt. When…" became "[in progress] A new watcher, started after a container restart stopped b3uts1jmk, waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640…" (self-check, L759: "The container restarted and stopped the watcher I had on the run. I've started a new one; nothing was lost, because the run hasn't started yet.")
- 2026-12-03: "Lead: renumber D-73 in docs/DECISIONS.md if it collides, and tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/P…" became "State: Lead: tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResil…" (self-check, L468, L563: "Lead: renumber D-73 in docs/DECISIONS.md if it collides")
- 2026-12-03: "Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit. The lead's commit 9e1398c is titled 'Intel Talk time limit 30 s'; whether that settles this i…" became "Done: the lead set the Intel Talk time limit to 30 s (9e1398c, D-73), so the 10 s Bridge limit no longer applies on Intel." (self-check, L498, L559: "Intel Talk time limit 30 s")
- 2026-12-03: "[in progress] Read the apple job of ci.yml run 47021615176 on claude/v15-phone-ui-green (head 522110e, dispatched, pending on a macOS runner). A background watcher (bnfvtkl9p) writes its ci_summary to /tmp/claude-0/-home-user-Amika-Watch/3…" became "State: [in progress] Read the apple job of ci.yml run 47031433364 on claude/v15-phone-ui-green (head af08741, pending on a macOS runner). Run 47021615176 (522110e) had its apple job cancelled before any test ran, so it is not measured. A b…" (self-check, L589, L593: "The old run's apple job was cancelled before it ran any tests, as intended.")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s on the Mac; on Intel the lead set the Talk time limit to 30 s (9e1398c, D-73), so TALK_TIMEOUT_S=20 is no longer recommended." (self-check, L498, L559: "Intel Talk time limit 30 s")
- Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests; full gate `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`. Half-filled venv: `uv pip install -q --python…
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
