---
title: State
type: state
through: "2026-12-03T18:20:02.776Z"
newest: 2026-12-19
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The notes tool had updated a records file again, so I committed it and pushed. My branch is now at `689291e` with nothing left uncommitted. That commit changes only notes files, and my code is already in the lead's branch. Nothing has changed since my last report: the lead's CI run 47172303568, which decides the Watch UI test and the Watch compile, was still queued when I last checked. If it shows a failure in my files, I'll merge the lead's branch, fix it, run `check_all.sh`, push with `[skip ci]` and tell the lead the new commit.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-086 Lead: read CI run 47172303568 on b49bd711 (queued at the last check). Its result decides the Watch -AmikaUITestGmailDisconnected UI test and the Watch compile for the mail-truth code; nothing merges on the agent side until it is read (T-086).
- [ ] T-077 [as of 2026-12-03] Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-074 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-075 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-031 [as of 2026-12-03] Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet (T-031).
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit (T-030).

## Next
- [ ] T-090 [in progress] Wait for the lead's CI run 47172303568 on b49bd711 to finish. If a failure is in the mail-truth files, merge claude/epic-brown-wgr4lg into claude/v15-mail-truth, fix, run .github/scripts/check_all.sh > log 2>&1 and gate on its exit code (not a pipe), push with [skip ci] and no ci.yml dispatch, and tell the lead the new head. Then send the final report as the last message. If no failure is in those files, send the final report.
- [ ] T-082 [as of 2026-12-03] [in progress] wait for background job b2xfa6cs0 (Watch run 47116539585 on 63b9f21; output at /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/tasks/b2xfa6cs0.output; the apple-watch log is in the scratchpad as job9.log). When it ends, check every apple-watch step is green, Streaming passes on both Watches, her words show three lines once whole, and any stall stack lines. Then send the lead one report. Do not push while it runs.
- [ ] T-084 [as of 2026-12-03] [blocked] If Streaming still freezes on 63b9f21, strip StreamingTextView (AmikaWatch/Interaction/StreamingText.swift) down to bisect: no TimelineView and no ScrollView. Blocked until run 47116539585 finishes and its stall stacks are read.
- [ ] T-089 Before any further memory/ commit, check `git diff HEAD~1 HEAD -- memory/STATE.md` and the Done (recent) section, so no lines are lost again (F-tools-14, F-merge-06).
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-037 [as of 2026-12-03] [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-073 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-049 [as of 2026-12-03] Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md).
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-053 [as of 2026-12-03] Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-035 [as of 2026-12-03] watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-065 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-076 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-066 [as of 2026-12-03] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-058 [as of 2026-12-03] Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-067 [as of 2026-12-03] [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-064 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-059 [as of 2026-12-03] [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [as of 2026-12-03] [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-044 [as of 2026-12-03] [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-078 [as of 2026-12-03] Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-072 [as of 2026-12-03] [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-070 [as of 2026-12-03] Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-027 [as of 2026-12-03] [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-068 [as of 2026-12-03] [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-057 [as of 2026-12-03] [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-034 [as of 2026-12-03] Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-050 [as of 2026-12-03] Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-040 [as of 2026-12-03] Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-03] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-03] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 [as of 2026-12-03] Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 [as of 2026-12-03] Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 [as of 2026-12-03] After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 [as of 2026-12-03] Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `AmikaWatch/Views/WatchViews.swift`: the Digest screen shows a Gmail or Outlook disconnected badge after the freshness row; the empty state uses DigestPush.emptyNote so 'All caught up' shows only when mail was read (bf5196d, [skip ci]). The lead's b49bd711 carries it.
- `AmikaWatch/ViewModels/WatchViewModel.swift`: DEBUG-only seed for -AmikaUITestGmailDisconnected beside -AmikaSeedDigest (bf5196d).
- Mail-truth Bridge, AmikaCore, setup-mac.sh and README changes (pushed at 0e2f1fc): with no mail connected the digest says to connect Gmail or Outlook on the Mac; setup-mac.sh sets DIGEST_MODE=live once an account is connected, or none if not; the iPhone shows 'Sample' for sample mail; the README has steps to connect Gmail and Outlook.
- `memory/`: librarian notes committed and pushed on claude/v15-mail-truth as 1ac9c57 and 689291e ([skip ci]); only notes files, no code.
- `memory/STATE.md`: restored to this branch's copy after the watch-ui-green merge (0e2f1fc, [skip ci]).
- Merge commit c0fdc24 on claude/v15-mail-truth: merged claude/v15-watch-ui-green at 955b490; conflicts only in memory/.

## Done (recent)
- [x] T-088 pushed claude/v15-mail-truth at 0e2f1fc with [skip ci] and no ci.yml dispatch, after check_all.sh exited 0 and the direct swift test rc=0; the lead merged it as b17107b, and the lead pushed b49bd711 with a change to the evening line and the DigestResponse.mail_connected field.
- [x] T-087 direct AmikaCore `swift test` on claude/v15-mail-truth exited rc=0 (1393 tests in 219 suites).
- [x] check_all.sh exited 0 on bf5196d: 2818 passed, 17 skipped, 3 warnings (scratchpad check6.log); the Swift step alone is not proof (F-ci-22).
- [x] Added the Gmail and Outlook disconnected badge, the source_status field and the -AmikaUITestGmailDisconnected seed (bf5196d); swiftc -parse printed PARSE-OK.
- [x] Merged claude/v15-watch-ui-green at 955b490 into claude/v15-mail-truth as c0fdc24.
- [x] Read run 47103960044 on 774a883: every Watch test passed on the 40 mm and the Ultra (Streaming 40.7 s and 42.2 s); the Ultra step went red from the sampler's own bug. Reported.
- [x] [as of 2026-12-03] Pushed 63b9f21 to claude/v15-watch-ui-green (sampler fix) after check_all's AmikaCore swift test printed ALL PASSED, and dispatched run 47116539585 (queued).
- [x] T-081 [as of 2026-12-03] Read run 47079040702 on 58c7801: apple-watch 22 passed, 1 failed (Streaming, main thread busy 30 s); design passed. Reported to the lead (also T-056).

## Open questions
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for TestFlight (way 3)? Without it the Watch app has no free install route found on iOS 27.
- [as of 2026-12-03] User: choose the vision route for Look, V1 or V2 (D-06, T-003).
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- [as of 2026-12-03] T-057: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured.

## Key context
- Lead branch: claude/epic-brown-wgr4lg at b49bd711 (lead's merge of claude/v15-mail-truth at b17107b). Mail-truth branch: claude/v15-mail-truth at 689291e.
- [as of 2026-12-03] Dispatch ci.yml: gh api -X POST repos/nubi305/amika-watch/actions/workflows/437830293/dispatches -f ref=claude/v15-watch-ui-green. A push cancels a running run on the branch; dispatch after the push runs start, and do not push while a run is going (R-010, F-ci-13). rerun-failed-jobs while a run is going returns 403 (F-ci-04) (also F-ci-09)
- Gate: .github/scripts/check_all.sh takes about 7 min; run it in the background, write to a log, and gate on its own exit code, not a pipe (F-tools-16). Grep the log with grep -a for ALL PASSED (F-build-13).
- [as of 2026-12-03] Bridge tests from amika-watch-bridge/: python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80 (80% gate). Bandit: bandit -q -r bridge main.py -b bandit-baseline.json.
- [as of 2026-12-03] Watch Streaming history: 47103960044 (774a883) passed on both Watches (40.7 s and 42.2 s); 47092278555 (eb48a68) failed at 59.171 s and 43.063 s; 47079040702 (58c7801) failed at 56.119 s; 47069135932 (c6fcbe2) passed in 29.289 s; 47061241966 (6d4d166) failed at 61.511 s; 47045202376 failed twice (56.183 s, 55.905 s); 47035232161 (a9c3f0e) passed.
- [as of 2026-12-03] Room for her words, run 47103960044: 40 mm 61.75 pt (words 52.5 pt, three lines need 51); Ultra 86.25 pt (words 77 pt). Run 47092278555 on the 40 mm measured 68 pt.
- [as of 2026-12-03] Stall lines: run 47092278555 on the 40 mm stalled 20.1 s and recovered; run 47079040702: WATCH-STALL main has not answered for 19.7 s, last answer face=thinking, talk=thinking, stream chars=15. Run 47103960044: no freeze on the 40 mm; the Ultra's stall was not checked.
- [as of 2026-12-03] Local checks: /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/scratchpad/check7.log (for 63b9f21; grep -a for ALL PASSED). check_all.sh takes about 7 min (2810 Python tests in 415 s); run it in the background.
- [as of 2026-12-03] Sampler: in run 47103960044 WATCH-SAMPLE lines 'a stall was logged but no Amika.app process ... was found' printed on both Watches; the sampler's own search had matched its command line (see F-apps-13).
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- [as of 2026-12-03] Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.

## Changed by the checks
- 2026-12-03: "Lead: decide the merge of claude/v15-watch-ui-green (head 63b9f21). Do not merge on run 47092278555 (eb48a68, Streaming failed on 40 mm and Ultra) or before run 47116539585 passes with every step green (also T-080)" was dropped (self-check, L805, L807: "Lead merged 955b490 ('that's exactly what the lead merged; ignore ad222de, records only')")
- 2026-12-03: "watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable)." was dropped (self-check, L607: "ScreensUITests PASSED with watch-screens' version.")
- memory/STATE.md: notes commits 715dbb31, 3ea13e88 and the merge notes pushed on claude/v15-mac-brain (pushed with the merge d896acc5); the Files and Key context sections were re-sorted at 715dbb31.
- amika-brain/amika_brain/ollama.py: keep_warm no longer clears the nudge at the top of its loop; it is cleared only where read (commit 070d532b, pushed in merge d896acc5 on claude/v15-mac-brain).
- amika-brain/tests/test_ollama.py: new test test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk makes a Talk's nudge land as the wait runs out; it fails on the old code and passes on the fix (commit 070d532b).
- amika-brain/tests/conftest.py: FakeOllama clears `forgot` when a model load arrives, so a reload counts as in memory (committed with the warm-up fix 27bcc910 and merged in b5abfdee).
