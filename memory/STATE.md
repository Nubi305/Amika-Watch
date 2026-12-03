---
title: State
type: state
through: "2026-12-03T07:50:51.994Z"
newest: 2026-12-03
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Streaming hang came back on the rerun, so the suite is still not green. I added the main-thread watchdog the lead asked for and started a run with it, 47061241966, which is still going. On the rerun (same commit adf9e4e, no code change), the `apple-watch` job again had 22 tests passing and 1 failing: - **Design:** passed on both the 40 mm Watch and the Ultra, as on the previous run. - **Streaming on the 40 mm Watch:** failed at the same line with the same message, the app's main thread busy for 30 s (`StreamingUITests.swift:33`). It hung on both tries, so it repeats. The lead asked for a…
- **Next action** (the librarian's reading at 2026-12-03 07:50): [in progress] Watchdog run 47061241966 on commit 6d4d166: the background wait (brgukbxq4) is polling its apple-watch job. Done: the hang repeated on the rerun of 47045202376, the watchdog is committed and pushed, and the lead has been sent the summary. Remaining: read the apple-watch counts and any WATCH-STALL lines from the job log, then send them to the lead, who decides whether to merge with the hang noted as known or to act on the stall data.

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
- [ ] T-056 Lead: read the WATCH-STALL result from run 47061241966 (on 6d4d166) and decide whether to merge claude/v15-watch-ui-green with the Streaming hang fixed or written up as a known issue; the merge waits on it.

## Next
- [ ] T-055 [in progress] Background task brgukbxq4 waits for the apple-watch job of run 47061241966 (on 6d4d166, dispatched by hand at L857), then prints its summary and the WATCH-STALL and Streaming lines to /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/tasks/brgukbxq4.output. When it finishes, send the lead the counts and the WATCH-STALL lines (promised at L862). If no WATCH-STALL lines appear, say so: the new ci.yml step may not have captured them. Do not push while the run is going.
- [ ] T-052 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-053 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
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
- `AmikaWatch/Interaction/MainStallWatch.swift`: new in 6d4d166. A watchdog for UI-test builds only (DEBUG and the `-AmikaStallWatch` launch argument). It pings the main queue every 250 ms and logs a WATCH-STALL line when main has not answered for over 1 s (how long, face state, talk state's case only, stream open, animation intervals). Written on Linux, so it is not compiled until a macOS run.
- `AmikaWatch/AmikaWatchApp.swift`: 6d4d166 adds one line that starts MainStallWatch after model.wireMoments().
- `AmikaWatchUITests/StreamingUITests.swift`: 6d4d166 launches the test with `-AmikaStallWatch` added to -AmikaUITest and -AmikaSeedStream.
- `.github/workflows/ci.yml`: 6d4d166 adds step 'Watch main-thread stalls (WATCH-STALL)' after the 40 mm UI tests. It runs `xcrun simctl spawn "$WATCH" log show` for WATCH-STALL, since app prints do not reach the job log. This is the lead's file; the lead was told.
- `AmikaWatchUITests/DesignUITests.swift`: adf9e4e. The Settings scroll helper scrollUntilHittable(_:_:in:drags:) takes the row's name from the caller, so a missed row no longer throws before the fallback. On a Crown miss it lists the Settings rows on screen and prints the hierarchy. Design passed on the 40 mm and the Ultra in runs 47045202376 (both attempts).
- `AmikaWatchUITests/ScreensUITests.swift`: from the lead's watch-screens version (f3a3dc94) in merge 48b6ec4. reach() calls CrownScroll.
- `AmikaWatchUITests/CrownScroll.swift`, `AmikaWatchUITests/FirstRunUITests.swift`: from earlier commits (3c16b02, f402ce6); merge clean with the lead's branch.
- `AmikaWatch/Views/WatchViews.swift`: not changed by us. Home's visibleHeight (lines 87-89) measures 82 on the Ultra. Sent to the design session; their file.
- `amika-brain/amika_brain/ollama.py`: wire_keep_alive sends keep_alive as a JSON number (8b26da9, pushed to claude/v15-mac-brain).

## Done (recent)
- [x] Rerun of run 47045202376 (attempt 2, same commit adf9e4e, L781): apple-watch 22 passed, 1 failed. Design passed on both sizes (Ultra 126.008 s). StreamingUITests.testAStreamedReplyShowsAsItArrives failed again at StreamingUITests.swift:33 after 55.905 s, the same 'process main thread busy for 30.0s'. So the hang repeats.
- [x] Pushed 6d4d166 (watchdog, see files) to claude/v15-watch-ui-green after check_all.sh ALL PASSED (Bridge 2790 passed, 19 skipped; AmikaCore ALL PASSED). It was pushed while run 47045202376 was still running, which cancelled that run's iPhone `apple` job (its apple-watch job had already finished). The iPhone counts of that run are not measured.
- [x] Dispatched ci.yml by hand on 6d4d166 as run 47061241966 (L857). The push run 47060999515 skipped apple-watch.
- [x] Sent the lead the rerun result and the watchdog plan (send_message delivered, L862). The lead had asked for a watchdog, not a longer timeout, if the hang came back (L764).
- [x] Pre-existing: adf9e4e (Settings scroll fix) pushed to claude/v15-watch-ui-green; run 47035232161 (a9c3f0e) had 23 passed, 1 failed (Design on Ultra); lead run 47031428070 (07e8d0d9) had 21 passed, 2 failed.
- [x] Run 47045202376 (adf9e4e) apple-watch: DesignUITests.testEveryWatchScreen passed on the 40 mm and the Ultra (Ultra 142.9 s), with no WATCH-SCROLL line, so the Crown reached 'Amika at :00' directly (L716, L719, L723).
- [x] Read run 47035232161 (a9c3f0e) apple-watch job: 23 passed, 1 failed (DesignUITests.testEveryWatchScreen on the Ultra; the Crown did not reach 'Amika at :00').
- [x] Merged origin/claude/epic-brown-wgr4lg (lead, 742c81d) into claude/v15-watch-ui-green as 48b6ec4; ScreensUITests conflict resolved with the lead's version plus CrownScroll.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-033 (D-65) has her never deny it (built and pushed); the user confirms or changes that.
- User: vision route V1 or V2 (D-06) (T-003).

## Key context
- Watch UI brief (docs/briefs/watch-ui-green.md, branch claude/v15-watch-ui-green, head 6d4d166): dispatch ci.yml by hand, one run at a time; no push while a run is going (a push cancels it); run .github/scripts/check_all.sh before each push (also F-ci-09)
- Dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/v15-watch-ui-green (F-ci-09). rerun-failed-jobs while a run is still going returns 403 `This workflow is already running` (F-ci-04).
- Run 47045202376 (adf9e4e): apple-watch 22 passed, 1 failed, twice (attempts 1 and 2): StreamingUITests.swift:33, 'process main thread busy for 30.0s', 56.183 s and 55.905 s (E56). Run 47035232161 (a9c3f0e): 23 passed, 1 failed (Design on Ultra). Lead run 47031428070 (07e8d0d9, without our branch): apple-watch 21 passed, 2 failed (FirstRunUITests.swift:77, DesignUITests.swift:119).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge.
- Branches: claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6; claude/v15-design at af0b2bb0; claude/v15-mac-setup-c (T-052/T-053); lead branch claude/epic-brown-wgr4lg at 742c81d; claude/v15-watch-ui-green at 6d4d166 (also T-036)
- Intel runner results are on the GitHub runner, not the user's Mac; label them so.
- Background outputs: bdx94jmot.output (mac-setup-c check, /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/), bn4pcc3gp.output (design swift and pytest, /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/), bg9a7smck (phone-brain CI), b0r8h80qi (run 47045202376 wait, rerun and apple-watch summary, under…
- Still open, not in next: T-001 M1 Bridge push and main fast-forward; T-002 M2 Swift app code; T-004 user runs docs/BUILD_ON_MAC.md; T-005 M2b Look with iPhone locked; T-006 M3 complication and hourly notifications; T-008 streaming; T-010 docs/SPEC_STATUS.md audit; T-011 avatar; T-012 round 3 reviews; T-007 after the usage reset (Dec 5 01:00 UTC); T-013 phone-wiring, onboarding, watch-screens,…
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
