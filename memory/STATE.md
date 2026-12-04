---
title: State
type: state
through: "2026-12-04T09:04:41.144Z"
newest: 2026-12-04
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed the new notes in `memory/` (94216aa), so nothing is uncommitted, but I haven't pushed them. My Intel measurement run (47284277246) is still going, and the brief says no push while my own run is in progress (R-010). Two local notes commits are waiting: 398b165 and 94216aa. I'll push them as soon as the run ends. Its measurement step hits its 105-minute limit at about 09:00 UTC, and a background watch will tell me when the run has finished. (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-04 09:04): [in progress] First-word measurement: Intel run 47284277246 ended as failure after its "Her first sound, each pass" step hit the 105-minute limit. Passes 1 (`--tail old`) and 2 (`base`) finished; the rest (3 threads, flash attention) did not. Next, read the pass 1 and pass 2 results from /tmp/claude-0/s/389057359786/scratchpad/runA.log (roughly lines 619–997) and confirm the `git push` of `claude/v15-first-word` (notes commits 398b165 and 94216aa) went through. Then decide whether to re-run the unfinished passes.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-095 [in progress] Read Intel run 47284277246 (first-word job on claude/v15-first-word, pushed 288f39e; passes: --tail old; base(new); --recall-each-talk --rounds 2; --threads 3 --rounds 2; OLLAMA_FLASH_ATTENTION=1 --rounds 2). Do not push until it ends (R-010). Then write its finding.
- [ ] T-097 [next step] After run 47284277246 ended (failure, 09:04 UTC): in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and take its own exit code; the push of claude/v15-first-word (with notes commits 398b165 and 94216aa) was already run at 09:04 UTC; then tell the lead.
- [ ] T-096 [next step] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): wait for Intel run 47284277246 to end (R-010); the lead said yes to now-tail on its stated terms. Then update PERF.md first-word section and report to the lead.
- [ ] T-098 [next step] Decide whether to dispatch the first-word job again to measure the passes cut off by the 105-minute timeout (`--recall-each-talk`, `--threads 3`, flash attention). Any dispatch of the Intel runner counts as a measurement needed now under R-011, so check the lead's jam status first (T-087).
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-072 [as of 2026-12-03] [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-033 [as of 2026-12-03] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.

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
- `memory/`: local notes commits 398b165 and 94216aa ("first-word: notes [skip ci]") on claude/v15-first-word. The push at L600 included them, but its output was not shown, so check origin.
- runA.log in /tmp/claude-0/s/389057359786/scratchpad: the first-word job log of Intel run 47284277246, read at L600 (1049 lines). Pass headers at L619 (--tail old) and L801 (base); the step timed out at L997.
- `/tmp/claude-0/s/389057359786/scratchpad/fw`: detached worktree at 288f39e with uncommitted work: SegmentStream split_first="clause", first_sound --first sentence|clause|quote (tests pass, 85 passed at L514), and the now-tail variant files. Not committed; nothing ships until the lead's terms are met.
- `testkit/evals/character/variants/now-tail/now.md`: the now-tail moment block, in the worktree only, uncommitted. Its README.md (same folder) states the lead's ship terms.
- `.github/workflows/intel-mac.yml`: first_word dispatch input; when true, intel-mac and crisis-guard are skipped and the first-word job runs with first_word_passes (each pass may set OLLAMA_* env for its server). Pushed in 288f39e.
- `amika-brain/tools/first_sound.py`: per-Talk breakdown fields, --threads, --voice-threads, --tail old|new, --recall-each-talk, --rounds; the first-word job's measurement tool. Pushed in 288f39e (breakdown commit ad3057a).
- `amika-brain/amika_brain/ollama.py`: OllamaMind.preread_whole, default False; the reading ahead can read the whole moment block up to "[He says:]". Pushed in 288f39e.
- `amika-brain/amika_brain/brain.py`: the reading ahead gets the full context; the first sentence is handed to her voice before its quote closes (split_first). Pushed in 288f39e.
- `amika-brain/amika_brain/persona.py` and `amika-brain/amika_brain/persona/README.md`: now_block takes clock_now; SegmentStream first-sentence logic. Pushed in 288f39e.
- `amika-brain/amika_brain/persona/now.md`: shipped order unchanged (now-settled, 343c0f03). Changes only when the lead's now-tail terms are met.
- `.github/scripts/test_intel_mac_workflow.py`: pins the intel-mac workflow's job list and the first-word job; 7 tests pass.
- `amika-brain/tests/test_first_sound.py`, `amika-brain/tests/test_brain_protocol.py`, `amika-brain/tests/test_persona.py`: tests for the breakdown, the whole-block reading ahead and the first-sentence handover.

## Done (recent)
- [x] Intel run 47284277246 ended: the first-word job's step 'Her first sound, each pass' timed out after 105 minutes at 09:03:51Z, and the job concluded failure. Pass `--tail old` finished at 07:50 UTC and pass base at 08:39 UTC; the later passes did not run.
- [x] Notes commit 94216aa added on top of 398b165 (local) at L591.
- [x] Push of claude/v15-first-word attempted after the run ended (L600); its output was not shown, so verify that origin has 288f39e, 398b165 and 94216aa.
- [x] Earlier: First-word worker pushed claude/v15-first-word at 288f39e (check_all rc=0; Intel run 47284277246 dispatched on it, intel-mac and crisis-guard skipped).
- [x] Per-Talk breakdown for first_sound.py committed as ad3057a; baseline breakdown saved as F-mac-34 (run 47251226029).
- [x] Ship decision D-100 (now-settled order and idle reading ahead, 343c0f03) stands; reading-ahead question answered (D-087 mac-brain, reported to the lead) (also T-085, D-081).
- [x] T-094 Lead: say yes or no to adding testkit/evals/character/variants/now-tail and to flipping shipped now.md and test_character.py:548 to the tail order; the first-word worker asked (send_message) and is waiting, and nothing ships until the answer.
- [x] [as of 2026-12-03] Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain as a658cf78 (local); the reading ahead now reads the guarded context line.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.

## Key context
- Lead's terms for now-tail (2026-12-04): ships only within 0.04 of shipped on each seed and when first_sound --tail new beats the old order on the Intel runner. The lead said yes to now-tail on these terms.
- Baseline (run 47251226029, i7-8700B 4 vCPU, gemma3:4b, base.en, Kokoro ONNX; F-mac-34): the Talk after a finished reading ahead still reads about 55 tokens; the first token at about 3.45 s; about 2.3 s more to her first segment; voice about 1.25 s. With no reading ahead the Talk reads 192 to 254 tokens.
- Ollama speculative decoding: the only built-in form is multi-token prediction on Apple's MLX backend for Apple Silicon. A draft model needs llama.cpp's own server beside Ollama. Not used; the draft-model candidate is held until the numbers show it is needed.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2; mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Lead's ctx-h4 pass rule: no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.
- [as of 2026-12-03] Re-read per Talk on run 47008121945: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "After run 47284277246 ends: in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and take its own exit code, then push c…" became "[next step] After run 47284277246 ended (failure, 09:04 UTC): in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and t…" (self-check, L594, L600: "git push -q origin claude/v15-first-word 2>&1 | tail -1")
- 2026-12-04: "[blocked] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): blocked on the lead's OK (T-094). Then update PERF.md first-word section and report to the lead." became "[next step] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): wait for Intel run 47284277246 to end (R-010); the lead said yes to now-tail on its stated terms. Then update PERF…" (self-check, L531: "The lead said yes to the `now-tail` variant, on terms.")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
