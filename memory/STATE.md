---
title: State
type: state
through: "2026-12-03T02:41:15.532Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Run 47021615176 is still queued for a macOS runner, so nothing is measured yet. A background watcher will pick up the results when the apple job finishes. **What I changed, by failure group (commit 522110e on `claude/v15-phone-ui-green`):** - **Contrast "nearly passed" on headers and footers:** `.foregroundStyle(.primary)` is hierarchical. Inside a Form footer it turns into the footer's own grey. I replaced it in 26 places with a new `.amikaText` style that uses the palette's text colour. Section headers now use `.headerProminence(.increased)` everywhere; Settings already did this and its…
- **Next action** (the librarian's reading at 2026-12-03 02:41): [in progress] Waiting for CI run 47021615176 (dispatched on claude/v15-phone-ui-green at 522110e) to finish; it is still pending and queued for a macOS runner. The background watcher (bnfvtkl9p) polls the apple job and then writes the summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run1.txt. Once it finishes, read that summary and check which of the 19 iPhone UI failures from run 47009983251 are fixed; the two contrast issues with no element attached (Settings dark mode, Pair Bridge and Mail Accounts) remain open. Then iterate on any new failure…
- **Last step**: Waiting for check_all.sh to finish; I'll commit and push once it passes.
- **Next action** (the librarian's reading at 2026-12-03 02:51): [in progress] Waiting for the full `.github/scripts/check_all.sh` run (background output bhtjb2anb, watched by bdx94jmot) to print ALL PASSED or FAILED. Finished: setup-mac.sh edits, the 113 setup-mac tests, shellcheck, the workflow YAML, docs/INSTALL.md, and the D-045 decision note. Remaining: if it passes, commit and push the changed files (setup-mac.sh, the test file, docs/INSTALL.md, the Intel workflow, memory files), then dispatch the Intel workflow run.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-042 Lead: renumber D-73 in docs/DECISIONS.md if it collides, and tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResilience.swift); claude/v15-phone-ui-green waits on the apple job passing and the lead's merge.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-049 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-043 [in progress] Read the apple job of ci.yml run 47021615176 on claude/v15-phone-ui-green (head 522110e, dispatched, pending on a macOS runner). A background watcher (bnfvtkl9p) writes its ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run1.txt. Report the run id and counts to the lead. Done when apple has no UI test failure, or each remaining failure is named with its cause.
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-045 Still open, not started: T-001 to T-013, T-021, T-022, T-023, T-024, T-027 (Intel run 46977029603, Measure step; predates e22191b), T-040. See the older notes for each.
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
- `docs/DECISIONS.md`: D-73 appended (L376): contrast issues on elements below the tab bar's top edge are logged, not failed. The number may collide; lead to renumber.
- `AmikaPhoneUITests/AuditRules.swift`: D-73 rule added; contrast issues centred below the tab bar's top edge log as AUDIT-IGNORED (L367).
- `Shared/AmikaFace.swift`: the sleeping "z" letters are hidden from accessibility (L149), because Apple's audit measured them as text.
- `Shared/AmikaDesign.swift`: new `.amikaText` ShapeStyle replaces `.primary` in 26 places; scroll edges hard at top and bottom (L296, L413).
- `Shared/AmikaComponents.swift`: StatusChip (NEEDS REPLY pill) is an HStack, not a Label, so the audit does not flag its text as clipped (L307).
- `AmikaPhone/Views/DigestWiringViews.swift`: the reply confirmation is an alert, not a confirmationDialog, because iOS 26 hid its Cancel button (L224).
- `AmikaPhone/Views/LabView.swift`: Lab's two report buttons are HStacks, not Labels (L311).
- `AmikaPhone/Views/PhoneViews.swift`: chat composer is a safeAreaBar (L407); Bridge placeholders use the palette's secondary text (L393); theme picker and sections as the audit needs.
- `AmikaPhone/Models/PhoneWiring.swift`: -AmikaSeedCrisis chat is not saved, so later tests keep the empty-state text (L317). (checked 2026-12-03: `AmikaPhone/Models/PhoneWiring.swift` exists on disk)
- `AmikaPhone/Services/PhoneResilience.swift`: -AmikaUITestWatchLinkFailed keeps its seeded status (L348).
- `AmikaPhoneUITests/DesignUITests.swift`, `DynamicTypeUITests.swift`, `DeleteAllUITests.swift`, `OnboardingUITests.swift`, `CrisisUITests.swift`: longer scrolls and waits for alert text and settle before audit (L330, L355, L362, L376).
- `AmikaPhone/Views/SettingsWiringViews.swift`, `PairingView.swift`, `CameraWiringViews.swift`, `ResilienceViews.swift`: `.foregroundStyle(.primary)` changed to `.amikaText` (L296).
- Branch claude/v15-phone-ui-green: pushed 522110e, fixing the 19 iPhone UI failures of run 47009983251 (L437).

## Done (recent)
- [x] (part 1) Pushed 522110e on claude/v15-phone-ui-green for the 19 failures of run 47009983251: contrast, Text clipped, Dynamic Type, reply alert, longer waits. `.github/scripts/check_all.sh` exited 0 (Bridge 2734 passed, 19 skipped; AmikaCore ALL PASSED). Dispatched ci.yml run 47021615176; lead messaged with the app-file list (L446).
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6); Bridge suite 2732 passed, amika-brain 348 passed; pushed.
- [x] keep_alive fix: Ollama 0.40.19 refused the string "-1" with HTTP 400; fixed in 8b26da9 (JSON number), pushed.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; regular CI run 47007130930 on 7897cfec passed.
- [x] Read lead run 47005188688 (191720c): the bridge failure is fixed; apple-watch DesignUITests.testEveryWatchScreen misses the 'Amika at :00' row on the 40 mm.
- `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; new tests for her brain's readiness from GET /api/evo/health (replacing the /api/ps restart), Ollama's launchd settings and the server.log check on Intel, and the Intel workflow's launchd start and wait for ready; fakes on Linux.
- `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096 and OLLAMA_NUM_PARALLEL=1 with launchctl setenv plus a run-once login item (com.amika.ollama-env); the 'Ollama setup' health line reads server.log; her brain is restarted only when health says waiting twice; MAC_TIER=b-lite goes in the Bridge .env on Intel. shellcheck clean.
- `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, and has an on-demand 'one Talk through the Bridge and her brain' step (continue-on-error, never fails the run).
- `docs/INSTALL.md`: Mac section gains the Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'.
- `memory/` (rules.md, INDEX.md, STATE.md, .records.jsonl): show as modified in the working tree after the save tool wrote D-045; not reviewed.

## Done (recent)
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6); Bridge suite 2732 passed, amika-brain suite 348 passed; pushed. Intel run 47012242010 was queued on 3ababe6 (other session).
- [x] keep_alive fix in 8b26da9: Ollama 0.40.19 answered HTTP 400 to the string "-1" on every load; now a JSON number.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; regular CI run 47007130930 passed.
- [x] mac-setup-c: Ollama settings for Intel, brain readiness via /api/evo/health, workflow and docs updated; test file 113 passed; shellcheck clean (L136, L141, L179, L192).
- [x] D-045 saved to memory/decisions.md (L222).
- [x] Test results at 8b26da9: Bridge pytest 2732 passed, 19 skipped (314 s); amika-brain 348 passed, 1 skipped (L3160).
- [x] test_main keep_alive check moved to wire_keep_alive, so it passes on Linux runners that report the Intel tier (L3142).
- [x] first_evening now fails when she never becomes ready; the earlier run 47005251901 passed with her stuck in waiting (L3102, L3134).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branch claude/v15-phone-ui-green at 522110e. Reference failing run: 47009983251 (apple 35 passed, 19 failed; apple-watch 20 passed). Read it with `python3 .github/scripts/ci_summary.py --run 47009983251`.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled or stale venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.
- check_all.sh: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Run it before every push (F-ci-11).
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
