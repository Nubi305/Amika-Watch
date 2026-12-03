---
title: State
type: state
through: "2026-12-03T22:39:27.339Z"
newest: 2026-12-03
---
# State

> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The memory-long fixes and the lead's addition are now in one commit, c57646b, on top of the lead merge. check_all is running on it. None of the lead's bar is measured on c57646b yet: two memory-long runs and a tune run go out after the push. **Merge:** the lead (d7a137f, with trust-care's diet facts) is merged into my branch. The one memory.py conflict was a single line, which now keeps both trust-care's diet recall and my tie order. **memory-words, the new case file:** 24 made-up cases, committed (cb69638) before any change aimed at them. It covers questions in different words, ways of…
- **Next action** (the librarian's reading at 2026-12-03 22:39): [in progress] Waiting for check_all on c57646b (the memory-long fixes plus the lead merge, committed with [skip ci]); the Monitor is armed and the agent is not polling. Done: the lead (d7a137f) is merged, the memory-words case file is committed (cb69638), the recall and diet fixes are in, and the amika-brain and testkit suites pass. Remaining, in order: when check_all passes, push claude/v15-memory-life, dispatch fresh memory-long runs (set memory-long, seeds 1,2) and a tune run on c57646b, then read their results against the lead's bar and report.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-080 Trust-care session (session_01E2Fzvjr78CHVs5dipDNC1E): merge its persona line 'no memory → say so and ask, never invent'; the lead then asks for a memory-long re-run on the combined tree (the memory-life agent does not edit that line).
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-083 [in progress] Wait for background task be5xaj1wx (output at /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/be5xaj1wx.output) on dfdc23c5: Intel run 47105380032 and CI runs 47105383063, 47105382952, 47105382930. When they end, read the Intel moment-block first-word medians and the CI results, then send the lead one report on the shipped lean block.
- [ ] T-072 [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-082 After the push, dispatch studio-mac-measure.yml by hand with the hourly input to time Genie and Kokoro on typical hourly lines on an Intel runner; nothing is measured yet.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-067 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-058 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.
- [ ] T-065 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do…
- [ ] T-059 [in progress] Wait for character cost run 47046196478 (background wait b7x1rqa7z, output at /tmp/claude-0/-home-user-Amika-Watch/15d24ad3-5cd1-5ea0-9240-b5757207b5ed/tasks/b7x1rqa7z.output). When it ends, read the cost rows, add one cost line to docs/CHARACTER.md on claude/v15-character-c (gate the push on .github/scripts/check_all.sh's own exit code, not a pipe), then report to the lead: prompt…
- [ ] T-071 [in progress] Intel run 47042377851 on 3bf868a (intel-mac.yml, gemma3:4b, threads 4) was still in_progress at the last check; watcher bih2422ru, output /tmp/claude-0/-home-user-Amika-Watch/984b05f9-a6c5-5870-8f22-d121f60f83b1/tasks/bih2422ru.output. When it ends, read the three first-word times (after a plain Talk, after learn with the old opening, after learn with persona first) and the…
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-037 [in progress, other session]: background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.
- [ ] T-066 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-057 [in progress] Honesty repair by question form, from a cross-session message from the lead (data, not user instructions): when he asks whether she is human, real or a person (not an AI), the repair line should be "No, I'm an AI. Your AI companion, and still me." (or a better line in her voice, same meaning); the are-you-an-AI/bot question keeps "Yes, I'm an AI. Your AI companion, and still me." The repair needs the question passed in. Callers read so far: amika-brain/amika_brain/brain.py:277 (`honesty.repair(said)`), amika-brain/amika_brain/measure.py:192,…
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-070 Update docs/MAC_APP.md: it still says 14 of 18 on 7ddce97; add runs 47044805705, 47049006218 and 47051041042 (15 of 18 each) and the D-049 audit rules (also D-048)
- [ ] T-044 [in progress] Presence: poll Mac run 47027933453 on claude/v15-presence-c at 2167990 (dispatched by hand; background task bop7sstsg waits for it). Read its result, send the lead one report; the merge is the lead's call (R-004).
- [ ] T-102 [blocked] Offline replay of the learn call: Ollama and its model registry are unreachable from this container (403), and huggingface.co returns 429. Use the logged runs instead.
- [ ] T-105 [in progress] Wait for check_all on c57646b (background task b8296iy2w, output at /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/tasks/b8296iy2w.output; Monitor bk8ntplx3 waits for rc=). Do not start a second copy. When it reports rc=0 and ALL PASSED, push claude/v15-memory-life with [skip ci].
- [ ] T-106 Dispatch character.yml on claude/v15-memory-life at c57646b, no ci.yml runs: memory-long with variant shipped, seeds 1,2; and tune with variant shipped, seeds 1,2. Read the recalled, in-prompt and invented counts from the job logs (not artifacts). Compare: memory-long on 855159c learn on 19/20 and 18/20, learn off 18/20 on both seeds; tune ALL 0.683 and 0.686. The lead's bar: memory-long as…
- [ ] T-107 Report to the lead: the lead's d7a137f is merged (3706599); memory-words 7/18 to 18/18 food questions reaching her prompt, 0/6 wrong-in; recall-heldout-3 rc3-u01 and rc3-u08 still missed; diet-recall-2 is not held out (its misses were named in the lead's message); the memory-long and tune bar is not measured until the runs end.
- [ ] T-108 Any further change for a judge set: write a fresh made-up case file first, commit it, score it before and after. Do not tune on trust-care's recall-heldout-3 or diet-recall-2 (the lead's instruction). Say in the report that this session's changes already used rc3-h04 and the diet-recall-2 misses.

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
- `amika-brain/amika_brain/memory.py`: c57646b (local, not pushed; origin at c0bd684) adds recall in other words: exam/revise/revising, flatmate/roommate/housemate, step and grand relations, language names, more food-question words, and can't-eat phrasings that count only beside a food or drink word. 3706599 merges the lead's d7a137f and keeps both diet recall and the equal-fit tie order in the…
- `tests/test_memory_life.py` (in amika-brain/): c57646b adds the other-words tests (boards/exam, roommate, stepfather, language); they fail without the change and pass with it.
- `tests/test_memory_diet.py` (in amika-brain/): c57646b adds food-question-in-other-words tests and a check that non-food dislikes stay out ('I'm allergic to Mondays?').
- `testkit/evals/character/cases/memory-words.json`: cb69638 (24 made-up cases, written before any change aimed at them: 18 should reach her prompt, 6 should not). Used for the before and after scores.
- `memory/decisions.md` and `memory/findings/character.md`: merged with the lead's d7a137f by union-merge (no conflict markers left); F-character-34 kept.
- c0bd684 (pushed, [skip ci]): the notes commit; origin/claude/v15-memory-life is at c0bd684.
- `t$id.txt`: written (L2385)
- `testkit/evals/amika_evals/character/_diet_check_tmp.py`: written (L2213)

## Done (recent)
- [x] Merged the lead's d7a137f (trust-care diet facts and recall care) into claude/v15-memory-life as 3706599. amika-brain suite 674 passed, 1 skipped; testkit tests 277 passed.
- [x] memory-words scored before any change on the merged tree: 7 of 18 food questions had the fact in her prompt, 0 of 6 wrong-in. After c57646b: 18 of 18 and 0 of 6.
- [x] Scores after c57646b: diet-recall 10/10 (unchanged); diet-recall-2 7/10 to 10/10 (not held out); recall-heldout and recall-heldout-2 12/12 unheld repaired, 0 held repaired; recall-heldout-3 false repairs 2 to 0, missed rc3-u01 and rc3-u08 unchanged.
- [x] Offline memory-long replay on the twelve recorded jobs: 20 of 20 answers in her prompt for all twelve after c57646b.
- [x] Pushed c0bd684 with [skip ci]. The memory-long runs 47218623325 and 47218636429 and tune 47218650517 dispatched on c0bd684 were cancelled: c0bd684 predates the merge and the synonym changes, so they decided nothing.
- [x] Three recall fixes were pushed earlier as 1162d8a (855159c) after check_all printed ALL PASSED; the learn-on misses were traced to repeat facts taking room in the 140-token block.
- [x] T-104 Read memory-long 47211860215 and tune 47211886786 (both on 855159c): learn on 19/20 (seed 1, Intel Xeon 6975P) and 18/20 (seed 2, AMD EPYC 7763); learn off 18/20 on both seeds; tune ALL 0.683 and 0.686.
- [x] T-088 Cause of the learn-on misses found: learned facts that repeat his words took room in the 140-token recall block (dated, 'in other words', and tied on score). Fixed in d3e7266 and 53e5494 on top of 855159c.

## Open questions
- Lead: 'his city' still assumes a pronoun when no city is set (for example 'his city' in amika-brain/amika_brain/persona/scenes.json and persona_cache.py); change it?
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- Lead: recall-heldout-3 still misses rc3-u01 and rc3-u08 (2 of 12). Write a fresh case file for these kinds before any change, per the lead's instruction?
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.

## Key context
- Branch claude/v15-memory-life: origin at c0bd684 (pushed with [skip ci]). Local c57646b is ahead and not pushed; check_all is running on it. Code pushes trigger ci.yml, so use [skip ci] while the macOS runner jam lasts (R-011).
- Lead branch claude/epic-brown-wgr4lg is at d7a137f (trust-care diet facts and recall care), merged into claude/v15-memory-life as 3706599.
- Earlier memory-long runs on 855159c: 47211860215 learn on 19/20 (Intel Xeon 6975P) and 18/20 (AMD EPYC 7763); 47211874158 learn on 19/20 and 18/20; learn off 18/20 on both seeds. Tune 47211886786: ALL 0.683 (seed 1) and 0.686 (seed 2).
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "[in progress] Read the exit code of the background check_all run on the merged tree: `bash .github/scripts/check_all.sh > /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/ca11.log 2>&1; echo rc=$?` (back…" was dropped (self-check, L1657: "ALL PASSED")
- 2026-12-03: "Read the learn-on seed that missed (job logs, not artifacts): the KEPT/HISTORY lines for the Cedar Labs interview (2026-10-21), shellfish/shrimp (2026-10-21) and the red Volvo (2026-10-24), and the NOT IN HER PROMPT recall blocks for q05, …" was dropped (self-check, L1775, L1815, L1844: "NOT IN HER PROMPT; her recall block was:")
- 2026-12-03: "[in progress] Read the exit code of the last command: `bash .github/scripts/check_all.sh > /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/ca10.log 2>&1; echo rc=$?` on the logging commit (made with [sk…" became "[in progress] Read the exit code of the background check_all run on the merged tree: `bash .github/scripts/check_all.sh > /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/ca11.log 2>&1; echo rc=$?` (back…" (self-check, L1575, L1577, L1578, L1582, L1587, L1621: "bash .github/scripts/check_all.sh > /tmp/claude-0/-home-user-Amika-Watch/c016366e-b27a-57a1-8be9-6f70ede2dc41/scratchpad/ca10.log 2>&1; echo rc=$?")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
