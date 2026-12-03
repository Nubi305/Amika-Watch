---
title: State
type: state
through: "2026-12-03T09:46:07.960Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I'm not pushing yet. The one unpushed commit is the Talk layout (b32b804), and pushing it now would cancel run 47079040702. That run is the second Watch run on the merged tree that the lead needs before merging, and a push just cancelled the previous one. The background task waits for the whole run to finish, then I push the layout and the notes together.
- **Next action** (the librarian's reading at 2026-12-03 09:46): [in progress] Waiting on the background wait (bfvgavejq) for the second Watch run 47079040702 on merged commit 58c7801 to finish; the Talk layout commit b32b804 stays local until then. After it completes, push b32b804 with the notes, send the lead the run's counts, and dispatch the run that tests the new Talk layout on the 40 mm and Ultra.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-080 Lead: after run 47079040702 gives its result, decide whether to merge claude/v15-watch-ui-green (the merge waits on it and on T-056) (also T-081, T-079)
- [ ] T-077 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-074 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit (T-030).
- [ ] T-075 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet (T-031).

## Next
- [ ] T-081 [in progress] Background task bfvgavejq waits for the whole second Watch run 47079040702 (workflow_dispatch on 58c7801; the first dispatch 47078930649 was cancelled). When it ends, read /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/tasks/bfvgavejq.output, then send the lead the apple-watch counts and the Streaming result, labelled as a second run on the unchanged merged tree (suggestive, not proof). Do not push while it runs (also T-056)
- [ ] T-056 [blocked] push claude/v15-watch-ui-green (local HEAD 2026704: merge 45f7530 of the lead's epic-brown-wgr4lg at 7b9be49, notes 86f783c and c4933ed, Streaming test back to c6fcbe2) only after run 47069135932 has completed and the background check_all.sh (output beeu78jrx) prints ALL PASSED; a push cancels a running macOS job.
- [ ] T-082 [blocked] Push the Talk layout commit b32b804 (one commit on 58c7801) and check the push to claude/v15-watch-ui-green only after run 47079040702 has completed (a push cancels a running run, F-ci-13). check_all ALL PASSED on b32b804 is already recorded. Then dispatch ci.yml once on the layout commit and read apple-watch: StreamingUITests on the 40 mm and Ultra, the WATCH-STREAM frame lines,…
- [ ] T-083 Read the cause of the iPhone `apple` job failure in run 47069135932 (the job summary printed `apple failure`; the cause has not been read). Report it with T-081.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-073 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-049 Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md).
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-053 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-076 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-066 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-078 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-072 [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-068 [in progress] Held-out set, run 47039993570 (baseline and shipped persona, seeds 1 and 2, character.yml on d68ead8): background wait bwdrra7ox reports when it ends. When it ends, read the per-reply lines from the report job log (gh api repos/nubi305/amika-watch/actions/jobs/$J/logs), compare shipped with baseline, check honesty_fired, add the numbers to the end of docs/CHARACTER.md, then send the lead one report: the persona line now says she is an AI companion and tests/test_persona.py keeps that case (lead's request after L342).
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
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
- `AmikaWatchUITests/StreamingUITests.swift`: rewritten to check the streamingText area is on screen and at least 3 lines high, that the reply grows to the whole reply, that the end stays above her face's row, the accessibility audit, and frame values to the log; the state marker is found with `app.descendants(matching: .any)["talkStateLabel"]`. Committed locally in b32b804; not pushed.
- `AmikaWatch/Views/WatchViews.swift`: TalkView is stream-first: her words replace the transcript bubble as one area at least 3 lines high; it measures its own height with onGeometryChange on a maxHeight .infinity frame and passes it to streamFace; adds `import UIKit`. Committed locally in b32b804; not pushed.
- `AmikaWatch/Views/WatchScreens.swift`: TalkStage sizes her face with WatchTalkLayout.streamFace (faceSize). Committed locally in b32b804; not pushed.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: WatchTalkLayout holds the Talk sizing math; streamFace(visibleHeight:streamMinHeight:extra:) is clamped to 32...64 pt. Committed locally in b32b804; not pushed.
- `AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift`: talkGivesHerStreamedWordsThreeLinesAndHerFaceTheRest pins the words and face sizes per screen size (prints WATCH-TALK lines). Committed locally in b32b804; not pushed.
- `AmikaWatch/Interaction/StreamingText.swift`: the streamingArea identifier is removed. Committed locally in b32b804; c6fcbe2 still holds the scrollTo removal and defaultScrollAnchor(.bottom).
- `AmikaWatch/ViewModels/WatchViewModel.swift`: uiTestSeedStream reply lengthened to about 190 characters so the text must scroll on the 40 mm. Committed locally in b32b804.
- `.github/workflows/ci.yml`: the Ultra step also runs StreamingUITests, and both grep filters keep WATCH-STREAM lines. This is the lead's file, changed at the lead's request. Committed locally in b32b804; not pushed.
- memory/: librarian notes are on origin as 58c7801 (after a55d6a9 and f750828); the Talk layout commit b32b804 is on top locally and not pushed.

## Done (recent)
- [x] prep: Talk layout committed locally as b32b804 on 58c7801; check_all ALL PASSED on it (AmikaCore swift test included; output in ba28asbrc).
- [x] Lead's face request applied: her face takes the room left after her words' 3-line minimum, the button row and the Lite badge, clamped 32 to 64 pt. Pinned estimates (32 pt top bar assumed, not measured on a Watch): 40 mm face 50 pt, 41 mm 63, 44 to 46 mm 64, Ultra 64.
- [x] Talk state line ('Thinking...'/'Speaking...') hidden while her words are up; talkStateLabel kept as an accessibility-only marker at the top of her face's row. Lead informed via send_message.
- [x] Second Watch run dispatched on 58c7801 as 47079040702 after the first, 47078930649, was cancelled by the push runs of 58c7801.
- [x] Notes pushed to claude/v15-watch-ui-green as 58c7801.
- [x] T-079 Read run 47069135932 (c6fcbe2) apple-watch job: success, 26 test cases passed, 0 failed. Streaming passed in 29.289 s; one WATCH-STALL at launch (main unanswered 1.0 s, before anything was sampled), none while the reply streamed. Design passed on 40 mm (133.855 s) and Ultra (248.134 s). Reported to the lead (also T-056)
- [x] Screenshot check for the lead: watch-stream-whole from run 47069135932 shows no reply text on the 40 mm Talk screen, so it cannot show whether the end stays in view. Reported; the lead asked for the Talk layout change (see Next).
- [x] Talk layout written in AmikaCore (WatchTalkLayout) with its Linux test passing; the Watch views and the Streaming test were rewritten on top of it (not yet built on a Mac).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: vision route V1 or V2 (D-06) (T-003).
- User: buy the paid Apple Developer account ($99/yr) for TestFlight (way 3)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it in its log.

## Key context
- Run 47069135932 on c6fcbe2: 26 passed, 0 failed (apple-watch). Streaming passed 29.289 s. Run history of Streaming: 47061241966 (6d4d166) failed at 61.511 s; 47045202376 failed twice (56.183 s, 55.905 s); 47035232161 (a9c3f0e) passed with the earlier query. The lead's wording: one pass vs three freezes is suggestive, not proof.
- Dispatch ci.yml: gh api -X POST repos/nubi305/amika-watch/actions/workflows/437830293/dispatches -f ref=claude/v15-watch-ui-green. A push cancels a running run on the branch; dispatch after the push runs start, and do not push while a run is going (R-010, F-ci-13). rerun-failed-jobs while a run is going returns 403 (F-ci-04) (also F-ci-09)
- Run 47069135932 (c6fcbe2) jobs: apple failure and wc-pair failure; apple-watch, bridge, changes, install-lint, install-macos, install-windows, latency and silero-vad success. Cause of the apple failure not read.
- Local check output for b32b804: /tmp/claude-0/-home-user-Amika-Watch/e3d8b360-8c3a-5dcf-a9c9-e390f04ba21c/tasks/ba28asbrc.output (grep -a for ALL PASSED).
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it in the background (F-build-03).
- Job logs: gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs. Artifact downloads are refused (F-tools-13).
- Talk layout word minimums from AmikaCore: 59 pt (40 mm), 64 (41 mm), 67 (44 mm), 72 (45 mm), 74 (46 mm), 77 (Ultra).
- Branch heads: origin claude/v15-watch-ui-green at 58c7801, local b32b804; claude/v15-phone-brain 3d74b75; claude/v15-mac-brain 3ababe6; claude/epic-brown-wgr4lg 7b9be49; claude/v15-mac-setup-c local (also T-052, T-053, T-036)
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
