---
title: State
type: state
through: "2026-12-03T03:57:06.586Z"
newest: 2026-12-03
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: None of my fixes has been tested on macOS yet. My first run (47021615176) waited in the queue, and its apple job was cancelled before any test ran. The new run, 47031433364 on af08741, is now waiting for a macOS runner. What changed since the first push: - **Lead merged:** my decision is now D-74, placed right after the lead's D-73 in `docs/DECISIONS.md`. The memory notes conflicted in the merge; I kept both sides' lines. - **Onboarding audit failures in the lead's run 47019368397:** the "Test Connection" contrast failures came on app code that passed in 47009983251, so I read them as the…
- **Next action** (the librarian's reading at 2026-12-03 03:57): [in progress] Waiting for the background watcher (task bndjp7foc) to report that the apple job of run 47031433364 on af08741 has finished. Done: lead merged as af08741 with my decision renumbered to D-74, pushed, Linux check_all.sh passed, and the lead was told. Remaining: read the summary the watcher writes to scratchpad run2.txt, then send the lead the apple passed and failed counts. Run 47021615176 was cancelled before any test ran, so none of the fixes has been measured on macOS yet.
- **Last step**: I flagged the STATE.md warning to the librarian. No one edited STATE.md by hand: my merges resolved notes conflicts by taking the lead's copy. The line it says is missing ("Settings scroll fix pushed as 3d6403fb") isn't in any commit of the file, so git can't restore it. I've committed the notes. The push waits for the test suites, which are still running.
- **Next action** (the librarian's reading at 2026-12-03 03:50): [in progress] Merging claude/v15-design: the STATE.md warning is flagged and the notes are committed; next, read the background test output (tasks/b42t5f83x.output) and push once the test suites pass, then report the missing "Settings scroll fix" line as unrecoverable from git.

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
- [ ] T-043 State: [in progress] Read the apple job of ci.yml run 47031433364 on claude/v15-phone-ui-green (head af08741, pending on a macOS runner). Run 47021615176 (522110e) had its apple job cancelled before any test ran, so it is not measured. A background watcher (bndjp7foc) writes its ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run2.txt. Report the run id and counts to the lead. Done when apple has no UI test failure, or each remaining failure is named with its cause.
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-051 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-049 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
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
- `docs/DECISIONS.md`: D-73 contrast row renumbered to D-74 in 180a3ed (the lead's D-73 is the Intel Talk time limit); merge af08741 put the D-74 row after the lead's D-73 row.
- `AmikaPhoneUITests/AuditRules.swift`: D-74 rule (renumbered in 180a3ed); audit settle before measuring raised from 0.5 s to 1.2 s in af08741, because the Onboarding 'Test Connection' contrast failed in lead run 47019368397 on unchanged code (cause not confirmed).
- `AmikaPhoneUITests/OnboardingUITests.swift`: before tapping 'Amika' after Delete All (about L251), swipes down until the minimized tab bar shows it (af08741).
- `memory/` (STATE.md, decisions.md, rules.md, ARCHIVE.md, findings/build.md, findings/mac.md and others): the lead's memory files merged into af08741; the conflicts were resolved with git merge-file --union, so both sides' lines are kept. Check the Done lines of memory/STATE.md.
- `Shared/AmikaFace.swift`, `Shared/AmikaDesign.swift`, `Shared/AmikaComponents.swift`: 522110e fixes (sleeping 'z' hidden from accessibility, .amikaText style, StatusChip as HStack, scroll edges).
- `AmikaPhone/Views/DigestWiringViews.swift`, `SettingsWiringViews.swift`, `PairingView.swift`, `CameraWiringViews.swift`, `ResilienceViews.swift`, `LabView.swift`, `PhoneViews.swift`: 522110e contrast, alert and text fixes.
- `AmikaPhone/Models/PhoneWiring.swift`, `AmikaPhone/Services/PhoneResilience.swift`: seeded-state fixes from 522110e (the -AmikaSeedCrisis chat is not saved; -AmikaUITestWatchLinkFailed keeps its status). (checked 2026-12-03: `AmikaPhone/Models/PhoneWiring.swift` exists on disk)
- `AmikaPhoneUITests/DesignUITests.swift`, `DynamicTypeUITests.swift`, `DeleteAllUITests.swift`, `OnboardingUITests.swift`, `CrisisUITests.swift`: longer scrolls and waits before the audit (522110e).

## Done (recent)
- [x] T-030 Lead's commit 9e1398c (merged as 'Lead: mac-setup-c 7f1557a merged ... Intel Talk time limit 30 s') set the Intel Talk time limit to 30 s, so the 10 s Bridge limit no longer applies on Intel. (L498)
- [x] T-049 mac-setup-c was merged by the lead as 7f1557a (lead commit 9e1398c: setup waits on her brain's readiness; Ollama settings on Intel kept across logins).
- [x] T-050 Intel run 47023882878 on 7f1557a: launchctl setenv reached a launchd-started Ollama; brain ready 109 s after setup (F-setup-mac-01).
- [x] Renumbered D-73 to D-74 in 180a3ed, merged the lead into claude/v15-phone-ui-green as af08741 and pushed it.
- [x] Onboarding fixes in af08741: audit settle 0.5 s to 1.2 s; the Settings-then-Amika tab tap scrolls up first (OnboardingUITests.swift about L251).
- [x] check_all.sh ALL PASSED on af08741: Bridge 2761 passed, 19 skipped; amika-brain 349 passed, 1 skipped; AmikaCore swift test passed.
- [x] Sent the lead the fix list (L595). Run 47021615176 (on 522110e) had its apple job cancelled before any test ran when af08741 was pushed; not measured.
- [x] (part 1) Pushed 522110e on claude/v15-phone-ui-green for the 19 failures of run 47009983251: contrast, Text clipped, Dynamic Type, reply alert, longer waits. `.github/scripts/check_all.sh` exited 0 (Bridge 2734 passed, 19 skipped; AmikaCore ALL PASSED). Dispatched ci.yml run 47021615176; lead messaged with the app-file list (L446).
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6); Bridge suite 2732 passed, amika-brain 348 passed; pushed.
- memory/: notes committed with [skip ci] (after the merge of origin/claude/epic-brown-wgr4lg, memory/ files taken from the lead with `git checkout --theirs`); a STATE.md Done line ('Settings scroll fix pushed as 3d6403fb') is in no commit and cannot be restored from git; flagged to the librarian
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: fittedAvatarSize now takes the screen height instead of the scroll view's visible height (c3abc055, local, not pushed)
- `AmikaWatch/Views/WatchViews.swift`: AmikaHomeView passes the WKInterfaceDevice screen height, once the time line is measured, as the height for her face (c3abc055)
- `AmikaWatchUITests/DesignUITests.swift`: scrolls Home with the Digital Crown first; checks a 240 pt+ screen keeps the 120 pt face; probe reports screen, timeTop, time and hint (c3abc055)
- `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; covers her brain's readiness from GET /api/evo/health, Ollama launchd settings, and the Intel workflow's launchd start and wait
- `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 via launchctl setenv plus run-once login item com.amika.ollama-env; TALK_TIMEOUT_S=20 on Intel (commit e7b3a4b, branch claude/v15-mac-setup-c); shellcheck clean
- `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, on-demand 'one Talk through the Bridge and her brain' step (continue-on-error)
- `docs/INSTALL.md`: Mac section gains Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'
- `memory/.records.jsonl`: modified in merge 106922e9; committed with the notes

## Done (recent)
- [x] Notes committed with [skip ci] after the merge; flagged to the librarian that STATE.md lost 8 Done lines in the merge (the agent took the lead's copy of the memory/ conflicts).
- [x] T-037 Both test runs passed (Swift 1,248; Bridge pytest 2,732 passed, 19 skipped); claude/v15-design was pushed at 315303d1 and the lead was told via send_message (delivered).
- [x] Pushed 315303d1 to claude/v15-design: Watch face check and Digital Crown scroll for the Home tests. Before c3abc055: swift 1248 passed; Bridge pytest 2732 passed, 19 skipped; .github/scripts 137 passed.
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-design (106922e9, local, not pushed); memory/ conflicts taken from the lead.
- [x] c3abc055 (local, not pushed): Watch Home sizes her face from the screen's height less where the time line ends.
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge 3ababe6); Bridge suite 2732 passed, amika-brain 348 passed; pushed. Intel run 47012242010 queued on 3ababe6 (other session).
- [x] keep_alive fix in 8b26da9: Ollama 0.40.19 answered HTTP 400 to the string "-1"; now a JSON number.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged as 53eb4f0d; regular CI run 47007130930 passed.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge turn limit is 10 s on the Mac; on Intel the lead set the Talk time limit to 30 s (9e1398c, D-73), so TALK_TIMEOUT_S=20 is no longer recommended.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled or stale venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.
- check_all.sh: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Run it before every push (F-ci-11).
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).

## Changed by the checks
- 2026-12-03: "Lead: renumber D-73 in docs/DECISIONS.md if it collides, and tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/P…" became "State: Lead: tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResil…" (self-check, L468, L563: "Lead: renumber D-73 in docs/DECISIONS.md if it collides")
- 2026-12-03: "Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit. The lead's commit 9e1398c is titled 'Intel Talk time limit 30 s'; whether that settles this i…" became "Done: the lead set the Intel Talk time limit to 30 s (9e1398c, D-73), so the 10 s Bridge limit no longer applies on Intel." (self-check, L498, L559: "Intel Talk time limit 30 s")
- 2026-12-03: "[in progress] Read the apple job of ci.yml run 47021615176 on claude/v15-phone-ui-green (head 522110e, dispatched, pending on a macOS runner). A background watcher (bnfvtkl9p) writes its ci_summary to /tmp/claude-0/-home-user-Amika-Watch/3…" became "State: [in progress] Read the apple job of ci.yml run 47031433364 on claude/v15-phone-ui-green (head af08741, pending on a macOS runner). Run 47021615176 (522110e) had its apple job cancelled before any test ran, so it is not measured. A b…" (self-check, L589, L593: "The old run's apple job was cancelled before it ran any tests, as intended.")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s on the Mac; on Intel the lead set the Talk time limit to 30 s (9e1398c, D-73), so TALK_TIMEOUT_S=20 is no longer recommended." (self-check, L498, L559: "Intel Talk time limit 30 s")
- Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests; full gate `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`. Half-filled venv: `uv pip install -q --python…
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm). Lead run 47019368397 left her face at the 72 pt floor on both Watches.
- Watch Home sizing: probe frame was 84 pt on both Watches (72 pt floor). The scroll-view approach gave 82 pt on the Ultra and 94 pt on the 40 mm (commit message c3abc055). Lead run 47019368397 showed the floor again.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec completed and was read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm; PhoneBrain.swift iPhone build error an…" (self-check, L2582: "findings from my dispatched run 47008121945 (on 7897cfec code), with fixes pushed.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
