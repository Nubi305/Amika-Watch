---
title: State
type: state
through: "2026-12-03T13:44:48.823Z"
newest: 2026-12-03
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The new notes are committed locally as f80775b0 but not pushed. Intel run 47118876145 is running on macOS, and the lead's rule R-010 says not to push during one. I'll push the notes as soon as that run finishes.
- **Next action** (the librarian's reading at 2026-12-03 13:44): [in progress] Waiting on Intel run 47118876145 (background watcher b3lxjg624); once it completes, push the local notes commit f80775b0 to origin/claude/v15-mac-brain, then report the first-sound breakdown and biggest cut.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

- [ ] T-077 Lead: the own-voice brief (docs/briefs/own-voice.md) cites D-69 and D-32, but the notes already use D-069 for Mac accessibility audits; the lead picks the number for the own-voice decision before it is merged.

## Next
- [ ] T-080 [in progress] Intel run 47118876145 (workflow intel-mac.yml, on claude/v15-mac-brain at 2740ffff, gemma3:4b, threads 4) is running on macOS; background wait b3lxjg624 writes to /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/b3lxjg624.output. When it ends, read the first-sound rows (ears, model, Kokoro, first sentence handed over three ways) and the job conclusion (also R-003, R-010)
- [ ] T-081 [blocked] Push notes commit f80775b0 on claude/v15-mac-brain only after run 47118876145 has completed (R-010: no push during a macOS run).
- [ ] T-082 report the per-hop first-sound breakdown to the lead first, then propose the biggest cut with its measured number (also R-003, R-010)
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-072 [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.

- [ ] T-079 Commit the own-voice changes (Bridge, AmikaCore, AmikaPhone, AmikaWatch, testkit, docs, studio-mac-measure.yml, new tests) in one or a few commits on claude/v15-own-voice. Push only after check_all gives ALL PASSED and no macOS run is in progress (R-003, R-010).
- [ ] T-080 After the push, dispatch studio-mac-measure.yml by hand with the hourly input to time Genie and Kokoro on typical hourly lines on an Intel runner; nothing is measured yet.
- [ ] T-081 [in progress] Wait for background task be5xaj1wx (output at /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/be5xaj1wx.output) on dfdc23c5: Intel run 47105380032 and CI runs 47105383063, 47105382952, 47105382930. When they end, read the Intel moment-block first-word medians and the CI results, then send the lead one report on the shipped lean block.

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
- `amika-brain/tools/first_sound.py`: per-Talk first-sound measurement (ears, model, Kokoro; first sentence handed over three ways), 237 lines; pushed in 2740ffff on claude/v15-mac-brain.
- `amika-brain/tests/test_first_sound.py`: its 4 tests; passing in check_all.sh (ALL PASSED on the merged tree).
- `.github/workflows/intel-mac.yml`: swapped to run the first-sound measurement; pushed in 2740ffff.
- `memory/STATE.md` and `memory/decisions.md`: merged the lead's notes (commit 4f7f4e89, union by hand); the notes commit f80775b0 is local and not pushed.

- `amika-watch-bridge/bridge/own_voice.py`: new; renders her own CPU voice lines in the background for the hourly clip (D-69 brief); memory only.
- `bridge/hourly_voice.py`: returns voice_label (own, stock or system) per clip; a TTS that does not say its voice counts as stock; render_line timeout is optional.
- `bridge/fallback_voice.py`: HourlyVoice labels its clips; OwnLines wired in; Delete All covers the rendered lines.
- `bridge/presence.py`: presence clips carry the voice label (own only when the voice vouches for it).
- `bridge/openamika_live.py`: reads the engine from GET /api/voice_map (OWN_ENGINES: genie, openamika, gpt-sovits); unread map on B-lite counts as Kokoro.
- `amika-watch-bridge/tests/test_own_voice.py`: new; tests for the own-voice renderer, label and Delete All (assert on counts, the fake has no memory wipe).
- amika-watch-bridge/tests/test_hourly_voice.py (unverified), `amika-watch-bridge/tests/fakes/gateway.py`, `amika-watch-bridge/tests/fakes/genie.py`: updated for the voice label and the engine field.
- amika-watch-bridge/tests/test_redteam_new_routes.py (unverified): the red-team Tts fake sets voice_label = "amika" to vouch for her voice; contract fixtures regenerated with UPDATE_FIXTURES=1.
- `amika-watch-bridge/tests/test_studio_measure.py` and `studio/measure_voice.py`: new hourly measurement (typical hourly lines, start-ahead time).
- `AmikaCore/Sources/AmikaCore/HourlyRuntime.swift`, `AmikaCore/Sources/AmikaCore/VoiceRoute.swift`, `AmikaCore/Sources/AmikaCore/Lab.swift`, `AmikaCore/Sources/AmikaCore/LiteVoice.swift`: HourlyVoiceLabel (own, stock, system), VoiceAtHourSample.voice, Lab wording; Kokoro is never called her voice.
- `AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift`: new; label through the wire, the Lab, and Lite wording.
- `AmikaPhone/Services/HourlyClipRenderer.swift`, `AmikaPhone/Views/LabView.swift`, `AmikaPhone/Models/PhoneModel.swift`: keep stock clips (labelled), ask again for hers, Lab line 'Hourly voice'.
- `AmikaWatch/Services/CompanionMode.swift`, `AmikaWatch/Services/HourlyScheduler.swift`: record the voice heard at each hour.
- `testkit/DayInLifeSwift/Sources/DayInLifeSwift/World.swift`, `testkit/dayinlife/diary.py`: stock_clip is its own label in the diary.
- `PRIVACY.md`, `docs/LITE.md`, `docs/STUDIO.md`, `docs/VOICE.md`: 'Download the Kokoro voice' and 'Use the Kokoro voice again' wording; the voice label contract.

## Done (recent)
- [x] (part): check_all.sh ALL PASSED on the merged tree after one flaky Bridge test; pushed 2740ffff to claude/v15-mac-brain; dispatched intel-mac.yml as run 47118876145 (gemma3:4b, threads 4) (also R-003, R-010)
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (commit 4f7f4e89) and fetched origin/claude/v15-mac-brain.
- [x] T-079 Background wait on dfdc23c5 finished, all green: Intel Mac 47105380032, CI 47105383063, amika-brain 47105382952, Character 47105382930. Report on the shipped lean block sent to the lead (L5414); the speed part was not repeated, see D-081.
- [x] Notes committed and pushed to claude/v15-mac-brain with no macOS run in progress (L5458, L5459) (also R-010)
- [x] T-078 Shorter now block measured and shipped. Intel run 47093047196 (attempt 2): typical Watch Talk block 295 tokens, first word median 10.29 s; now-lean 194 tokens, 7.48 s; now-lean-noday 161 tokens, 6.68 s, rejected ('Almost seven' at 23:48 on both seeds). Character held-out run 47083964583: shipped 0.681 and 0.647; now-lean 0.680 and 0.668, within the 0.04 noise.
- [x] T-076 Exact-as-sent history measured and left off: Intel run 47074084807 and character run 47074107463 both succeeded; the brain was not changed; report sent to the lead; head then f728d868.
- [x] now-lean shipped as amika-brain's persona/now.md in dfdc23c5, pushed to claude/v15-mac-brain after check_all.sh exited 0 (ALL PASSED). amika-brain 400 passed, 1 skipped; testkit evals 195 passed.
- [x] Intel run 47093047196 attempt 1 measured nothing: the gemma3:4b pull was cut off, so the runner said 'not pulled'. The failed job was re-run; attempt 2 measured. Not a code fault.

- [x] Own-voice code written across Bridge, AmikaCore, AmikaPhone, AmikaWatch and testkit (branch claude/v15-own-voice, not pushed).
- [x] Bridge full suite once: 2827 passed, 19 skipped, 3 failed (contract fixtures and red-team Tts). Fixed: fixtures regenerated, red-team fake vouches for her voice; tests/test_contract.py and tests/test_redteam_new_routes.py: 59 passed (L606).
- [x] AmikaCore swift test: first run aborted by an edit during the build; rerun in background as b0xemtg2a (partial output showed passing tests).
- [x] swiftc -parse passes on every changed app file (L571). Swift 6.2.4 installed at /opt/swift (signature checked, L359).
- [x] T-073 Read Intel run 47062525164 (61db26e, passed) and reported to the lead: the extra 1 to 2 s after a learn call does not come from the restore or the learn call; llama-server re-reads each Talk's history (145 to 242 tokens); proposed exact-as-sent history, unmeasured.
- [x] T-074 Notes commit eb74e682 pushed to claude/v15-mac-brain after run 47062525164 ended (also R-010)
- [x] T-061 Intel run 47055945729 (d896acc, gemma3:4b, 4 threads, one slot) passed; the nudge test passed on the runner. Persona-first learn was slower and gave wrong facts, so it was reverted in 9be062d8 (D-074, E72). Lead's latest merged as 52605792; reported to the lead.
- [x] Merged the lead again as 61db26e and pushed claude/v15-mac-brain; check_all.sh ALL PASSED before the push; intel-mac.yml logs llama-server's read lines after learn.
- [x] `amika-brain/amika_brain/persona/now.md`: now the lean moment block (testkit's now-lean, copied at L5346); shipped in dfdc23c5 after the Intel and character numbers.
- [x] `amika-brain/amika_brain/persona/README.md`: says now.md is the lean layout and that the variant `now` is the one before (L5379).
- [x] `docs/CHARACTER.md`: 'What ships' now says now.md is the lean layout: 194 tokens instead of 295, first word 7.5 s instead of 10.3 s (run 47093047196), character within noise (L5384).
- [x] `testkit/evals/character/variants/now-lean/README.md`: says it ships as amika-brain's persona/now.md (L5379).
- [x] `amika-brain/tools/slot_check.py`: the moment-block split keeps only the clock line up to its first period, so the lean clock line still splits into parts (L5362).
- [x] amika-brain/tests/test_brain_protocol.py (unverified): assertions moved from the old '[Context: Time ...]' label to the Bridge's words 'Time 4pm.' (L5359).
- [x] amika-brain/tests/test_slot_check.py (unverified): expects the lean block to start with '[Known now' and the lean clock line (L5359).
- [x] `tests/test_character.py` in testkit/evals: the lean test compares against the variant `now` as 'before' and checks that now.md equals the lean variant (L5366).
- [x] `memory/decisions.md`: D-081 'Her moment block ships lean' saved (L5385); notes went out with commit dfdc23c5.
- [x] `testkit/evals/character/variants/now-lean-noday/`: dropped after held-out run 47083964583; kept as a record, not shipped.
- [x] `amika-brain/amika_brain/persona.py`: lean_context and the clock_short and context_lean forms for now.md (bb7ab01d, pushed).
- [x] `amika-brain/tests/conftest.py`: FakeOllama refuses a unitless keep_alive string on /api/generate (cdf329fe).
- [x] T-078 Shorter now block measured and shipped. Intel run 47093047196 (attempt 2, success): typical Watch Talk block shipped 295 tokens, first word median 10.29 s; now-lean 194 tokens, 7.48 s; now-lean-noday 161 tokens, 6.68 s, rejected because it said 'Almost seven' at 23:48 on both seeds. Character held-out run 47083964583: shipped 0.681 and 0.647; now-lean 0.680 and 0.668, within the 0.04 noise.
- [x] Notes pushed only while no macOS run was in progress (R-010), at L5316 and in dfdc23c5.
- [x] (part): character held-out run 47083964583 read: shipped 0.681/0.647, now-lean 0.680/0.668, now-lean-noday 0.691/0.667; context 0.671 / 0.642 / 0.537. now-lean-noday dropped.
- [x] (part): Intel run 47083959856 (bb7ab01d) failed in its moment-block step on the keep_alive string; fixed in cdf329fe with the fake check; check_all.sh ALL PASSED before the push (L5280).
- [x] T-075 Exact-history change committed and pushed as 8d35235b to claude/v15-mac-brain after merging the lead's branch; check_all.sh ALL PASSED before the push (also R-010)

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it in its log.

- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.

## Key context
- Intel run 47118876145 was dispatched with gh api ... workflows/438750638/dispatches -f ref=claude/v15-mac-brain -f 'inputs[models]=gemma3:4b' -f 'inputs[threads]=4' (unverified); its first status was queued at head 2740ffff.
- The first check_all.sh run on the first-sound work (output in tasks/b30yngmsv.output) printed FAILED: Bridge pytest: 1 failed, 2809 passed, 19 skipped in 408.10s. The failure: FAILED tests/test_seam_talk_paths.py::test_every_turn_is_in_the_chat_history_whatever_its_door[audio-stream-whole] (assert ['user'] == ['user', 'amika']).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

- The user's Mac is an Intel 2019 MacBook Pro with no Tahoe and Xcode 26.3 at most. The Intel runner (GitHub macos-15-intel) is not the user's Mac.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")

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
