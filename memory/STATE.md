---
title: State
type: state
through: "2026-12-03T21:58:15.042Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The uncommitted change was a project-notes file. I committed and pushed it with [skip ci], so no CI run started. Nothing on the branch is left uncommitted or unpushed. I'm still standing by for the lead's report on its deciding iPhone test run (47208824525).

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-102 Lead: send the apple job result of its deciding iPhone run 47208824525 (on 252e920d, holds c6485528 and trust-care but not bf274315); nothing further on the iPhone test fixes is checked until it reports.
- [ ] T-076 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-077 State: Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against the lead's next ci.yml run once its apple job reports; run 47162100197 was cancelled while queued and never got a macOS runner. The crisis-row conditions (filled rounded shape, 44 pt minimum, .isButton trait) were met on run 47091853132's screenshot and the 44 pt test (also T-076).
- [ ] T-096 Lead: decide whether to widen D-122 from the AUDIT-STRADDLE evidence; the lead said it will send the result of its next macOS run.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-097 [blocked] follow-up: wait for the lead's apple result of run 47208824525 before changing any iPhone test further; then act on its failures in the two new tests (AliveBlinkUITests.testHerHeadMovesOnHerShoulders, CrisisUITests.testCrisisCardShowsBesideHerReplyAndPassesTheAudit) if they still fail.
- [ ] T-086 [blocked] Once a macOS run gets a runner, read: the DynamicType duration against the lead's 400 s line; testDemoModeBannerLeavesEveryTitleVisible; Pair Bridge 'Text clipped' ('No camera on this device', frame y 486) in the 'fullres-audit-pair-bridge' screenshot at default size; Settings contrast with no element named (light and dark) and the Debug Info and thread evidence; whether the four…
- [ ] T-094 Read the failures not yet touched in the lead's runs: iPhone DesignUITests.testAccessibilityAuditInDarkMode (Settings 'Contrast failed' with no element named, as T-044); LookUITests.testAccessibilityAuditOnEveryScreen; confirm apple-watch StreamingUITests.testAStreamedReplyShowsAsItArrives stays green.
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-069 [next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-023 Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1).
- [ ] T-073 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-074 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-072 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-068 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-045 Still open, not started: T-001 to T-013, T-021, T-022, T-023, T-024, T-027 (Intel run 46977029603, Measure step; predates e22191b), T-040. See the older notes for each.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-044 Find the cause of the contrast issues with no element named: Settings (light and dark) and Debug Info. Mail Accounts' likely cause (the system-red Disconnect buttons) is changed to the palette's danger colour, not yet measured. The 522110e fixes for the Settings and Debug issues are guesses, not confirmed.
- [ ] T-055 Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run. Run 47125869466 (805b938) was cancelled before it ran, so the duration is still to be measured in run 47162100197 (03fbedf).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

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
- `memory/.records.jsonl`: modified in the notes; committed and pushed with [skip ci] on claude/v15-phone-ui-green (L2986), so no CI run started.
- `memory/` notes: committed and pushed with [skip ci] on claude/v15-phone-ui-green (L2965). Before committing memory/ files, check `git diff HEAD~1 HEAD -- memory/STATE.md`.
- `AmikaPhoneUITests/CrisisUITests.swift`: the Crisis audit runs the contrast check alone first, then the other checks, and prints a MOVED line when her reply or card shifts; a text counts as judged only if it stayed in the band through both (bf274315, pushed in 7a026934).
- `AmikaPhoneUITests/AliveBlinkUITests.swift`: a launch(app) helper retries once only on the exact `Failed to get launch progress` error on a cold first launch, and prints AUDIT-RETRY [launch] (bf274315, pushed in 7a026934). The lead accepted it as narrow.
- `AmikaPhoneUITests/AuditRules.swift`, `AmikaPhoneUITests/LabUITests.swift`, `AmikaPhoneUITests/LookUITests.swift`, `AmikaPhoneUITests/DesignUITests.swift`, `AmikaPhoneUITests/PhoneWiringUITests.swift`: AUDIT-STRADDLE recheck after an element-less contrast issue (pushed in e4e1b397).
- `AmikaPhone/Views/DigestWiringViews.swift`, `AmikaPhoneUITests/PairingUITests.swift`, `AmikaPhoneUITests/DynamicTypeUITests.swift` (unverified), `AmikaPhoneUITests/DeleteAllUITests.swift` (unverified): fixes for lead run 47172303568's failures (pushed in 86feb41d).
- `memory/ARCHIVE.md`: merge conflict with the lead's 7eae4e29; the lead's side was taken (7a026934).

## Done (recent)
- [x] Read lead run 47190752670 (8cc58d15): apple 17 failed / 40 passed, apple-watch success; AliveBlinkUITests.testHerHeadMovesOnHerShoulders and CrisisUITests.testCrisisCardShowsBesideHerReplyAndPassesTheAudit are the two new failures; Onboarding fresh install and PhoneLab audit now pass.
- [x] T-093 Pushed 7a026934 to claude/v15-phone-ui-green with [skip ci]: merged lead 7eae4e29, plus bf274315 (Crisis audit order, AliveBlink launch retry). check_all ALL PASSED. The lead merged it as 2197acc3 and said the single text-matched launch retry is fine, kept narrow. Deciding run 47208824525 on 252e920d does not hold bf274315 or 7a026934 (also R-003, D-098, R-010)
- [x] Notes committed and pushed with [skip ci] on claude/v15-phone-ui-green at the end of the session (L2965, L2986); the branch matches origin with nothing uncommitted.
- [x] Pushed e4e1b397 earlier: merge ddcae0be (lead 8cc58d15), notes, and the AUDIT-STRADDLE commit (D-142); the lead merged it as c6485528.
- [x] Lead's cross-session reply: e4e1b397 is merged into the lead as c6485528. The agent's D-140 became D-142 on the lead, so D-142 is the AUDIT-STRADDLE decision here.
- [x] Merged the lead's later code (origin/claude/epic-brown-wgr4lg) into claude/v15-phone-ui-green. check_all ALL PASSED (1429 AmikaCore tests). Pushed head 31c72d9c with [skip ci]; the tree is clean and matches origin. This closes the earlier 'not merged yet' item for the lead's 17eff9b3 renumbering.
- [x] Pushed 86feb41d to claude/v15-phone-ui-green with [skip ci], after check_all bhk5h0s5e ALL PASSED (3452 Bridge passed, 19 skipped; AmikaCore 1424 tests in 229 suites). Sent the lead the head and the expected-gone list; none of it measured yet (T-089, T-093).
- [x] Pushed notes commit d8feb9d2 with [skip ci]. Deleted the backup trigger trig_0127DagKVL3cimUcCqYVwW5r, no longer needed.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Lead: is the two-audit crisis test (D-076 revised) enough for the lead's ask that her reply be audited? No answer yet.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not yet decided (T-057).

## Key context
- Branch claude/v15-phone-ui-green: 7a026934 is on origin and merged by the lead as 2197acc3; the lead's earlier merged head was c6485528; the working tree was clean after the notes pushes at L2965 and L2986.
- Lead run 47208824525 was dispatched by the lead on 252e920d; it holds c6485528 and trust-care but not bf274315 or 7a026934.
- Lead run 47190752670 apple job log: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs`, saved as /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/lead2.log; screenshots in /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/shots2 (50 images, made with `python3 -I .github/scripts/screens_from_log.py`).
- Run check_all with PATH=/opt/swift/usr/bin:$PATH in front of `.github/scripts/check_all.sh`, in the background, output to a scratchpad log. Read the result with grep -a for ALL PASSED. Do not start a second copy.
- Push rules: R-010 (do not push while a macOS run is in progress); R-011 (intermediate pushes carry [skip ci]; dispatch ci.yml only for a deciding run); D-098 (while runners are jammed, the lead's ci.yml run is the deciding run; do not dispatch ci.yml).
- Lead run summary: `python3 .github/scripts/ci_summary.py --run 47172303568` (the lead's earlier failed run, 17 failed / 40 passed on the apple job).
- Swift on this Linux PC: run it as `PATH=/opt/swift/usr/bin:$PATH` in front of the command, in the background; a foreground run is killed at 115 s.
- Runs 9 to 11: 47106182574 (b0737e4) passed DynamicTypeUITests at 1243 s; 47125869466 (805b938) was cancelled by GitHub with no runner; 47162100197 (03fbedf) was cancelled at the lead's request while queued.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Pinned goal is unchanged; the librarian does not change it.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against run 47162100197 once it ends; the crisis-row conditions (filled rounded shape, 44 pt minimum, .isButton trait) were met on run 47091853132's screenshot and the 44 pt t…" became "State: Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against the lead's next ci.yml run once its apple job reports; run 47162100197 was cancelled while queued and never got a macOS runner. The crisis-row conditions (fille…" (self-check, L2430, L2428: "run 11 (47162100197) cancelled. Its apple and apple-watch jobs show completed/cancelled and never got a runner")
- 2026-12-03: "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run,…" became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run.…" (self-check, L2378, L2385: "The job was not acquired by Runner of type hosted even after multiple attempts")
- 2026-12-03: "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left mar…" became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run,…" (self-check, L2154, L2168, L2252: "UITests.DynamicTypeUITests testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize]' passed (1242.877")
- 2026-12-03: "Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed." became "Find the cause of the contrast issues with no element named: Settings (light and dark) and Debug Info. Mail Accounts' likely cause (the system-red Disconnect buttons) is changed to the palette's danger colour, not yet measured. The 522110e…" (self-check, L1774, L1855: "Mail Accounts has a clear cause: the Disconnect buttons use the system red.")
- 2026-12-03: "Read run 47058656717: whether Chat's dark audit passes now that Chat's search is the in-list field (73bbcf6, chatSearchField). No longer blocked; the decision is in the notes." was dropped (self-check, L1891: "Chat empty state: passes now in light and dark.")
- 2026-12-03: "Read the AUDIT-DT-UNREACHED lines and the screenshot in run 47058656717 to find why Settings, Lab and Pair Bridge are unreachable at accessibilityXXXL (F-ci-21)." became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left mar…" (self-check, L1515: "**Text-size test:** it couldn't reach Settings, Lab or Pair at the largest text size. The screenshot shows why: its swipes went through the middle of the scree…")
