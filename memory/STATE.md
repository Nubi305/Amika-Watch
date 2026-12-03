---
title: State
type: state
through: "2026-12-03T07:55:39.570Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I fixed the notes the merge broke, but only part of the way. My earlier merge of the lead branch combined both sides' lines in `memory/STATE.md`, which put eight finished task lines under the wrong heading. I moved those eight lines back under "Done (recent)" and pushed. The push touched only `memory/`, so run 47061838427 is still queued and wasn't cancelled. Some of the lead's file and status lines are still sitting under "Changed by the checks". I tried to replace this branch's `STATE.md` with my side's copy from before the merge, but the permission check refused to overwrite the file, so…
- **Next action** (the librarian's reading at 2026-12-03 07:55): Wait for CI run 47061838427 (queued after the notes push) to finish its apple job, then report the iPhone test counts to the lead; the lead's misplaced lines under "Changed by the checks" in memory/STATE.md stay unfixed unless the user approves restoring the file.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-077 Lead: review claude/v15-phone-ui-green at fac97b2 (Crisis audit D-76, Digest fix) once run 47061838427's apple job reports; the lead asked (cross-session) that a Crisis card failure still counts and that her reply beside the card is audited, and the seeded probe test answers the first (T-076).
- [ ] T-076 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.

## Next
- [ ] T-078 [in progress] / T-055: wait for the apple job of CI run 47061838427 (ci.yml on claude/v15-phone-ui-green, head fac97b2, dispatched; still queued at L1240). When it ends, read the AUDIT-DT-UNREACHED lines and screenshot for Settings, Lab and Pair Bridge at accessibilityXXXL, and the counts and position of her crisis reply (D-76); then report the counts to the lead. Do not push while the macOS run is in progress (R-010) (also T-076)
- [ ] T-071 Read run 47058656717: whether Chat's dark audit passes now that Chat's search is the in-list field (73bbcf6, chatSearchField). No longer blocked; the decision is in the notes.
- [ ] T-055 Read the AUDIT-DT-UNREACHED lines and the screenshot in run 47058656717 to find why Settings, Lab and Pair Bridge are unreachable at accessibilityXXXL (F-ci-21).
- [ ] T-044 Find the cause of the two contrast issues with no element named (Settings in dark mode; Pair Bridge and Mail Accounts). The 522110e fixes for them are guesses, not confirmed.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-069 [next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-023 Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1).
- [ ] T-045 Still open, not started: T-001 to T-013, T-021, T-022, T-023, T-024, T-027 (Intel run 46977029603, Measure step; predates e22191b), T-040. See the older notes for each.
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
- `memory/STATE.md`: 8 finished task lines (T-050 to T-053 and others) moved back under Done (recent) and pushed to claude/v15-phone-ui-green with [skip ci]. The lead's lines still sit under Changed by the checks, since restoring this branch's pre-merge copy was refused.
- `AmikaPhone/Views/PhoneViews.swift`: the Digest row's accessibility-size chip branch is in a Group so `.padding` compiles (fac97b2). Run 47058656717 had failed on it at line 311.
- `AmikaPhoneUITests/CrisisUITests.swift`: judges her crisis reply and the card together with auditReplyAndCard; every issue counted except D-46 (D-76). testALowContrastLineInTheCardIsCounted added (fac97b2).
- `Shared/CrisisCardView.swift`: a debug-only faint probe line behind the launch argument -AmikaUITestLowContrastProbe, so the test can prove a card failure is still counted (fac97b2).
- `docs/DECISIONS.md`: D-76 row added after D-75 (fac97b2).
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: prints AUDIT-DT-UNREACHED and a screenshot when Settings, Lab or Pair is unreachable at accessibilityXXXL (73bbcf6).
- `AmikaPhoneUITests/AuditRules.swift`: D-75 added; a contrast issue on an element partly under the floating tab bar is logged as AUDIT-IGNORED (73bbcf6).
- `memory/` (other files: decisions.md, findings/, ARCHIVE.md, .field.jsonl, .records.jsonl, INDEX.md): modified by the lead's merges; the union merge of the lead's STATE lines needs the Done section checked.

## Done (recent)
- [x] T-037 claude/v15-design was pushed at af0b2bb0 (notes commit on top of 7897cfec), per the notes line quoted at L1226. The lead report is not shown in the transcript. (L1226)
- [x] T-067 Same push: claude/v15-design at af0b2bb0 (notes commit on top of 7897cfec), per the notes line at L1226. The lead report is not shown in the transcript. (L1226)
- [x] T-054 Done: run 47058656717 (73bbcf6) did not build; its apple job failed at `AmikaPhone/Views/PhoneViews.swift:311:14` with `error: instance member 'padding' cannot be used on type 'View'`. 0 tests ran, so none of the 73bbcf6 fixes are measured. Reported to the lead.
- [x] Fixed the Digest `.padding` error with a Group, checked with check_all.sh (exit 0), pushed fac97b2 to claude/v15-phone-ui-green, and dispatched run 47061838427.
- [x] Crisis audit (D-76) implemented with a seeded probe, committed in fac97b2. The lead's cross-session questions were answered at L1112 and L1210.
- [x] Notes: 8 finished task lines moved back under Done (recent) in memory/STATE.md and pushed with [skip ci] (L1236, L1239). The push touched only memory/, so run 47061838427 was not cancelled.
- [x] T-051 Done: the lead chose the Touch Bar skip (37196ff, D-050 on claude/epic-brown-wgr4lg).
- [x] T-030 and T-052 Done: the lead set the Intel Talk time limit to 30 s (9e1398c, D-73), so TALK_TIMEOUT_S=20 is no longer recommended for Intel.
- [x] T-050 Desk hosting view labelled 'Amika on the desk'; medical note in primary text on the Mac; ContrastMeter added. check_all.sh ALL PASSED (scripts 187 passed; amika-brain 348 passed, 1 skipped; Bridge 2736 passed, 19 skipped). Pushed 8e6ec02..2ca3365 to claude/v15-desktop-c.
- [x] T-049 Lead decided the Mac audit skips: recorded as D-048 and implemented in 2ca3365 (contrast measured from pixels; 'Parent/Child mismatch' skipped only on frameless or title-bar elements).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Is "No, I'm an AI. Your AI companion, and still me." the right repair for an are-you-human question? Proposed by the lead in a cross-session message; not yet decided (T-057).
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the art-proof stage-2 log (a56191f) should show it.

## Key context
- Run 47061838427 is on claude/v15-phone-ui-green at fac97b2 (dispatched, the apple job queued at L1240). Check it with `gh api repos/nubi305/amika-watch/actions/runs/47061838427 --jq .status`. Lead rule R-010: never push during a macOS run, since a push cancels it (F-ci-12).
- Run 47058656717 (73bbcf6) tested nothing: its apple job failed to compile at PhoneViews.swift:311; none of its fixes are measured.
- Run check: `.github/scripts/check_all.sh > log 2>&1`, then `grep -a` for ALL PASSED (F-build-13, F-tools-16). A notes-only push starts no CI run (F-ci-09); dispatch ci.yml instead.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Branches: claude/v15-presence-c at 2167990 (pushed; 42a4420 Bridge and Core, 012d736 apps, 2167990 lab numbers), built from the lead 2d4e4df plus a merge of claude/v15-motion (487dc29) for AliveCue.nod. claude/v15-mac-brain at 3ababe6; claude/v15-phone-brain at 3d74b75; claude/v15-design at af0b2bb0; lead claude/epic-brown-wgr4lg at 53eb4f0d.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)

## Changed by the checks
- 2026-12-03: "[blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-d…" became "[next step] Mac app: the lead picked the Touch Bar option (D-050, commit 37196ff: the system Touch Bar is ignored, logged, narrowly). Make the one change in AmikaMacUITests/MacAuditRules.swift to match, run .github/scripts/check_all.sh > l…" (self-check, L1173: "37196ff Mac audits: the system Touch Bar is ignored, logged, narrowly; the menu-bar rule is dropped (D-050)")
- 2026-12-03: "Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each)." became "Still open, not started in these sessions: T-023 (review and merge ci-guards, art-proof, seams, character, motion; desktop and presence are already merged by the lead at 1b9f1a5 and 24b82a1), T-024 (private art, one preview to the user), T…" (self-check, L1173: "37196ff Mac audits: the system Touch Bar is ignored, logged, narrowly; the menu-bar rule is dropped (D-050)")
- 2026-12-03: "Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion" became "Review and merge: ci-guards (after it merges the lead), new workers art-proof, seams, character, motion. Desktop and presence are already merged by the lead (1b9f1a5, 24b82a1)." (self-check, L1173: "1b9f1a5 Merge remote-tracking branch 'origin/claude/v15-desktop-c' into claude/epic-brown-wgr4lg")
- 2026-12-03: "[in progress] Watcher b3uts1jmk waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640e-51d2-bd6a-f864ef84ac7d/scratchpad/run4.txt. When…" became "[in progress] A new watcher, started after a container restart stopped b3uts1jmk, waits for the apple job of run 47040633621 (on 260bb41, queued for a macOS runner) and writes ci_summary to /tmp/claude-0/-home-user-Amika-Watch/351b4f2f-640…" (self-check, L759: "The container restarted and stopped the watcher I had on the run. I've started a new one; nothing was lost, because the run hasn't started yet.")
- 2026-12-03: "Lead: renumber D-73 in docs/DECISIONS.md if it collides, and tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/P…" became "State: Lead: tell the owners of the app files changed outside AmikaPhoneUITests in 522110e (Shared/AmikaFace.swift, Shared/AmikaDesign.swift, Shared/AmikaComponents.swift, AmikaPhone/Models/PhoneWiring.swift, AmikaPhone/Services/PhoneResil…" (self-check, L468, L563: "Lead: renumber D-73 in docs/DECISIONS.md if it collides")
- 2026-12-03: "Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit. The lead's commit 9e1398c is titled 'Intel Talk time limit 30 s'; whether that settles this i…" became "Done: the lead set the Intel Talk time limit to 30 s (9e1398c, D-73), so the 10 s Bridge limit no longer applies on Intel." (self-check, L498, L559: "Intel Talk time limit 30 s")
