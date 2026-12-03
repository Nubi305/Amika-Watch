---
title: State
type: state
through: "2026-12-03T04:15:03.165Z"
newest: 2026-12-03
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Watch UI suite is down to one failing test. On my last measured run (47026430634) the `apple-watch` job had 21 passing and only the Screens test failing. I've pushed a fix for that test, but it hasn't run yet: run 47033730425 is queued on 2c70acb. **What fixed the others (test files only, no app code changed):** - **Scrolling:** Home's first screen is now Amika's clock and face, so the tests' scroll drags started on her hold-to-talk area and never reached the buttons below. A new helper, `AmikaWatchUITests/CrownScroll.swift`, scrolls with the Digital Crown in small steps instead,…
- **Next action** (the librarian's reading at 2026-12-03 04:15): [in progress] Watch UI green on branch claude/v15-watch-ui-green: the Screens test fix is pushed at 2c70acb and CI run 47033730425 is queued on it. Waiting for its apple-watch job (background task bdbklcy7a) to finish, then reading which Watch UI tests pass or fail. Then fix anything left in the test files and send the final report to the lead.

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
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-052 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-053 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-054 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.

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
- `AmikaWatchUITests/ScreensUITests.swift`: reach() tries CrownScroll first; Sam Ortiz's row is reached with the Crown; the Settings check waits for 'Hourly Time Voice' instead of 'Always Listening' (2c70acb, pushed; run 47033730425 pending).
- `AmikaWatchUITests/CrownScroll.swift`: new shared helper that scrolls with the Digital Crown in small steps and turns back if it passes the target (3c16b02, pushed). Its Design Settings scroll passed on the Ultra in run 47026430634.
- `AmikaWatchUITests/DesignUITests.swift`: scrollUntilHittable tries CrownScroll first, then the old swipes and press-drags (3c16b02, pushed); passed in run 47026430634.
- `AmikaWatchUITests/FirstRunUITests.swift`: the Demo digest scroll turns the Digital Crown 6 times before swipes to reach 'Sarah Lee' (f402ce6, pushed); 'her canned line' passed in run 47026430634.
- `AmikaWatchUITests/StreamingUITests.swift`: the whole-reply wait is 60 s with a fresh match each time (f402ce6, pushed); passed on the last two runs, not proven stable.
- memory/ notes: commits 3001319 (local) and 5ea388f (pushed) hold note files only, kept out of code commits.
- `AmikaWatch/Views/WatchViews.swift`: not changed by us. Home's visibleHeight (onGeometryChange, lines 87-89) measures 82 on the Ultra, which keeps her face at its 72 pt floor. Sent to the design session; their file is theirs to change.
- `amika-brain/amika_brain/ollama.py`: wire_keep_alive sends keep_alive as a JSON number (-1 stays -1) (8b26da9, pushed to claude/v15-mac-brain).
- `.github/workflows/ci.yml`: log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines (pushed in 7897cfec).

## Done (recent)
- [x] Run 47026430634 apple-watch: 21 passed, 1 failed. FirstRun 'her canned line', DesignUITests testEveryWatchScreen (incl. the Ultra row via the Crown) and Streaming passed. ScreensUITests failed at line 118 (Sam Ortiz row) and line 176 ('Settings did not open').
- [x] 2c70acb pushed (ScreensUITests fix); push run 47032797723 skipped apple-watch, so run 47033730425 was dispatched by hand on 2c70acb. check_all.sh ALL PASSED before the push.
- [x] Progress report sent to the lead (session_01E2Fzvjg9MPV57DYBrUApSA, at L518); the face-size numbers were sent to the design session (session_01E2FzvnX6DPb6K5vsLoz2ea, at L445).
- [x] T-049 done: local check suite on 3c16b02 (task bxcn5lo9m) ALL PASSED: Bridge pytest 2734 passed, 19 skipped; AmikaCore swift test ALL PASSED.
- [x] T-050 called off: CI run 47024830115 (dispatched on 860aeb3) was cancelled while its apple-watch job was still queued, so it never ran the Watch UI tests.
- [x] T-051 done: 3c16b02 pushed to claude/v15-watch-ui-green (notes commit 5ea388f); CI run 47026430634 dispatched on 5ea388f.
- [x] (part) f402ce6, the Streaming and First Run UI test fixes, is pushed to claude/v15-watch-ui-green. Its push run 47023548238 skipped apple-watch.
- [x] Local check suite passed on f402ce6 (task bd0g0wp5k): Bridge pytest 2734 passed, 19 skipped; amika-brain 348 passed, 1 skipped; scripts 175 passed; AmikaCore ALL PASSED.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- User: vision route V1 or V2 (D-06) (T-003).

## Key context
- Watch UI brief (docs/briefs/watch-ui-green.md, branch claude/v15-watch-ui-green, created with git checkout -B from detached 2d4e4df): dispatch ci.yml by hand, one run at a time; no push while a run is going (a push cancels it); run .github/scripts/check_all.sh before each push. In shared Watch files change only what a failure needs.
- Push of f402ce6 ran CI 47023548238: changes, latency, bridge and install-lint succeeded; apple-watch and apple were skipped. Dispatched run 47024830115 on 860aeb3 is the first run that includes the apple-watch job for this work.
- Lead run 47019368397 apple-watch failures: FirstRunUITests.swift:77 'her canned line'; ScreensUITests testWatchScreens 'Tap to Talk cannot be tapped' and 'Settings did not open'; audit 'swipe left on Home opened the Digest: true' and 'scrolled after 130 ms: no input'; DesignUITests.swift:119 'missing Amika at :00 row' (voiceAtHourRow not reached, width 211 on the Ultra).
- AmikaWatch/Views/WatchViews.swift:315-321 holds the Settings rows: alwaysListeningRow (315), voiceAtHourRow 'Amika at :00' (317), labLink (321).
- Decoding a CI log's screenshots: `python3 .github/scripts/screens_from_log.py $S/w2.log $S/w2` (the transcript's $S is the session scratchpad).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.

## Changed by the checks
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
