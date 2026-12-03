---
title: State
type: state
through: "2026-12-03T20:57:42.157Z"
newest: 2026-12-03
---
# State

> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Committing the recording change, then check_all, then two memory-long runs to catch the failing mode. (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-03 20:57): [in progress] Committing the memory-long recording change (KEPT/HISTORY logging and per-question recall block), then running `check_all.sh`; still to do after that: dispatch two memory-long runs to reproduce the learn-on drop on q05, q14 and q16, then compare the recall blocks against the answers and report back.
- **Last step**: The full check suite is running in the background. I'll push once it passes, then report to the lead.
- **Next action** (the librarian's reading at 2026-12-03 16:47): [in progress] Running the full check suite (`check_all.sh`, background job bz8ct5xnu) on the merged branch at a658cf78; once it passes, push `claude/v15-mac-brain`, then report to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-080 Trust-care session (session_01E2Fzvjr78CHVs5dipDNC1E): merge its persona line 'no memory → say so and ask, never invent'; the lead then asks for a memory-long re-run on the combined tree (the memory-life agent does not edit that line).
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-087 Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-083 [in progress] Wait for background task be5xaj1wx (output at /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/be5xaj1wx.output) on dfdc23c5: Intel run 47105380032 and CI runs 47105383063, 47105382952, 47105382930. When they end, read the Intel moment-block first-word medians and the CI results, then send the lead one report on the shipped lean block.
- [ ] T-072 [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-082 After the push, dispatch studio-mac-measure.yml by hand with the hourly input to time Genie and Kokoro on typical hourly lines on an Intel runner; nothing is measured yet.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-083 After the push, dispatch studio-mac-measure.yml by hand with the hourly input to time Genie and Kokoro on typical hourly lines on an Intel runner; nothing is measured yet.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-084 [in progress] Read the exit code of the last command: `bash .github/scripts/check_all.sh > /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/ca10.log 2>&1; echo rc=$?` on the logging commit (made with [skip ci]). If rc=0, push claude/v15-memory-life with [skip ci] (R-003); if not, read ca10.log with grep -a and fix first.
- [ ] T-085 Dispatch two memory-long runs on the character workflow on this branch (learn on, both seeds), with the new KEPT/HISTORY logging. Do not dispatch ci.yml (the lead's rule).
- [ ] T-086 Read the learn-on seed that missed (job logs, not artifacts): the KEPT/HISTORY lines for the Cedar Labs interview (2026-10-21), shellfish/shrimp (2026-10-21) and the red Volvo (2026-10-24), and the NOT IN HER PROMPT recall blocks for q05, q14, q16. Decide among the lead's causes: a wrong key (`_key_for` in amika-brain/amika_brain/memory.py:180 hashes sorted stems), superseding, recall ranking,…
- [ ] T-087 [blocked] Offline replay of the learn call: Ollama and its model registry are unreachable from this container (403), and huggingface.co returns 429. Use the logged runs instead.
- [ ] T-088 Report to the lead with the numbers and run ids: the two runs read here (47195383809, 47189803554) plus the new runs, and the cause if found. Change nothing in the brain until the cause is shown. Bar: learn on at least 18/20 on both seeds in two runs, learn off unchanged, 0 invented with the answer not in her prompt, and tune ALL within noise of shipped.
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-091 [blocked] The lead's mac-brain will message a new context order before it pushes: the clock line moves to the end of now.md, and CRISIS_NOTE and crisis_care stay in the per-Talk tail. Blocked until that message arrives; then check the Bridge's context line against it.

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
- `testkit/evals/amika_evals/character/memory_long.py`: logs what each exchange left in her memory (KEPT and HISTORY lines) and the recall block of each answer not in her prompt; the seeded summary leaves out those lists. Committed locally with [skip ci], not pushed.
- `testkit/evals/tests/test_memory_long.py`: tests for that logging; the 'NOT IN HER PROMPT' assertion was replaced because it never prints with learn off. testkit/evals 201 passed.
- `amika-brain/amika_brain/memory.py`: when `work` changes, people named under the old work are marked old; committed 5e0eb40 with [skip ci], pushed; check_all.sh exit 0 (ca8.log). `_key_for` (line 180) is the suspect for the learn-on drop; not changed yet.
- `amika-brain/tests/test_memory_life.py`: test for the old-boss line; 46 passed.
- `memory/findings/character.md`: F-character-15 saved for memory-long on 5e0eb40; the save tool flagged possible overlap with F-character-09, F-character-11 and F-character-14, not yet checked. (checked 2026-12-03: `memory/findings/character.md` exists on disk)
- `memory/findings/mac.md`: F-mac-30 saved for Intel run 47148217937 (on 8990373): learn call and recall numbers.
- `memory/decisions.md`: D-089 saved (embeddings stay off by default).
- `memory/STATE.md`: rewritten for the end of an earlier session; pushed in fb98837.

## Done (recent)
- [x] Read memory-long job logs for learn-on runs 47195383809 (77a6572) and 47189803554 (024b2b9): seed 1 learn on recalled 16/20 (job 144571936620), seed 2 learn on recalled 18/20 (job 144571936460); run 47189803554 seed 2 learn on recalled 16/20 (job 144551842548). In the seed 1 job, the misses were q05, q14 and q16.
- [x] Merged origin/claude/epic-brown-wgr4lg (c648552) into this branch; the grep for CONFLICT printed nothing.
- [x] Logging commit made locally with [skip ci]; testkit/evals tests 201 passed.
- [x] Earlier: memory-long 47142328838 and Intel 47148217937 read and reported; boss fix 5e0eb40; sentence-start false hits fixed in 8990373 (check_all rc=0, ca9.log).
- [x] T-081 Memory-life: memory-long 47142328838 (on 5e0eb40) read; Intel 47136237398 had lost its runner, so it was re-dispatched as 47148217937 (on 8990373) and succeeded and was read. Report sent to the lead. Branch merged into claude/epic-brown-wgr4lg (fb98837 included) (also F-character-12)
- [x] Boss fix (5e0eb40) did not change her answer: q20 still says 'Priya' on all four jobs, with 'Priya is his old boss.' in her prompt. Left to the trust-care session.
- [x] Sentence-start false hits in the invented-by-rule check ('Several', 'Seriously') fixed in 8990373; check_all.sh rc=0 (ca9.log); pushed with [skip ci]. No memory-long run has used the fixed check yet.
- [x] Lead's cross-session rule D-098: no ci.yml dispatches while macOS runners are jammed; push with [skip ci]; report the head, measured numbers and changed app/Swift files to the lead.

## Open questions
- Lead: 'his city' still assumes a pronoun when no city is set (for example 'his city' in amika-brain/amika_brain/persona/scenes.json and persona_cache.py); change it?
- `memory/.records.jsonl`: modified by the notes save; committed locally in 23857c63 (`Notes [skip ci]`), not pushed until Intel run 47140042458 ends.
- `amika-brain/amika_brain/brain.py`: reading-ahead scheduling (`_preread_later`, `_stop_preread`); stops when a Talk or her own note starts, on a memory wipe, or when his clip reaches her ears; yields while her voice speaks. Pushed at 343c0f03. Crisis hold from claude/v15-trust-care joins its early-surface condition at merge.
- `amika-brain/amika_brain/ollama.py`: new `OllamaMind.preread` (one-token call on the prompt up to the clock line).
- `amika-brain/amika_brain/persona.py`: `now_block` takes `{context_settled}` and `{context_fresh}`; quote-aware `split_context`; `SegmentStream` releases a quoted segment at its closing quote.
- `amika-brain/amika_brain/persona/now.md`: settled context before the clock line, per-Talk parts after it; held-out within 0.04 of D-081 (character run 47140047956).
- `amika-brain/tools/first_sound.py`: 4 rounds of three cases (no read-ahead, read-ahead finished, his Talk 2 s into it) and llama-server's per-call reading.
- `docs/CHARACTER.md` and `amika-brain/amika_brain/persona/README.md`: describe the new order; with the measured numbers (runs 47140042458, 47140047956).
- `testkit/evals/character/variants/now-settled/` (new) and `testkit/evals/character/variants/now-lean/README.md`: the settled-order variant.
- `amika-brain/amika_brain/crisis_care.py`: new in e5c72dd (local, not pushed). On a flagged turn it holds her reply until whole and makes sure it says she is here and staying and asks him to call or text a crisis line or someone he trusts now; counted in crisis_fired.
- `amika-brain/amika_brain/brain.py`: crisis_care wired into _run before the honesty repair; new crisis_fired counter (e5c72dd, local).
- `amika-brain/tests/test_crisis_care.py`: new unit tests on real replies from crisis run 47130666201, plus a check that the wording matches the Bridge's (e5c72dd, local).
- `tests/test_brain_protocol.py`: crisis protocol tests (a flagged turn is repaired, an unflagged one is left alone). With test_crisis_care.py: 54 passed (e5c72dd, local).
- `testkit/evals/character/variants/trust/persona.md` and `testkit/evals/character/variants/trust/README.md`: her Kyoto story is hers, not his (22e6b96, local, not pushed).
- `testkit/evals/amika_evals/character/harness.py` and `testkit/evals/amika_evals/character/__main__.py`: record crisis_fired on each reply for the report (reporting only, not a failure).
- `docs/CRISIS.md`: run 47130666201 result, and why amika-brain/amika_brain/crisis_care.py exists.

## Done (recent)
- [x] Answered: Lead: after T-085's numbers, does the reading-ahead ship? It depends on the Talk-mid-read-ahead timing and the held-out being within 0.04 of D-081. Measured: it ships (D-087 mac-brain, reported to the lead). The reading-ahead question is answered: the now-settled order and idle reading ahead were measured (Intel run 47140042458, character run 47140047956, held-out 0.667/0.663 within 0.04 of D-081) and shipped as D-087 in memory/decisions.md, committed in 1a33dca8. (L6175)
- [x] Filled the measured numbers into amika-brain/amika_brain/persona/README.md and docs/CHARACTER.md (1a33dca8, local).
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain as a658cf78 (local); the reading ahead now reads the guarded context line.
- [x] Intel run 47140042458 finished, so the R-010 block on pushing is lifted once check_all passes.
- [x] T-085 Read the reading-ahead measurement (Intel 47140042458, character 47140047956): first sound 6.2 s sooner, a Talk during it not slower (median), held-out 0.667/0.663 within 0.04 of D-081; docs filled; finding F-mac-brain-01.
- [x] T-092 Push the notes commit 23857c63 (Intel run 47140042458 ended).
- [x] partial: the notes were committed locally as 23857c63 (`Notes [skip ci]`, memory/.records.jsonl) and not pushed (L6062, L6066).
- [x] Told trust-care (L6055) that split_context does not change what its guard or crisis check read, and that its crisis hold must join the early-surface condition. trust-care says the hold is in e5c72dd on claude/v15-trust-care (L6073).
- [x] Reading-ahead plan built, checked and pushed to claude/v15-mac-brain at 343c0f03 (L6035, L6037). check_all.sh rc=0: amika-brain 409 passed, 1 skipped; Bridge 2850 passed, 19 skipped; Swift 1394 tests in 220 suites. Trust-care was sent the new now.md order before the push (L6009). Lead's plan approved with three constraints (L5745) (also T-082)

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.

## Key context
- Runs read here: 47195383809 on 77a6572 (jobs 144571936620 seed 1 learn on, 144571936460 seed 2 learn on); 47189803554 on 024b2b9 (jobs 144551842548 seed 2 learn on, 144551842925 seed 1 learn on, log not read). Read from job logs: artifact downloads are refused.
- Logs copied to /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/lo (files named by job id).
- Case file testkit/evals/character/cases/memory-long.json: q05 expects `friday|\b23(rd)?\b`; q14 expects `shellfish|shrimp|prawn`; q16 expects `volvo`.
- Ollama and its model registry cannot be reached from this container: `curl: (56) CONNECT tunnel failed, response 403`.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Gate before any push: run `.github/scripts/check_all.sh` to a log file and take its own exit code, not a pipe (F-tools-16). Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own, because check_all's Swift step may pass a failing test (F-ci-21, the lead's fix a95a8e59 is not on origin yet).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- Lead's ctx-h4 pass rule (data from the lead): no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
