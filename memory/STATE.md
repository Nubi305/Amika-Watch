---
title: State
type: state
through: "2026-12-03T05:45:02.589Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I've made the lead's three changes, recorded them as decision D-048, and pushed them as 2ca3365 (check_all passed). Mac app run 47044805705 is queued; I'll report its counts and the measured ratios when it finishes.
- **Next action** (the librarian's reading at 2026-12-03 05:45): [in progress] Waiting on Mac app run 47044805705 (commit 2ca3365), started in background as bhvocvn66. Done: ContrastMeter in AmikaCore with 7 tests, measure_contrast.py with 6 tests, the medical note switched to primary text on the Mac, the desk window's hosting view labelled, D-048 recorded, check_all passed, and the push. Remaining: read the run's result, then report the counts and measured contrast ratios to the lead, who merges if the run is green.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-051 Lead: merge claude/v15-desktop-c (head 2ca3365) once Mac app run 47044805705 is green; the agent reports its counts and measured ratios to the lead for that merge.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-052 [in progress] Wait for Mac app run 47044805705 (2ca3365, queued). Background task bhvocvn66 writes to /tmp/claude-0/-home-user-Amika-Watch/da8cfe4e-1423-52da-9d7b-bc11c8ef4536/tasks/bhvocvn66.output when it completes. Then read the job log: count the passed tests and the AUDIT-IGNORED lines with their ratios.
- [ ] T-053 Report the counts and measured ratios to the lead. If any Mac test fails, fix it under D-048: a contrast finding under 4.5:1 is a colour fix on the Mac, not a skip.
- [ ] T-054 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add run 47044805705 and the D-048 audit rules once the result is known.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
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
- `AmikaMacUITests/MacAuditRules.swift`: new; D-048 rules for every Mac audit. 'Parent/Child mismatch' is skipped only on a frameless element or one in the title bar; 'Contrast failed' is skipped only at 4.5:1 or better, measured from the element's own screenshot; each skip is logged AUDIT-IGNORED (2ca3365).
- `AmikaCore/Sources/AmikaCore/ContrastMeter.swift` and `AmikaCore/Tests/AmikaCoreTests/ContrastMeterTests.swift`: new WCAG contrast meter from pixels; 7 tests pass (2ca3365).
- `.github/scripts/measure_contrast.py` and `.github/scripts/test_measure_contrast.py`: the same method for screenshots in CI logs; 6 tests pass (2ca3365).
- `Shared/CrisisCardView.swift`: MedicalNoteView uses primary text on macOS, because the note measured 4.08:1 in grey (2ca3365).
- `AmikaMac/MacDeskWindow.swift`: the desk's hosting view is labelled 'Amika on the desk' (2ca3365).
- `project.yml`: AmikaMacUITests depends on the AmikaCore package for ContrastMeter (2ca3365).
- `docs/MAC_APP.md`: still says 14 of 18 on 7ddce97 (210ec37); needs the run 47044805705 result.
- `memory/decisions.md`: D-048 saved for the Mac audit rules (L571).

## Done (recent)
- [x] T-049 Lead decided the Mac audit skips: recorded as D-048 and implemented in 2ca3365 (contrast measured from pixels; 'Parent/Child mismatch' skipped only on frameless or title-bar elements).
- [x] T-050 Desk hosting view labelled 'Amika on the desk'; medical note in primary text on the Mac; ContrastMeter added. check_all.sh ALL PASSED (scripts 187 passed; amika-brain 348 passed, 1 skipped; Bridge 2736 passed, 19 skipped). Pushed 8e6ec02..2ca3365 to claude/v15-desktop-c.
- [x] Mac app run 47044805705 queued at 2ca3365 (`inputs[ui_tests]=true`).
- [x] Mac app runs 47035176393 (65bd2a4), 47036877480 (07e697a) and 47039783714 (7ddce97) each reached 14 of 18; the four failures were Apple audits.
- [x] New: Mac app runs 47035176393 (65bd2a4) 14 of 18, 47036877480 (07e697a) 14 of 18, 47039783714 (7ddce97) 14 of 18. Pushed 07e697a (plain sidebar), 7ddce97 (Home chat, 'Conversation' label, hotkey line text) and docs and notes 210ec37 [skip ci]. check_all.sh ALL PASSED before each push. Final report sent to the lead and the user's summary given.
- [x] T-042 Mac app run 47023810620 (d6c9074) was read and reported (see T-048 and T-047).
- [x] T-048 Mac app run 47023810620 (d6c9074) read: completed failure, 4 passed, 14 failed. Causes: text queries timed out ('Failed to get matching snapshots: Timed out while evaluating UI query.'), the sidebar was off-screen, and audits flagged elements with no description.
- [x] T-043 Run 47023810620 still failed Mac UI tests, so the fix cycle ran: job log read (mac2.log), fixes committed in ad297db, check_all.sh passed, pushed to claude/v15-desktop-c (72890e1..ad297db), and mac-app.yml dispatched as run 47030663261 (13 of 18 passed).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Mac UI tests run on the GitHub macos-15 runner (1024x768 screen, macOS 15.8.2, Xcode 26.3), not the user's Mac. Run with `inputs[ui_tests]=true` by dispatching mac-app.yml on claude/v15-desktop-c.
- Measured ratios from run 47039783714's 700-px JPEG (`.github/scripts/measure_contrast.py`, same method as AmikaCore ContrastMeter): hotkey line 8.87:1; 'You: Good morning, Amika.' 6.89:1; 'You: care card test' 6.67:1; medical note 4.08:1 (under 4.5, so primary text on the Mac).
- Mac run history on claude/v15-desktop-c: 46990581324 (dc969d4) 1 of 18; 47023810620 (d6c9074) 4; 47030663261 (ad297db) 13; 47035176393 (65bd2a4) 14; 47036877480 (07e697a) 14; 47039783714 (7ddce97) 14; 47044805705 (2ca3365) queued.
- Local checks: `.github/scripts/check_all.sh` (grep its log with grep -a). Last full results on 2ca3365: scripts 187 passed; amika-brain 348 passed, 1 skipped; Bridge 2736 passed, 19 skipped; ALL PASSED.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19, all models on CPU. The user's Mac is a 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Still open, not on the lists: T-001 to T-013; T-024 (private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview); T-034 (read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs before reporting F-voice-02); T-035 (fix ScreensUITests.testWatchScreens: 'Listening...' label on talkStateLabel is not…
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.

## Changed by the checks
- 2026-12-03: "Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs." became "Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 47023755965 and amika-brain 47023755835 (on d6c9074) are the latest green runs." (self-check, L284, L292: "CI success / amika-brain success")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
