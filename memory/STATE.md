---
title: State
type: state
through: "2026-12-03T20:12:25.782Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I'm waiting for check_all to finish. After that I'll push, then send the head to the lead.
- **Next action** (the librarian's reading at 2026-12-03 20:12): [in progress] Committed the AUDIT-STRADDLE measurement (commit after ddcae0be, marked [skip ci]) and started check_all again in the background (bz352k6a7). Done so far: the merge of the lead 8cc58d15, the notes commit 6a44b727, and the AuditRules/Lab/Design/Look/PhoneWiring edits. Next: wait for check_all to report ALL PASSED, then push claude/v15-phone-ui-green with [skip ci], then send the lead the head. Do not dispatch ci.yml.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-077 State: Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against the lead's next ci.yml run once its apple job reports; run 47162100197 was cancelled while queued and never got a macOS runner. The crisis-row conditions (filled rounded shape, 44 pt minimum, .isButton trait) were met on run 47091853132's screenshot and the 44 pt test (also T-076).
- [ ] T-076 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-095 Lead: run `47190752670` (ci.yml on 8cc58d15) is queued; review claude/v15-phone-ui-green against its apple job once it reports (T-077).
- [ ] T-096 Lead: decide whether to widen D-122 after the AUDIT-STRADDLE evidence from a macOS run; the lead asked for the evidence first (no ticket).

## Next
- [ ] T-093 [in progress] Wait for background check_all run bz352k6a7 (output at /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/tasks/bz352k6a7.output; log scratchpad check4.log). Confirm ALL PASSED with grep -a before pushing (R-003). Then push claude/v15-phone-ui-green with [skip ci]; this carries merge ddcae0be, notes 6a44b727 and the AUDIT-STRADDLE commit. Send the lead the new head and the AUDIT-STRADDLE result. Do not dispatch ci.yml (D-098, R-010).
- [ ] T-097 Read lead run 47190752670 (8cc58d15) with python3 .github/scripts/ci_summary.py once it reports; do not dispatch ci.yml.
- [ ] T-094 Before the report, read the failures not yet touched: apple-watch StreamingUITests.testAStreamedReplyShowsAsItArrives with its AUDIT-WATCH screens-swipe and screens-scroll lines; iPhone DesignUITests.testAccessibilityAuditInDarkMode (Settings 'Contrast failed' with no element named, the same open question as T-044), LookUITests.testAccessibilityAuditOnEveryScreen,…
- [ ] T-086 [blocked] Once a macOS run gets a runner, read: the DynamicType duration against the lead's 400 s line; testDemoModeBannerLeavesEveryTitleVisible; Pair Bridge 'Text clipped' ('No camera on this device', frame y 486) in the 'fullres-audit-pair-bridge' screenshot at default size; Settings contrast with no element named (light and dark) and the Debug Info and thread evidence; whether the four…
- [ ] T-069 [next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-073 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-023 Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1).
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-074 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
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
- AmikaPhoneUITests/AuditRules.swift: AUDIT-STRADDLE recheck after an element-less contrast issue: prints the rows crossing the tab bar's top edge, drags the list half a row, prints again and audits once more. Evidence only; the first audit still fails. Committed locally (hash not in the transcript), not pushed.
- AmikaPhoneUITests/LabUITests.swift: Lab now calls describeElementless after its audit. Committed locally with the AUDIT-STRADDLE commit.
- AmikaPhoneUITests/LookUITests.swift, AmikaPhoneUITests/DesignUITests.swift, AmikaPhoneUITests/PhoneWiringUITests.swift: one-line calls to the AUDIT-STRADDLE recheck added. Committed locally with the AUDIT-STRADDLE commit.
- Merge ddcae0be on claude/v15-phone-ui-green: lead 8cc58d15 merged in. Local, not pushed; check_all bgjqy40bo ALL PASSED on it.
- memory/ (notes commit 6a44b727, local, not pushed; earlier notes commit d8feb9d2 pushed).
- AmikaPhone/Views/DigestWiringViews.swift: thread suggested-reply chip wraps its text (lineLimit nil, fixedSize vertical) so 'Yes, 7 works.' is not clipped. Pushed in 86feb41d.
- AmikaPhoneUITests/PairingUITests.swift, DynamicTypeUITests.swift, DeleteAllUITests.swift, PhoneWiringUITests.swift: fixes for lead run 47172303568's failures. Pushed in 86feb41d [skip ci].

## Done (recent)
- [x] Pushed 86feb41d to claude/v15-phone-ui-green with [skip ci], after check_all bhk5h0s5e ALL PASSED (3452 Bridge passed, 19 skipped; AmikaCore 1424 tests in 229 suites). Sent the lead the head and the expected-gone list; none of it measured yet (T-089, T-093).
- [x] Pushed notes commit d8feb9d2 with [skip ci]. Deleted the backup trigger trig_0127DagKVL3cimUcCqYVwW5r, no longer needed.
- [x] Lead's cross-session message: merge 8cc58d15 into the branch, fix what is ours, check_all green, push with [skip ci], send the head. Merged as ddcae0be; check_all bgjqy40bo ALL PASSED.
- [x] Added AUDIT-STRADDLE measurement for element-less contrast failures, per the lead's message. Committed locally with the test files; check_all rerun bz352k6a7 in progress.
- [x] Read lead run 47172303568 (apple job, 17 failed / 40 passed, baseline 20 / 35): PhoneWiring hasSucceeded bug (mine, from b0737e4), Camera title 'Eyes', Dynamic Type drags starting under the banner, Pair Bridge -902 'Invalid target app', DeleteAll alert field, thread chip clipping.
- [x] Read lead run 47172303568 (apple job, iOS build + UI tests, on b49bd711): 17 failed UI tests by the agent's count, against 20 on baseline run 47146622937; apple-watch failed StreamingUITests.testAStreamedReplyShowsAsItArrives (96.458 s). Logs: ci_summary.py and the apple job log (L2585, L2595, L2616) (also R-010)
- [x] Applied the test and app fixes listed under files, uncommitted (L2693, L2699, L2716). They are not verified: the macOS CI run is the compile check (also R-010)
- [x] Lead's b49bd711 is already merged into claude/v15-phone-ui-green (f9a70bba; confirmed at L2703).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided (T-057).
- Lead: is the two-audit crisis test (D-076 revised) enough for the lead's ask that her reply be audited? No answer yet.

## Key context
- Branch claude/v15-phone-ui-green: pushed at 86feb41d, then notes d8feb9d2 on origin. Local, not pushed: merge ddcae0be (lead 8cc58d15), notes 6a44b727, AUDIT-STRADDLE commit.
- Run check_all with PATH=/opt/swift/usr/bin:$PATH in front of `.github/scripts/check_all.sh`, in the background, output to a scratchpad log. Read the result with grep -a for ALL PASSED. Do not start a second copy.
- Push rule R-010: pushing app code cancels a running macOS job on that branch; a push touching only memory/** starts no run. D-098: while macOS runners are jammed, the lead's ci.yml run is the deciding run; do not dispatch ci.yml.
- Lead run 47172303568 (on b49bd711) is a completed failure. Summary: `python3 .github/scripts/ci_summary.py --run 47172303568`.
- Apple job log: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs` (saved as /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/lead1.log). Screenshots: `python3 -I .github/scripts/screens_from_log.py` into /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/shots1 (45 images).
- Swift on this Linux PC: run it as `PATH=/opt/swift/usr/bin:$PATH` in front of the command, in the background; a foreground run is killed at 115 s.
- Baseline: run 47146622937 on 299253d had the apple job at 20 failed / 35 passed UI tests; its iOS step took about 51 min.
- Runs 9 to 11: 47106182574 (b0737e4) passed DynamicTypeUITests at 1243 s; 47125869466 (805b938) was cancelled by GitHub with no runner; 47162100197 (03fbedf) was cancelled at the lead's request while queued.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Branch claude/v15-phone-ui-green: pushed at df063946 (lead's b49bd711 merged as f9a70bba; notes commit da3111ba). The working tree has five uncommitted test and app edits, listed under files.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against run 47162100197 once it ends; the crisis-row conditions (filled rounded shape, 44 pt minimum, .isButton trait) were met on run 47091853132's screenshot and the 44 pt t…" became "State: Lead: review claude/v15-phone-ui-green (pushed through 03fbedf) against the lead's next ci.yml run once its apple job reports; run 47162100197 was cancelled while queued and never got a macOS runner. The crisis-row conditions (fille…" (self-check, L2430, L2428: "run 11 (47162100197) cancelled. Its apple and apple-watch jobs show completed/cancelled and never got a runner")
- 2026-12-03: "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run,…" became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run.…" (self-check, L2378, L2385: "The job was not acquired by Runner of type hosted even after multiple attempts")
- 2026-12-03: "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left mar…" became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47106182574 (b0737e4) passed DynamicTypeUITests at both sizes, reaching all of them in 1243 s; the left-margin drag change (468a028) is in that run,…" (self-check, L2154, L2168, L2252: "UITests.DynamicTypeUITests testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize]' passed (1242.877")
- 2026-12-03: "Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed." became "Find the cause of the contrast issues with no element named: Settings (light and dark) and Debug Info. Mail Accounts' likely cause (the system-red Disconnect buttons) is changed to the palette's danger colour, not yet measured. The 522110e…" (self-check, L1774, L1855: "Mail Accounts has a clear cause: the Disconnect buttons use the system red.")
- 2026-12-03: "Read run 47058656717: whether Chat's dark audit passes now that Chat's search is the in-list field (73bbcf6, chatSearchField). No longer blocked; the decision is in the notes." was dropped (self-check, L1891: "Chat empty state: passes now in light and dark.")
- 2026-12-03: "Read the AUDIT-DT-UNREACHED lines and the screenshot in run 47058656717 to find why Settings, Lab and Pair Bridge are unreachable at accessibilityXXXL (F-ci-21)." became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left mar…" (self-check, L1515: "**Text-size test:** it couldn't reach Settings, Lab or Pair at the largest text size. The screenshot shows why: its swipes went through the middle of the scree…")
