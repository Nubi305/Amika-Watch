---
title: State
type: state
through: "2026-12-04T13:43:10.354Z"
newest: 2026-12-04
---
# State

> About 8,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: check_all is running in the background on the three fixes. I'll commit and push with `[skip ci]` only if it exits 0, then send you the commit. What I've changed so far: - **Cause 1, the empty 40×4 element:** On Home, `PetCycleButton()` and `LinkBanners()` now sit inside one header container with the greeting. The padding and the sort priority are on that container, never on those two views. A new guard, `no_modifiers_on_views_that_may_be_empty` in `check_guards.py`, flags a padding, frame, background or accessibility modifier on a view whose body is only `if` blocks. It found exactly those…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-117 User: verdict on docs/samples/her-tone/happy.wav and sad.wav (sent to the user via the lead); whether the user hears the tones as her feelings is not measured until then.

## Next
- [ ] T-118 [in progress] Gaps task: background `.github/scripts/check_all.sh` on the merged tree (merge 63b675d plus the voice-gaps commit) is running; output in /tmp/claude-0/s/622558895517/scratchpad/check_all.log and task file /tmp/claude-0/-home-user-Amika-Watch/7b272c4d-69dc-5c1a-ad57-f976ed7ce3ee/tasks/baz5r7qnq.output. Do not start a second copy. Read its exit line; if a test fails once under load, re-run and report it (F-build-25). The earlier Bridge pytest run bs0xqvbjv was killed at L1166.
- [ ] T-121 [blocked] Gaps task: push 27e5cec and its notes with `[skip ci]` once check_all exits 0; never dispatch ci.yml; do not push while a macOS run is in progress (R-010); then tell the lead the results.
- [ ] T-120 [blocked] Gaps task: after the push, dispatch intel-mac.yml with `voice_gaps: true` (the voice-gaps job, 24 Talks per way, old and new in turn, real gemma3:4b, SegmentStream, ONNX Kokoro). Report tokens/s, reply total time and first sound, old and new, with run ids in docs/VOICE.md 2e. Bars from the lead: dead time median new no worse than old; gap over the lead's bar (see message, not in…
- [ ] T-072 [as of 2026-12-03] [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-033 [as of 2026-12-03] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-130 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-131 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-034 [as of 2026-12-03] Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-064 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-067 [as of 2026-12-03] [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-058 [as of 2026-12-03] Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-044 [as of 2026-12-03] [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-065 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-059 [as of 2026-12-03] [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [as of 2026-12-03] [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-027 [as of 2026-12-03] [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-025 [as of 2026-12-03] Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-031 [as of 2026-12-03] Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-037 [as of 2026-12-03] [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-066 [as of 2026-12-03] [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-083 [as of 2026-12-03] After the push, dispatch studio-mac-measure.yml by hand with the hourly input to time Genie and Kokoro on typical hourly lines on an Intel runner; nothing is measured yet.
- [ ] T-040 [as of 2026-12-03] Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-070 [as of 2026-12-03] Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-125 Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-126 Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-091 [as of 2026-12-03] [blocked] The lead's mac-brain will message a new context order before it pushes: the clock line moves to the end of now.md, and CRISIS_NOTE and crisis_care stay in the per-Talk tail. Blocked until that message arrives; then check the Bridge's context line against it.
- [ ] T-057 [as of 2026-12-03] [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-124 Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-127 [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 [as of 2026-12-03] watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-02._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #16 New wave: art-proof, seams, character, presence, motion (review and merge each)
- [in progress] #17 Her real art: rebuild the private pack with the fixed exporter and show one preview
- [done] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES
- [done] #14 Start the app-screen pieces after design/pairing/redteam/perf merge
- [done] #11 Launch dependent sessions after merges: streaming, alerts, installer, moments, red team
- … 7 done earlier

## Files
- `amika-brain/amika_brain/brain.py`: merge of the lead's 5fa551c8 in `_run`: kept the lead's `early` flag and barge-in `turn.said`, added the in-loop `deep_done` for `said[given:]` (63b675d)
- `amika-brain/tests/test_brain_protocol.py`: test_her_first_sentence_goes_out_before_her_first_quote_closes... now expects a second `deep_done` (rest of her reply in pieces) instead of the old four-event list; 871 passed, 1 skipped
- `.github/workflows/intel-mac.yml`: new `voice_gaps` dispatch input and `voice-gaps` job (Python, Kokoro ONNX, Ollama with gemma3:4b; runs tools/voice_gaps.py); the main job is skipped when it is set (local commit, not pushed)
- `.github/scripts/test_intel_mac_workflow.py`: asserts the voice-gaps job (8 passed)
- `testkit/evals/tests/test_character.py`: merge conflict resolved: keeps the lead's now-tail assertion and adds test_the_harness_takes_a_turn_in_pieces_in_order
- `memory/ARCHIVE.md`, `memory/STATE.md`, `memory/decisions.md`, `memory/findings/build.md`, `memory/findings/ci.md`: merged with `git merge-file --union` (both sides kept); check memory/STATE.md Done section and duplicates after merge
- `amika-brain/amika_brain/voice.py`, `amika-brain/tests/test_early_segments.py`, `amika-brain/tests/test_bridge_live.py`, `amika-brain/tools/voice_gaps.py`, `amika-brain/tests/test_voice_gaps.py`, `amika-watch-bridge/tests/fakes/brain.py`, `docs/OPENAMIKA_API.md`, `docs/VOICE.md`: from 27e5cec, still unpushed; docs/VOICE.md 2e Intel numbers pending T-120

## Done (recent)
- [x] T-119 Merged origin/claude/epic-brown-wgr4lg at 5fa551c8 (the lead's push, with first-word's tools) into claude/v15-her-tone as merge commit 63b675d (local, not pushed). The lead's `early` flag was already in brain.py; the lead's barge-in turn.said kept.
- [x] T-116 Lead pushed claude/epic-brown-wgr4lg at 5fa551c8 (lead's message, L1166-L1169 area); it is merged here (also R-010, T-119)
- [x] Voice-gaps Intel job added to intel-mac.yml (local commit): workflow test 8 passed.
- [x] Full amika-brain pytest on the merged tree: 871 passed, 1 skipped (L1222).
- [x] Told the lead the merge result and what check_all is doing (L1249); the lead's reply on the gap bar is not in the notes.
- [x] Sent the lead the change of approach (L881): AheadVoice could not cut the gap, because the Bridge learns later sentences only at deep_done. The lead replied with three conditions (L974): check the claim against every gate, a test for every gate that can change text, and the speed bars.
- [x] Committed 27e5cec locally (not pushed): later segments as written on turns no gate holds; amika-brain pytest 773 passed, 1 skipped (L1110).
- [x] T-114 Her tone (D-193 on the lead's branch; D-188 is device-truth there): Intel run 47283129574 on c156949 met every bar on the i7-8700B runner; numbers in docs/VOICE.md 2d; pushed at 8e5874b (also R-011)
- [x] `AmikaPhone/Views/HomeStageViews.swift`: the Home header (greeting, PetCycleButton, LinkBanners) is one padded container with the sort priority on it, so no modifier sits on a view that may render nothing; the composer's placeholder is its own wrapping Text under the TextField, tap anywhere focuses it; this fixes the 40 x 4 pt empty element and the composer 'Text clipped' from run 47296620287.…
- [x] `AmikaPhone/Views/PhoneViews.swift`: HomeStage gets minHeight = geo.size.height - AmikaSpacing.s, so her page fills the visible height and the status chips start under the tab bar at rest (fixes the 'Contrast failed' on home-look-window).
- [x] `AmikaPhoneUITests/PhoneHomeUITests.swift`: scrolls to the top (`top(app)`) before the two look-window audits; a new check that a status chip starts at or below the tab bar's top (HOME-CHIP); the chip is found with a label predicate.
- [x] `.github/scripts/check_guards.py`: new guard `no_modifiers_on_views_that_may_be_empty`, added to the run list; it caught LinkBanners() and PetCycleButton() padding at HomeStageViews.swift:56 and :59 before the fix; check_guards now reports 13 guards, no problems.
- [x] `.github/scripts/test_check_guards.py`: two tests for the new guard; the whole file passes (63 passed).
- [x] `docs/PHONE_HOME.md`: describes the header grouping, the chips below her page, the composer and the new HOME-CHIP check; Not measured section unchanged.
- [x] memory/.field.jsonl, memory/.records.jsonl, memory/INDEX.md, memory/STATE.md: show as modified in git status; not part of the fix, decide per T-116.
- [x] Fixed the three causes of lead run 47296620287's iPhone Home failures locally (not pushed): empty-element padding, chips under the bar, composer clipping (T-123, in progress for the gate).
- [x] Added the guard `no_modifiers_on_views_that_may_be_empty` with two tests; check_guards 13 guards no problems; test_check_guards.py 63 passed.
- [x] Ran `/opt/swift/usr/bin/swiftc -parse` OK on AmikaPhone/Views/HomeStageViews.swift, AmikaPhone/Views/PhoneViews.swift and AmikaPhoneUITests/PhoneHomeUITests.swift.
- [x] Earlier: pushed claude/v15-phone-amika head a4ee68a and notes 0f65adc; check_all exit 0 on 54c9124 and on the merged head (run bky38ganj, ALL PASSED); lead's bf1122c merged locally as 2e03ab0 (not pushed).
- [x] done: check_all.sh exit 0 on 54c9124 (run bjdy0us45: AmikaCore 1444 tests in 235 suites, Bridge 3561 passed) and again on the merged head (run bky38ganj, ALL PASSED). The standalone `/opt/swift/usr/bin/swift test` run was not in this session (also F-ci-23, R-003)
- [x] T-115 done: lead run 47296620287 compiled the iPhone Home code and ran its UI tests; they failed (see next, first item) (also D-098)
- [x] Pushed claude/v15-phone-amika head a4ee68a (Home code, merged epic-brown at 2ed4045) and notes 0f65adc; reported to the lead, no ci.yml dispatched.
- [x] phone-amika (claude/v15-phone-amika, from origin/claude/epic-brown-wgr4lg 6843e63): iPhone Home rebuilt with Amika as the screen. AmikaCore PhoneHome.swift and tests written; AmikaPhone/Views/HomeStageViews.swift and HomeView in PhoneViews.swift rebuilt; swiftc -parse OK on the changed app files; check_guards, lint_isolation, lint_unwrapped_self and lint_core_access pass (L257).

## Open questions
- User: does the happy/sad pair sound like her feelings? Tender's +0.15 s extra synth is one run only; the lead said do not re-run for it.
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.

## Key context
- Branch claude/v15-her-tone; local HEAD is the merge 63b675d (lead's origin/claude/epic-brown-wgr4lg at 5fa551c8) plus the voice-gaps commit. Nothing pushed on this branch in this session.
- check_all.sh: run with timeout 3000 bash .github/scripts/check_all.sh > <log> 2>&1; echo "exit $?" (unverified) and read the exit line (not a pipe). It runs past the Bash 600 s timeout and moves to background.
- Scratchpad venv: /tmp/claude-0/s/622558895517/scratchpad/venv; activate it for amika-brain tests. Plain pip did not install the Bridge's requirements; `uv pip install -q --python /tmp/claude-0/s/622558895517/scratchpad/venv/bin/python -r ../amika-watch-bridge/requirements.txt` worked.
- Gap fake numbers (not Intel): old worst gap 0.599 s, new 0.57 s with AheadVoice (L862). The deep_done version is not measured yet.
- Her tone numbers: docs/VOICE.md section 2d (Intel run 47283129574). Intel numbers (run 46958678644): gemma3:4b first turn 112.4 s, later turns 7.7 to 11.6 s.
- Older open tasks not carried in next: the still-open list (T-001 to T-011), T-024 private art, T-033 CI run 47003050075 summary.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Gate before any push: run `.github/scripts/check_all.sh` to a log file and take its own exit code, not a pipe (F-tools-16). Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own, because check_all's Swift step may pass a failing test (F-ci-21, the lead's fix a95a8e59 is not on origin yet).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- [as of 2026-12-03] Lead's ctx-h4 pass rule (data from the lead): no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
