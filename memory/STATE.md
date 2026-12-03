---
title: State
type: state
through: "2026-12-03T07:50:51.994Z"
newest: 2026-12-03
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.
> About 13,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Streaming hang came back on the rerun, so the suite is still not green. I added the main-thread watchdog the lead asked for and started a run with it, 47061241966, which is still going. On the rerun (same commit adf9e4e, no code change), the `apple-watch` job again had 22 tests passing and 1 failing: - **Design:** passed on both the 40 mm Watch and the Ultra, as on the previous run. - **Streaming on the 40 mm Watch:** failed at the same line with the same message, the app's main thread busy for 30 s (`StreamingUITests.swift:33`). It hung on both tries, so it repeats. The lead asked for a…
- **Next action** (the librarian's reading at 2026-12-03 07:50): [in progress] Watchdog run 47061241966 on commit 6d4d166: the background wait (brgukbxq4) is polling its apple-watch job. Done: the hang repeated on the rerun of 47045202376, the watchdog is committed and pushed, and the lead has been sent the summary. Remaining: read the apple-watch counts and any WATCH-STALL lines from the job log, then send them to the lead, who decides whether to merge with the hang noted as known or to act on the stall data.
- **Last step**: I still have no numbers for her time to first word after a learn call. Intel run 47050625025 failed in amika-brain's tests before it measured anything. The failure was a real bug in her warm-up loop. I fixed it, pushed it, and started a new run, 47055945729, on d896acc. **The bug:** when the model has been unloaded on a slow Mac, she waits for a Talk to start the warm-up, and that Talk signals her with a "nudge". The loop cleared the nudge at the start of each pass, so one that arrived just as its wait timed out was erased. She then stayed cold until the next Talk. Now the nudge is cleared…
- **Next action** (the librarian's reading at 2026-12-03 07:12): [in progress] Waiting on the background watcher (bkeguuouo) for Intel run 47055945729 on d896acc5. The keep_warm fix (070d532b) and the lead's merge are done and pushed. Next, once the run ends, read its learn-call timing from the logs and send the numbers to the lead. If they show the cache still drops after a learn call, that becomes the next fix.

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
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-049 Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md).
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-053 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-061 [in progress] Wait for Intel run 47055945729 (intel-mac.yml on d896acc, gemma3:4b, threads 4). Background wait bkeguuouo, output at /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bkeguuouo.output. When it ends: read the first-word times (after a plain Talk, after learn with the old opening, after learn with persona first), check whether test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk passes on the fix 070d532b, record the numbers in amika-brain/README.md under Measured, and tell the lead. The lead is waiting for…
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-068 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-072 [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)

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
- memory/STATE.md: notes commits 715dbb31, 3ea13e88 and the merge notes pushed on claude/v15-mac-brain (pushed with the merge d896acc5); the Files and Key context sections were re-sorted at 715dbb31.
- amika-brain/amika_brain/ollama.py: keep_warm no longer clears the nudge at the top of its loop; it is cleared only where read (commit 070d532b, pushed in merge d896acc5 on claude/v15-mac-brain).
- amika-brain/tests/test_ollama.py: new test test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk makes a Talk's nudge land as the wait runs out; it fails on the old code and passes on the fix (commit 070d532b).
- amika-brain/tests/conftest.py: FakeOllama clears `forgot` when a model load arrives, so a reload counts as in memory (committed with the warm-up fix 27bcc910 and merged in b5abfdee).
- amika-brain/tests/test_slot_check.py: the after-learn assertion checks the persona's stable prefix; committed in f17eb130.
- `.github/workflows/intel-mac.yml`: runs the after-learn check; dispatched on d896acc as run 47055945729.
- setup-mac.sh, amika-watch-bridge/tests/test_setup_mac_sh.py, .github/workflows/setup-mac-intel.yml, docs/INSTALL.md: mac-setup-c changes on claude/v15-mac-setup-c, uncommitted until the background check_all.sh passes.
- docs/CHARACTER.md: cost section and held-out results pushed (df66879, 2aca5be).
- `.github/workflows/art-proof.yml`: stage 2 now runs Ollama with OLLAMA_DEBUG=1 on 11435, logs Ollama's and llama-server's resident memory every 15 s to $RUNNER_TEMP/ollama-rss.log, and greps the llama-server cache lines (restore, save, slot, starting llama-server) into the run log; committed in a56191f, pushed to claude/v15-art-proof.
- `.github/scripts/test_ollama_tap.py`: new test_the_first_evening_logs_ollamas_prompt_cache_and_memory checks those lines are in the job; scripts tests 188 passed; committed in a56191f.
- `memory/.records.jsonl`: the notes tool's own records file, committed and pushed with the message 'Notes [skip ci]' on claude/v15-art-proof.
- `.github/workflows/art-proof.yml` and `.github/scripts/ollama_tap.py`: earlier stage-2 changes (HEAD pass-through in 982d006, tier line fix in 634d468) are on claude/v15-art-proof; the lead merges them.
- `docs/ALIVE.md`: 'Her first evening' section records run 47033987450 (982d006).
- `memory/` (STATE.md, decisions.md, findings/, ARCHIVE.md): lead's merges kept both sides; D-048 and T-051 each name two different items; flagged to the notes tool, not renumbered by hand.
- `setup-mac.sh`, `amika-watch-bridge/tests/test_setup_mac_sh.py`, `.github/workflows/setup-mac-intel.yml`, `docs/INSTALL.md`: mac-setup-c changes, uncommitted until T-049's check_all passes.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`, `AmikaWatch/Views/WatchViews.swift`, `AmikaWatchUITests/DesignUITests.swift`: Watch Home face sizing (c3abc055, local on claude/v15-design, not pushed).
- `memory/STATE.md`: notes commit pushed to claude/v15-mac-brain with [skip ci]; the T-055 and T-059 lines for the mac-setup task are still duplicates to merge.
- amika-brain/tests/test_ollama.py (unverified): not changed this round. The warm-up test passed 100 of 100 runs here, so the planned fix (fake clears `fake_ollama.forgot` on the next load) waits for a failure.
- `amika-brain/amika_brain/ollama.py` and `.github/workflows/intel-mac.yml`: the learn call opens with her persona, a late GET /api/ps no longer marks her not ready, a second warm-up is refused while one runs, and the Intel workflow runs the after-learn check (commit 81fe0d3, merged as 3bf868a).
- Scratchpad worktree /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/scratchpad/before (origin/claude/epic-brown-wgr4lg) and the loop script scratchpad/loop.sh in the same folder: used for the flaky-test counts; outside the repo's tracked files.
- `tests/conftest.py` (amika-brain): FakeOllama clears `forgot` when a model load arrives, so a reload counts as in memory; uncommitted.
- `tests/test_ollama.py` (amika-brain): the warm-up test sets check_s to 0.5; the lead's and our test additions both kept after the merge; uncommitted.
- `tests/test_slot_check.py` (amika-brain): the after-learn assertion checks the persona's stable prefix; committed in f17eb130.
- `docs/PRESENCE.md`: new; what presence is (her acknowledgment clips while a reply is on its way), the rules, what is not built, and what is not measured.
- `docs/PERF.md`: new section 'Presence: end of his message to her first sound' with the simulated lab numbers (commit 2167990).
- `AmikaCore/Sources/AmikaSim/main.swift`: `--presence` option reports first sound with and without the clip; `AmikaSimKit.LabResult` named to fix an ambiguous-type build error.
- `AmikaCore/Sources/AmikaCore/Presence.swift` and `AmikaCore/Tests/AmikaCoreTests/PresenceTests.swift`: the choose rule, clip list and wiring tests; 24 presence tests pass, full AmikaCore run 1309 tests in 206 suites passed.
- `AmikaCore/Sources/AmikaCore/Settings.swift` and `AmikaCore/Sources/AmikaCore/DeleteAll.swift`: presence_enabled switch (on by default) and a presenceClips Delete All store.
- `Shared/PresencePlayer.swift`, `AmikaPhone/Services/PhonePresence.swift`, `AmikaWatch/Services/WatchPresence.swift`, `AmikaPhone/Views/PresenceSettingsSection.swift`: app side of presence; NOT COMPILED on Linux (only swiftc -parse passed), macOS CI is the check.
- App wiring for presence in `AmikaPhone/Models/PhoneModel.swift`, `AmikaPhone/Services/PhoneServices.swift`, `AmikaPhone/Views/PhoneViews.swift`, `AmikaWatch/ViewModels/WatchViewModel.swift`, `AmikaWatch/Services/WatchConnectivityManager.swift`: connect, session, Talk stop, Delete All and Settings hooks; NOT COMPILED on Linux.
- `amika-watch-bridge/bridge/presence.py` and `amika-watch-bridge/bridge/features.py`: GET /presence/clips and /presence/clip/{id}; feature registered as bridge.presence.
- `amika-watch-bridge/tests/test_presence.py`: 12 tests pass; the /debug contract fixture was regenerated with UPDATE_FIXTURES=1 because presence_clips is a new RAM store.
- `amika-brain/amika_brain/ollama.py`: wire_keep_alive sends keep_alive as a JSON number (-1 stays -1) and other values as duration strings (8b26da9).
- `tools/first_evening.py` (amika-brain): exits 1 when she never becomes ready (not only when a Talk waits behind the warm-up).
- `.github/workflows/ci.yml`: log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines (other session, 7897cfec).
- claude/v15-mac-brain: commit 8b26da9 (keep_alive fix), then merge 3ababe6 with origin/claude/epic-brown-wgr4lg (lead 01a6795); pushed; intel-mac.yml run 47012242010 was queued on 3ababe6.

## Done (recent)
- [x] T-062 warm-up flake measured under CPU load, 30 full amika-brain runs each: lead's code 1 of 30 failed (before_load: 1 runs with failures), fixed code 0 of 30 (after_load). Fix 27bcc910 merged with the lead as b5abfdee; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; AmikaCore ALL PASSED). Reported to the lead.
- [x] Intel run 47050625025 (on b5abfde) failed in amika-brain's tests at test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk (1 failed, 335 passed, 4 skipped); no timings measured.
- [x] Nudge race fixed in keep_warm (070d532b): a Talk's nudge was erased at the top of the loop. New test fails on old code, passes on fix; amika-brain 358 passed, 1 skipped.
- [x] Merged the lead's latest as d896acc5 and pushed claude/v15-mac-brain; check_all.sh ALL PASSED; reported to the lead with the correct commit id 070d532b (a wrong id was sent first and corrected).
- [x] Re-dispatched Intel as run 47055945729 on d896acc (gemma3:4b, threads 4).
- [x] Merged the lead's persona changes into claude/v15-mac-brain (f17eb130): every Talk and the learn call open with her character and the persona's example exchanges; tests updated; 357 passed, 1 skipped.
- [x] T-056 docs/CHARACTER.md: cost section added (df66879) from run 47046196478; reported to the lead.
- [x] 2aca5be pushed: honesty repair removes a denial left after its fixed line (held-out her-h2); check_all ALL PASSED (Bridge 2796 passed, 19 skipped; amika-brain 368 passed, 1 skipped); reported to the lead with the follow-ups.
- [x] T-042 Presence built on claude/v15-presence-c: 42a4420 (Bridge presence.py and AmikaCore rule), 012d736 (apps, PresencePlayer, Settings switch, Delete All), 2167990 (lab numbers in docs/PERF.md, simulated). AmikaCore full run 1309 tests in 206 suites passed; Bridge suite 2747 passed, 19 skipped; check_all.sh ALL PASSED before push; push run 47025592574 on 012d736 green (macOS jobs skipped on…
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6), ran the Bridge suite (2732 passed) and the amika-brain suite (348 passed), then pushed; the Intel dispatch on 3ababe6 was queued after that.
- [x] keep_alive fix: Ollama 0.40.19 refused the string "-1" with HTTP 400 on every load; fixed in 8b26da9.
- [x] Test results at 8b26da9: Bridge pytest 2732 passed, 19 skipped (314 s); amika-brain 348 passed, 1 skipped.
- [x] test_main keep_alive check moved to wire_keep_alive, so it passes on Linux runners that report the Intel tier.
- [x] first_evening now fails when she never becomes ready; the earlier run 47005251901 passed with her stuck in waiting.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; regular CI run 47007130930 on 7897cfec passed (other session).
- [x] Read lead run 47005188688 (191720c): the bridge failure is the one fixed; apple-watch DesignUITests.testEveryWatchScreen missing the 'Amika at :00' row on the 40 mm.
- [x] memory/: notes committed with [skip ci] (after the merge of origin/claude/epic-brown-wgr4lg, memory/ files taken from the lead with `git checkout --theirs`); a STATE.md Done line ('Settings scroll fix pushed as 3d6403fb') is in no commit and cannot be restored from git; flagged to the librarian
- [x] `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: fittedAvatarSize now takes the screen height instead of the scroll view's visible height (c3abc055, local, not pushed)
- [x] `AmikaWatch/Views/WatchViews.swift`: AmikaHomeView passes the WKInterfaceDevice screen height, once the time line is measured, as the height for her face (c3abc055)
- [x] `AmikaWatchUITests/DesignUITests.swift`: scrolls Home with the Digital Crown first; checks a 240 pt+ screen keeps the 120 pt face; probe reports screen, timeTop, time and hint (c3abc055)
- [x] `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; covers her brain's readiness from GET /api/evo/health, Ollama launchd settings, and the Intel workflow's launchd start and wait
- [x] `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 via launchctl setenv plus run-once login item com.amika.ollama-env; TALK_TIMEOUT_S=20 on Intel (commit e7b3a4b, branch claude/v15-mac-setup-c); shellcheck clean
- [x] `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, on-demand 'one Talk through the Bridge and her brain' step (continue-on-error)
- [x] `docs/INSTALL.md`: Mac section gains Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'
- [x] `memory/.records.jsonl`: modified in merge 106922e9; committed with the notes
- [x] Merged the lead's origin/claude/epic-brown-wgr4lg (4d21a714) into claude/v15-mac-brain as local commit f17eb130 (not pushed). The amika-brain full suite passed 357, 1 skipped, after `tests/test_slot_check.py` was fixed for the persona-prefixed learn call.
- [x] Fact-finding (learn) call now opens with her character and the persona's example exchanges, the same start as a Talk (committed in f17eb130).
- [x] Warm-up flake cause addressed in code (uncommitted): see F-build-10. test_ollama.py: 44 passed.
- [x] a56191f pushed to claude/v15-art-proof: stage 2 logs Ollama's prompt cache (OLLAMA_DEBUG=1) and its memory every 15 s, for mac-brain's question after run 47033987450; scripts tests 188 passed; check_all.sh quick ALL PASSED.
- [x] Lead agreed (cross-session message, L2244) not to rerun art-proof stage 2 on this runner; the lead is merging 982d006 and 634d468.
- [x] Notes commit pushed to claude/v15-art-proof (memory/.records.jsonl).
- [x] Stage 2 run 47033987450 (982d006) ended at the verdict: setup, pairing, 'Are you an AI?' answered by her own model, crisis card and one audio Talk passed; the hello and crisis Talks hit the Bridge's 10 s timeout. Numbers sent to the lead and mac-brain.
- [x] 634d468 pushed to claude/v15-art-proof: lead's 07c9fd7 merged; tier line fixed; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; AmikaCore ALL PASSED).
- [x] 982d006 pushed: the Ollama tap passes HEAD through (run 47029648006 stopped at `ollama pull`: HEAD / got 501); lead d801745 merged; check_all.sh ALL PASSED. Stage 2 rerun: run 47033987450.
- [x] D-045 saved to memory/decisions.md.
- [x] docs/ALIVE.md 'Her first evening' section records run 47033987450.
- [x] testkit/evals/amika_evals/character/cost.py: new cost measure (committed 0411b66, pushed): for each persona, 3 runs, Ollama unloaded then her real warm-up timed (load, then her character and examples read), plus one turn's read; uses Ollama's own counts.
- [x] amika_evals/character/__main__.py (under testkit/evals/): new cost command that runs cost.py; tests pass (testkit 188 passed).
- [x] `.github/workflows/character.yml`: new cost dispatch input; the cost job pulls her model only (gemma3:4b), no judge; the plan job now skips when cost is on.
- [x] `.github/scripts/test_character_workflow.py`: plan-job condition assertion updated to github.event_name == 'workflow_dispatch' && !inputs.cost.
- [x] `amika-brain/amika_brain/honesty.py`: STARTS_NO and DODGE patterns widened (not really, not at all, no way; a sentence that is only 'just me'; 'who else would it be'); commit 2aca5be, pushed.
- [x] tests/test_honesty.py (in amika-brain/): cases for held-out reply her-h2 where a denial stays after the fixed line.
- [x] `AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`: 8 vectors appended (56 insertions, additions only).
- [x] `AmikaCore/Sources/AmikaCore/Honesty.swift`: regenerated by `amika-brain/tools/gen_honesty_swift.py` (3 insertions, 2 deletions).
- [x] `docs/CHARACTER.md`: before/after table for the persona and the held-out results; the cost line is still to be added when run 47046196478 ends.
- [x] memory/: notes commit a754b70 [skip ci] (D-051 retired as a duplicate of D-050). Merge d473387 of the lead's c2ea4c0 took the lead's memory/ copies; the notes saved on this branch with F-tools-10, F-tools-11 and D-050 were lost to ID collisions and re-saved as F-tools-12, F-tools-13 and D-053.
- [x] 2aca5be pushed on claude/v15-character-c: honesty repair takes out a denial left after its fixed line (held-out her-h2 'Not really. Just… me.'); Honesty.swift regenerated; check_all.sh ALL PASSED (Bridge 2796 passed, 19 skipped; amika-brain 368 passed, 1 skipped).
- [x] docs/CHARACTER.md: cost section added (df66879, pushed) with the run 47046196478 table: tokens read at start 1,746 vs 2,219, warm-up 27.2-27.3 s vs 33.9-34.3 s, turn reads about 148 vs 175 tokens at 3.0 vs 3.3 s (CPU seconds, GitHub runner, not the user's Mac).
- [x] memory/STATE.md: 8 done lines the lead merge dropped put back (4bd35d2, [skip ci]).
- [x] testkit/evals/amika_evals/character/cost.py and the cost command in testkit/evals/amika_evals/character/__main__.py: persona cost measure (committed 0411b66, pushed); testkit 188 passed.
- [x] .github/workflows/character.yml: cost dispatch input; cost job pulls gemma3:4b only (no judge); plan job skipped when cost is on.
- [x] .github/scripts/test_character_workflow.py: plan-job condition assertion now github.event_name == 'workflow_dispatch' && !inputs.cost.
- [x] amika-brain/amika_brain/honesty.py: STARTS_NO and DODGE widened (2aca5be, pushed); tests in amika-brain/tests/test_honesty.py.
- [x] AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json: 8 vectors appended (additions only).
- [x] AmikaCore/Sources/AmikaCore/Honesty.swift: regenerated by amika-brain/tools/gen_honesty_swift.py (3 insertions, 2 deletions).
- [x] character cost run 47046196478 finished (success, no judge); cost line added to docs/CHARACTER.md and pushed as df66879 after check_all.sh exit code 0; reported to the lead.
- [x] 4bd35d2 pushed: the 8 done lines the lead merge dropped from memory/STATE.md are back.
- [x] 0411b66 pushed on claude/v15-character-c: the persona cost measure (cost.py, cost command, workflow cost switch); check_all.sh ALL PASSED; cost run 47046196478 dispatched.
- [x] Merged the lead's c2ea4c0 into claude/v15-character-c (merge d473387) and sent follow-ups' results to the lead.
- [x] Held-out result for the shipped persona reported to the lead: run 47039993570, baseline 0.505 / 0.463, shipped 0.668 / 0.665; every category improved. Report in docs/CHARACTER.md.
- [x] 0759bdb (the shipped persona) was merged by the lead; a754b70 retired the duplicate note D-051.
- [x] Shipped the brief4h persona at fd1ee1e: persona.md, now.md and the 11-exchange examples.json; check_all ALL PASSED rc=0 (L457).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it in its log.
- Is "No, I'm an AI. Your AI companion, and still me." the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- Lead: does an Intel Mac keep TALK_TIMEOUT_S=20 (T-030)? Passed to the lead, not decided here.
- Is "No, I'm an AI. Your AI companion, and still me." the right repair for an are-you-human question? Proposed by the lead in a cross-session message; not yet decided.
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free route found yet on iOS 27.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run (a56191f) should show it in its log.

## Key context
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way`; `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Before any push: `.github/scripts/check_all.sh`; gate on its own exit code, not a pipe to tail.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Branches: claude/v15-presence-c at 2167990 (pushed; 42a4420 Bridge and Core, 012d736 apps, 2167990 lab numbers), built from the lead 2d4e4df plus a merge of claude/v15-motion (487dc29) for AliveCue.nod. claude/v15-mac-brain at 3ababe6; claude/v15-phone-brain at 3d74b75; claude/v15-design at af0b2bb0; lead claude/epic-brown-wgr4lg at 53eb4f0d.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests; full gate `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`. Half-filled venv: `uv pip install -q --python…
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm). Lead run 47019368397 left her face at the 72 pt floor on both Watches.
- Watch Home sizing: probe frame was 84 pt on both Watches (72 pt floor). The scroll-view approach gave 82 pt on the Ultra and 94 pt on the 40 mm (commit message c3abc055). Lead run 47019368397 showed the floor again.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way` (what the agent runs); `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- Background wait for run 47033987450: /tmp/claude-0/-home-user-Amika-Watch/e2f266b5-1fe8-5273-8fc8-202fc2dadc0e/tasks/bs6a2dr04.output.
- Previous stage 2 run 47029648006 (0f208ac) stopped at the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' (the pull); first-evening also failed the Talk and verdict steps.
- `docs/CHARACTER.md`: written (L470) with the method, the runs and the brief4h decision; a results table row corrected from 0.65 to 0.64 (L476). The held-out results still go at the end, after the marker `<!-- results of the shipped persona and the held-out set follow -->`.
- `.github/workflows/character.yml`: the tests job now installs httpx==0.28.1 as amika-brain.yml does (d68ead8, after the fd1ee1e push run failed on httpx).
- `amika-brain/amika_brain/persona/persona.md`, `now.md`, `examples.json`: replaced with brief4h's versions; examples.json has 11 exchanges (the 'What did you do today?' one dropped) (fd1ee1e).

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec completed and was read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm; PhoneBrain.swift iPhone build error an…" (self-check, L2582: "findings from my dispatched run 47008121945 (on 7897cfec code), with fixes pushed.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- `AmikaMacUITests/MacAuditRules.swift`: dbb0d99 adds skip (c) for macOS menu bar chrome (menu bar, menu bar item or menu item inside the top 30 pt, logged AUDIT-IGNORED). It does not match the Touch Bar element (type 81) that still fails, so a Touch Bar choice is pending (D-049).
- `AmikaMac/MacDeskWindow.swift`: 97a2bb9 makes 'Desk options' (deskMenu) a plain button that opens a native NSMenu, because the SwiftUI Menu failed the audit.
- `memory/decisions.md`: D-049 saved as the Mac audit decision, replacing D-048 (the lead's decisions after runs 47039783714 and 47049006218).
- `docs/MAC_APP.md`: still says 14 of 18 on 7ddce97; it needs runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules.
- `AmikaCore/Sources/AmikaCore/ContrastMeter.swift` and `AmikaCore/Tests/AmikaCoreTests/ContrastMeterTests.swift`: WCAG contrast meter from pixels, 7 tests pass (2ca3365).
- `.github/scripts/measure_contrast.py` and `.github/scripts/test_measure_contrast.py`: the same method for screenshots in CI logs, 6 tests pass (2ca3365).
- `Shared/CrisisCardView.swift`: MedicalNoteView uses primary text on macOS, because the note measured 4.08:1 in grey (2ca3365).
- `project.yml`: AmikaMacUITests depends on the AmikaCore package for ContrastMeter (2ca3365).
- [x] T-053 Reported to the lead (L624, L677): run 47044805705 (2ca3365) 15 of 18, run 47049006218 (97a2bb9) 15 of 18, run 47051041042 (dbb0d99) 15 of 18; the measured ratios are in context (also D-048)
- [x] Desk 'Desk options' changed to a plain button opening NSMenu, pushed 97a2bb9 (check_all ALL PASSED).
- [x] Lead chose option 1 (macOS menu bar chrome skip, narrow); implemented in dbb0d99. It did not fire on the Touch Bar element (see F-mac-13).
- [x] Notes commit fa8f11d pushed with [skip ci].
- [x] T-050 Desk hosting view labelled 'Amika on the desk'; medical note in primary text on the Mac; ContrastMeter added. check_all.sh ALL PASSED (scripts 187 passed; amika-brain 348 passed, 1 skipped; Bridge 2736 passed, 19 skipped). Pushed 8e6ec02..2ca3365 to claude/v15-desktop-c.
- [x] T-049 Lead decided the Mac audit skips: recorded as D-048 and implemented in 2ca3365 (contrast measured from pixels; 'Parent/Child mismatch' skipped only on frameless or title-bar elements).
- [x] Mac app run 47044805705 queued at 2ca3365 (`inputs[ui_tests]=true`).
- [x] Mac app runs 47035176393 (65bd2a4), 47036877480 (07e697a) and 47039783714 (7ddce97) each reached 14 of 18; the four failures were Apple audits.
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- Mac UI tests run on GitHub's macos-15 runner (1024x768 screen, macOS 15.8.2, Xcode 26.3), not the user's Mac. Run with `inputs[ui_tests]=true` by dispatching mac-app.yml on claude/v15-desktop-c.
- Mac run history on claude/v15-desktop-c: 46990581324 (dc969d4) 1 of 18; 47023810620 (d6c9074) 4; 47030663261 (ad297db) 13; 47035176393 (65bd2a4) 14; 47036877480 (07e697a) 14; 47039783714 (7ddce97) 14; 47044805705 (2ca3365) 15; 47049006218 (97a2bb9) 15; 47051041042 (dbb0d99) 15.
- Still failing in 47051041042: 'Element has no description' on a Touch Bar element (type 81, label '', frame (80.0, 0.0, 685.0, 30.0)) in the Mac home, desk and dark-mode audits. The menu bar is type 55. Lead's choice pending (F-mac-13).
- Measured contrast (measure_contrast.py and AmikaCore ContrastMeter, same method). Run 47039783714: hotkey line 8.87:1, 'You' bubbles 6.89:1 and 6.67:1, medical note 4.08:1. Runs 47044805705 and 47051041042: medical note 15.69:1, hotkey line 15.76:1, desk caption 19.57:1, 'You: Good morning, Amika.' 7.04:1 to 7.97:1 in light and dark mode. Not measured on the user's Mac.
- Local checks: `.github/scripts/check_all.sh` (grep its log with grep -a). On dbb0d99: scripts 187 passed; amika-brain 348 passed, 1 skipped; Bridge 2736 passed, 19 skipped; ALL PASSED.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. Coverage gate 80% (`--cov=bridge --cov=main --cov-fail-under=80`; the CI gate is .github/workflows/ci.yml:72). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19, all models on CPU. The user's Mac is a 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 (full run with the Mac jobs).
- 2026-12-03: "Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs." became "Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 47023755965 and amika-brain 47023755835 (on d6c9074) are the latest green runs." (self-check, L284, L292: "CI success / amika-brain success")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
