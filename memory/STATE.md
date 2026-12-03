---
title: State
type: state
through: "2026-12-03T05:48:14.669Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Watch UI tests are not green yet. In the last finished CI run (47035232161), the `apple-watch` job had 23 tests passing and 1 failing. I've pushed a fix and started a new run, 47045202376, which is still going. - **Passed (measured):** FirstRun, Streaming, Screens (40 mm), and Design on the 40 mm Watch. - **Failed:** the Design test on the Ultra (`DesignUITests.testEveryWatchScreen`). Scrolling with the Digital Crown did not reach Settings > "Amika at :00". My own log line then read that row's name while the row didn't exist, and the error stopped the test before the swipe fallback ran…
- **Next action** (the librarian's reading at 2026-12-03 05:48): [in progress] Waiting on CI run 47045202376 (commit adf9e4e) for its apple-watch job to complete, running in background as btsk55xa4. Done so far: the DesignUITests.swift scroll fix is committed and pushed, check_all passed, and the lead got the run-47035232161 report. Remaining: read the apple-watch summary, send the lead the pass and fail counts, and if Design still fails on the Ultra, use the new WATCH-SCROLL and hierarchy log lines to find the cause before changing anything else.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit (T-030).
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet (T-031).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-055 [in progress] Read the apple-watch job of run 47045202376 (dispatched on adf9e4e, claude/v15-watch-ui-green). Its output is in background task btsk55xa4 at /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/tasks/btsk55xa4.output. Send the lead its pass and fail counts. If DesignUITests fails on the Ultra, read the WATCH-SCROLL and WATCH-HIERARCHY lines first; fix only the test files it needs, run .github/scripts/check_all.sh, then push.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-052 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-053 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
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
- `AmikaWatchUITests/DesignUITests.swift`: commit adf9e4e (pushed to claude/v15-watch-ui-green). The Settings scroll helper scrollUntilHittable(_:_:in:drags:) now takes the row's name from the caller, so a missed row no longer throws before the fallback. On a Crown miss it lists the Settings rows on screen and prints the hierarchy. The fallback is short leading-edge drags toward the list's end and…
- `AmikaWatchUITests/ScreensUITests.swift`: taken from the lead's watch-screens version (f3a3dc94) in merge 48b6ec4. Its reach() calls CrownScroll; Sam Ortiz's row and About > Version are reached with the Crown; Settings is checked by its first row 'Hourly Time Voice'.
- `AmikaWatchUITests/CrownScroll.swift`, `AmikaWatchUITests/FirstRunUITests.swift`, `AmikaWatchUITests/StreamingUITests.swift`: from earlier commits (3c16b02, f402ce6); the lead reports they merge clean with the lead's branch.
- `memory/STATE.md`: notes commits 48b6ec4 (merge), a9c3f0e, 2f327dc, 69d5b9f on claude/v15-watch-ui-green.
- `AmikaWatch/Views/WatchViews.swift`: not changed by us. Home's visibleHeight (lines 87-89) measures 82 on the Ultra, which keeps her face at its 72 pt floor. Sent to the design session; their file is theirs to change.
- `amika-brain/amika_brain/ollama.py`: wire_keep_alive sends keep_alive as a JSON number (8b26da9, pushed to claude/v15-mac-brain).

## Done (recent)
- [x] Read run 47035232161 (a9c3f0e) apple-watch job: 23 passed, 1 failed. The failure was DesignUITests.testEveryWatchScreen on the Ultra; the Crown did not reach 'Amika at :00'.
- [x] Fixed the DesignUITests scroll helper and pushed adf9e4e to claude/v15-watch-ui-green. check_all.sh ALL PASSED before the push (Bridge 2790 passed, 19 skipped; AmikaCore ALL PASSED).
- [x] Dispatched run 47045202376 on adf9e4e; told the lead the run 47035232161 result and the fix (send_message delivered).
- [x] Merged origin/claude/epic-brown-wgr4lg (lead, 742c81d) into claude/v15-watch-ui-green as 48b6ec4; ScreensUITests conflict resolved with the lead's version plus CrownScroll.
- [x] Run 47026430634 (5ea388f): 21 passed, 1 failed (ScreensUITests); the Screens failures were fixed in 2c70acb and merged in 48b6ec4.
- [x] Cancelled queued run 47033730425 (on 2c70acb, pre-merge) before it ran.
- [x] Lead run 47031428070 (07e8d0d9, without our branch): apple-watch 21 passed, 2 failed (FirstRunUITests.swift:77, DesignUITests.swift:119). Its ScreensUITests passed with watch-screens' version.
- [x] T-049 done: local check suite on 3c16b02 ALL PASSED (Bridge pytest 2734 passed, 19 skipped; AmikaCore swift test ALL PASSED).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-033 (D-65) has her never deny it (built and pushed); the user confirms or changes that.
- User: vision route V1 or V2 (D-06) (T-003).

## Key context
- Watch UI brief (docs/briefs/watch-ui-green.md, branch claude/v15-watch-ui-green): dispatch ci.yml by hand, one run at a time; no push while a run is going (a push cancels it); run .github/scripts/check_all.sh before each push. Dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/v15-watch-ui-green (unverified) (F-ci-09).
- Run 47035232161 (a9c3f0e): apple-watch 23 passed, 1 failed (Design on Ultra). Ultra face measured 'face 72 visible 82 time 32 hint 19' (floor 72 pt, not measured fixed).
- Lead run 47031428070 (07e8d0d9, without our branch): apple-watch 21 passed, 2 failed (FirstRunUITests.swift:77, DesignUITests.swift:119).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branches: claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6; claude/v15-design at af0b2bb0; claude/v15-mac-setup-c (T-052/T-053); lead branch claude/epic-brown-wgr4lg at 742c81d (also T-036)
- Intel runner results are on the GitHub runner, not the user's Mac; label them so.
- Background outputs: bdx94jmot.output (mac-setup-c check, under /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/), bn4pcc3gp.output (design swift and pytest, under /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/), bg9a7smck (phone-brain CI), btsk55xa4 (run 47045202376 apple-watch).
- Still open in older notes, not on this list: T-023 review and merge desktop, ci-guards, art-proof, seams, character, presence, motion; T-024 private art, one preview to the user; T-001 to T-013; T-034 read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.

## Changed by the checks
- 2026-12-03: "watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable)." was dropped (self-check, L607: "ScreensUITests PASSED with watch-screens' version.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
