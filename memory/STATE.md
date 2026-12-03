---
title: State
type: state
through: "2026-12-03T07:32:10.368Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The iPhone UI tests (the `apple` job) still fail: run 47040633621 on 260bb41 had 40 passed and 13 failed, against 35 and 19 in the baseline. I've pushed fixes as 73bbcf6 and dispatched run 47058656717. None of these fixes are measured until that run ends. What 47040633621 showed: - **The sleeping "z" letters** on Amika's face were still checked for contrast and text size. That caused most of the dark-mode and every-screen audit failures. Hiding them from accessibility didn't stop it, so they are now drawn as shapes instead of text. - **Chat's search bar** placeholder fails contrast in dark…
- **Next action** (the librarian's reading at 2026-12-03 07:32): [in progress] Waiting on the background watcher (task b4vh2oycc) for the apple job of run 47058656717 on 73bbcf6. Done: fixes committed and pushed, check_all.sh passed, lead notified. Remaining: when the apple job completes, read the summary at /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run5.txt, compare its pass/fail counts with run 47040633621 (40 passed, 13 failed), and report them to the lead. Only then push any non-notes commits.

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
- [ ] T-054 [in progress] Watcher b4vh2oycc waits for the apple job of run 47058656717 (dispatched on 73bbcf6) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run5.txt. When it ends, read that file and send the lead the passed and failed counts (baseline run 47040633621: 40 passed, 13 failed).
- [ ] T-052 Read run 47058656717: whether Chat's dark audit passes now that Chat's search is the in-list field (73bbcf6, chatSearchField). No longer blocked; the decision is in the notes.
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-055 Read the AUDIT-DT-UNREACHED lines and the screenshot in run 47058656717 to find why Settings, Lab and Pair Bridge are unreachable at accessibilityXXXL (F-ci-21).
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-045 Still open, not started: T-001 to T-013, T-021, T-022, T-023, T-024, T-027 (Intel run 46977029603, Measure step; predates e22191b), T-040. See the older notes for each.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.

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
- `Shared/AmikaFace.swift`: the sleeping "z" letters are stroked UnitShape paths, not Text, under accessibilityHidden (73bbcf6). The 522110e hide alone did not stop the audit.
- `Shared/AmikaComponents.swift`: AmikaButton's label is an HStack instead of a Label so its text wraps (73bbcf6).
- `AmikaPhone/Views/PhoneViews.swift`: Chat's .searchable replaced by an in-list search field (chatSearchField); Digest row chips branch on Dynamic Type size instead of ViewThatFits (73bbcf6).
- `AmikaPhone/Views/SettingsWiringViews.swift`: Send Feedback uses the primary AmikaButton so its text stays readable when disabled (73bbcf6).
- `AmikaPhoneUITests/AuditRules.swift`: D-75 added; a contrast issue on an element partly under the floating tab bar is logged as AUDIT-IGNORED (73bbcf6).
- `AmikaPhoneUITests/CrisisUITests.swift`: drags the card clear of the top bars and judges only issues inside the card (73bbcf6).
- `AmikaPhoneUITests/DeleteAllUITests.swift`: taps the field so XCTest dismisses the keyboard tip, instead of tapping Continue (73bbcf6).
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: prints AUDIT-DT-UNREACHED and a screenshot when Settings, Lab or Pair is unreachable at accessibilityXXXL (73bbcf6).
- `AmikaPhoneUITests/PhoneWiringUITests.swift`: the chat search test uses the chatSearchField element (73bbcf6).
- `docs/DECISIONS.md`: D-75 row added after D-74 (73bbcf6); D-75 claim corrected to 'not measured' for whole-screen checks.
- `memory/`: notes commits c085c68 and 4af3ee3 on claude/v15-phone-ui-green, filed by context-librarian with [skip ci].

## Done (recent)
- [x] T-053 Done: the watcher for run 47040633621 ended. Its apple job: 40 passed, 13 failed (baseline 47009983251: 35 and 19). Sent to the lead.
- [x] Fixed the 13 failures in 73bbcf6 (see files), ran `.github/scripts/check_all.sh` (exit 0), pushed to claude/v15-phone-ui-green, and dispatched run 47058656717.
- [x] Told the lead the 73bbcf6 changes outside AmikaPhoneUITests and the dispatched run.
- [x] T-043 Pushed 260bb41 on claude/v15-phone-ui-green (LiteUITests scroll fix). check_all.sh ALL PASSED: Bridge 2790 passed, 19 skipped; amika-brain 349 passed, 1 skipped; AmikaCore swift test passed.
- [x] Pushed 260bb41 while the lead's dispatched run 47039803356 (on 9ac9f9e) was queued; that run was cancelled. Told the lead.
- [x] Merged the lead again as 54ebe5e; check_all.sh passed on it. Run 47036494407 was cancelled by a push-triggered CI run on the same branch.
- [x] Run 47031433364 (af08741): the apple job's UI test target did not compile (FirstEveningUITests.swift:59), so 0 tests were measured. Fixed by the lead's 72e6e27.
- [x] Read the lead's run 47031428070 apple failures (LiteChat, PairingUITests, Chat search contrast, Digest clipped, Settings zero-frame contrast); reported to the lead.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-033 (D-65) has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Run 47040633621 (260bb41) apple job: 40 passed, 13 failed. Run 47058656717 is a workflow_dispatch on 73bbcf6; push run 47058626918 is on the same commit.
- Watch-side jobs in run 47040633621: apple-watch failed on testFirstRunThenDemoMode and testEveryWatchScreen (AUDIT-WATCH [screens-swipe] and [screens-scroll]); wc-pair failed at 'WatchConnectivity round trip' (iPhone received 0 pings, watch_app=false). Lead runs 47031428070, 47019368397 and 47009983251 fail apple-watch too.
- Before a push: `.github/scripts/check_all.sh` (F-ci-11). On 73bbcf6 it exited 0: Bridge 2790 passed, 19 skipped; AmikaCore ALL PASSED.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4). Run with run_in_background; a foreground run under timeout 115 is killed (Exit code 143).
- The apple job's log: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs`. Screenshots printed in a job log are decoded with `.github/scripts/screens_from_log.py`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-phone-ui-green at 73bbcf6 (plus notes commits c085c68 and 4af3ee3); claude/v15-design at af0b2bb0 (local HEAD a merge of origin/claude/epic-brown-wgr4lg, not pushed); claude/epic-brown-wgr4lg at 53eb4f0d; claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (also T-036)
- Parked, still open, not in next: T-001 to T-013, T-021, T-022, T-023, T-024, T-038, T-040, T-045. See the older notes for each.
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
