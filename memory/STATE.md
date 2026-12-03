---
title: State
type: state
through: "2026-12-03T09:39:00.692Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The crisis screen's colours were not the problem. Run 47076194160's iPhone job hasn't started yet: it's still waiting for a macOS machine. **The lead's contrast claim.** The lead read the failures on her reply, the user's bubble and the Call/Text/Chat buttons as colour bugs. Those failures appeared only in the faint-line check test, where every line failed contrast, the user's own bubble included. That audit's positions were also 42 pt off from where the test read them just before. On the same build, the main crisis test did not flag her reply, the user's bubble or those buttons. Both point…
- **Next action** (the librarian's reading at 2026-12-03 09:39): [in progress] Waiting for CI run 47076194160's iPhone (apple) job, which is still queued for a macOS machine. The crisis colour fix and the new CrisisContrastTests are committed locally as a3836ce, with the full local checks passing. Next: push a3836ce once that job finishes, then dispatch a new run with the probe and screenshot changes from 468a028 and report the run ids to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-077 Lead: review claude/v15-phone-ui-green at 468a028 (and a3836ce once pushed) after run 47076194160's apple job reports; the lead asked that a Crisis card failure still counts and that her reply beside the card is audited. The seeded probe test answers the first (also T-076)
- [ ] T-076 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.

## Next
- [ ] T-078 [in progress] Wait for the apple job of CI run 47076194160 (ci.yml, workflow_dispatch on claude/v15-phone-ui-green at 468a028; queued since 09:27:51Z, not yet started). A watcher (bugrpseio) writes its ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run7.txt. When it ends, read the AUDIT-CRISIS-PROBE-FRAMES line, the audit-* screenshots and the AUDIT-DT-UNREACHED lines, then report the counts to the lead. [blocked] Do not push while the macOS run is in progress (R-010): pushing cancels it (also T-055, T-076)
- [ ] T-081 [next step] After run 47076194160's macOS jobs end: push local commit a3836ce (crisis card rows on the accent wash; CrisisContrastTests) to claude/v15-phone-ui-green (check_all.sh exited 0 at a3836ce, R-003), dispatch ci.yml on that branch (F-ci-19: a push starts no macOS jobs), and report the run id to the lead.
- [ ] T-079 Chat's empty state ('Say Hi to Amika to start' and 'Try it: say hi') fails contrast in light and dark in run 47061838427; the cause is not known. Read the audit-light-chat and audit-dark-chat screenshots from run 47076194160 before changing any colour.
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-055 Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left margin (468a028), not yet measured.
- [ ] T-071 Read run 47058656717: whether Chat's dark audit passes now that Chat's search is the in-list field (73bbcf6, chatSearchField). No longer blocked; the decision is in the notes.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-069 [next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-023 Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1).
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-073 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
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
- `Shared/CrisisCardView.swift`: the iPhone card's Call/Text/Chat rows now use the accent wash over the card's surface instead of `.buttonStyle(.bordered)`; the Watch keeps `.bordered` (a3836ce, local, not pushed).
- `AmikaCore/Tests/AmikaCoreTests/CrisisContrastTests.swift`: new test `everyCrisisPairPassesAA`; pins the crisis screen's text/ground pairs in all 7 palettes at 4.5:1 or better (a3836ce, local).
- `AmikaPhoneUITests/CrisisUITests.swift`: audits her crisis reply and the card in two scroll positions; each issue counts where it sits wholly between the top bars and the composer; the key path is now `map { $0.label }` (468a028).
- `AmikaPhone/Views/PairingView.swift`: BridgeBrowser start and stop moved from the 'On this Wi-Fi' section to the List (onAppear and onDisappear at lines 56 and 57), so discovery no longer resets during the audit (468a028).
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: scrolls with `scroll(app, up: true)` from the left margin instead of swipes through the middle of the screen (468a028).
- `AmikaPhoneUITests/AuditRules.swift`: adds `AuditRules.evidence`, which takes a screenshot just before each audit (468a028).
- `AmikaPhoneUITests/LookUITests.swift`, `AmikaPhoneUITests/DesignUITests.swift`, `AmikaPhoneUITests/PhoneWiringUITests.swift`, `AmikaPhoneUITests/OnboardingUITests.swift`: each calls `AuditRules.evidence` before its audit (468a028).
- `AmikaPhoneUITests/ResilienceUITests.swift`: scrolls to the watch-link error row before checking it (the failing assertion was at line 53) (468a028).
- `.github/workflows/ci.yml`: the apple job's screenshot export sorts audit-, AUDIT-DT-UNREACHED and crisis names first (468a028).
- `docs/DECISIONS.md`: D-76 revised to the two-audit rule (468a028).
- `memory/`: notes committed with 468a028; `memory/.records.jsonl` is modified and uncommitted.
- scratchpad `art6/a.zip`: a failed artifact download (403), not a project file; ignore.

## Done (recent)
- [x] Read run 47061838427 (fac97b2) apple job: 40 passed, 11 failed. Fixed since 47040633621: DeleteAll busy, Onboarding demo, Digest badges, Feedback.
- [x] Pushed 468a028 to claude/v15-phone-ui-green after .github/scripts/check_all.sh exited 0; dispatched CI run 47076194160 (the push run 47076074699 skipped macOS jobs).
- [x] Checked the lead's crisis-probe claim: the palette colours pass 4.5:1 in all 7 palettes (lowest 5.31:1 on the card's detail line). Committed a3836ce locally; the card's bordered rows were the one gap, now on the accent wash.
- [x] Sent the lead the crisis contrast reply: the ratio table, the a3836ce change, and why the probe failed (the faint line sits below the screen's bottom, so the audit never measured it).
- [x] Sent the lead the run 47061838427 breakdown and the changes in 468a028.
- [x] Digest .padding compile error fixed in fac97b2 (run 47058656717 failed at AmikaPhone/Views/PhoneViews.swift:311).
- [x] T-030 and T-052 Done: the lead set the Intel Talk time limit to 30 s (9e1398c, D-73), so TALK_TIMEOUT_S=20 is no longer recommended for Intel.
- [x] T-054 Done: run 47058656717 (73bbcf6) did not build; its apple job failed at `AmikaPhone/Views/PhoneViews.swift:311:14` with `error: instance member 'padding' cannot be used on type 'View'`. Reported to the lead.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided (T-057).
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the art-proof stage-2 log should show it.
- Lead: is the two-audit crisis test (D-76 revised) enough for the lead's ask that her reply be audited? It judges her reply only where its text is wholly between the top bars and the composer. The lead has the agent's reply; no answer yet.

## Key context
- Run 47061838427 (fac97b2): apple job id 144099137663; 40 passed, 11 failed. Still failing: CrisisUITests probe (testALowContrastLineInTheCardIsCounted), Chat empty state contrast (light and dark), DynamicTypeUITests (Settings, Lab, Pair unreachable at accessibilityXXXL), PairingUITests testSettingsPairBridgeOpensTheScanner, PhoneWiringUITests (Debug info, Mark done, Settings accounts).
- Apple job logs are readable with gh api repos/nubi305/amika-watch/actions/jobs/ then the job id then /logs. Artifact downloads are refused here (F-tools-13). Extract screenshots from a log with .github/scripts/screens_from_log.py JOB_LOG OUT_DIR.
- Local check: run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED. At a3836ce it exited 0 (the script's steps: amika-brain pytest, app files parse, Bridge pytest, AmikaCore swift test). The Swift toolchain is /opt/swift/usr/bin (SWIFT in check_all.sh); a plain `swift` is not on PATH.
- Dispatch CI: workflow id 437830293 (ci.yml) with ref claude/v15-phone-ui-green. A push starts no macOS jobs (F-ci-19), so dispatch it.
- Crisis geometry (run 47061838427): top bars end at about y 148; her reply at y 360; the card from y 415 and 536 pt tall; the composer from about y 720; the card's last rows sat behind the composer and tab bar.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain), with PATH=/opt/swift/usr/bin:$PATH. Full run passed 1239 tests in 192 suites before the lead merge.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge turn limit is 10 s; the lead set the Intel Talk limit to 30 s (9e1398c, D-73).
- Branches: claude/v15-design pushed at af0b2bb0; claude/v15-phone-ui-green at 468a028 on origin, local a3836ce not pushed; claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036).

## Changed by the checks
- 2026-12-03: "Read the AUDIT-DT-UNREACHED lines and the screenshot in run 47058656717 to find why Settings, Lab and Pair Bridge are unreachable at accessibilityXXXL (F-ci-21)." became "Find out at accessibilityXXXL whether Settings, Lab and Pair Bridge are reachable now: run 47061838427 showed the cause was the test's centre-screen swipes landing in the Bridge address field; DynamicTypeUITests now drags from the left mar…" (self-check, L1515: "**Text-size test:** it couldn't reach Settings, Lab or Pair at the largest text size. The screenshot shows why: its swipes went through the middle of the scree…")
- 2026-12-03: "[blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-d…" became "[next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > l…" (self-check, L1173: "37196ff Mac audits: the system Touch Bar is ignored, logged, narrowly; the menu-bar rule is dropped (D-050)")
- 2026-12-03: "Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each)." became "Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T…" (self-check, L1173: "37196ff Mac audits: the system Touch Bar is ignored, logged, narrowly; the menu-bar rule is dropped (D-050)")
- 2026-12-03: "Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion" became "Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1)." (self-check, L1173: "1b9f1a5 Merge remote-tracking branch 'origin/claude/v15-desktop-c' into claude/epic-brown-wgr4lg")
- 2026-12-03: "[in progress] Watcher b3uts1jmk waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run4.txt. When…" became "[in progress] A new watcher, started after a container restart stopped b3uts1jmk, waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640…" (self-check, L759: "The container restarted and stopped the watcher I had on the run. I've started a new one; nothing was lost, because the run hasn't started yet.")
- 2026-12-03: "Lead: renumber D-73 in docs/DECISIONS.md if it collides, and tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/P…" became "State: Lead: tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResil…" (self-check, L468, L563: "Lead: renumber D-73 in docs/DECISIONS.md if it collides")
