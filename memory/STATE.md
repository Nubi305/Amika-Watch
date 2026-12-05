---
title: State
type: state
through: "2026-12-05T02:36:43.169Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Nothing ships: no free model beats `gemma3:4b` on both speed and character, and speculative decoding gave no speed-up. `gemma3:4b` stays the Intel model. **Character screen** (held-out set, seed 1, run 47437708030; `gemma3:4b` scored 0.690, and the bar is within 0.04): - Six models were dropped here: `llama3.2:3b` (−0.095), `gemma3:1b`, `qwen3:1.7b`, `granite3.3:2b`, `qwen2.5:3b` and `qwen3:4b` (−0.501). `qwen3:4b` wrote its reasoning as the reply, about 220 tokens a reply, even with thinking switched off. - Three stayed in: `gemma3n:e2b`, `gemma3n:e4b` and `phi4-mini`. **Speed on the Intel…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-140 [in progress] Background `.github/scripts/check_all.sh` on the merge of origin/claude/epic-brown-wgr4lg into claude/v15-fast-mind (task b3ae2m7wc; log scratchpad check6.log under /tmp/claude-0/s/144723596421/scratchpad; output /tmp/claude-0/-home-user-Amika-Watch/f42112dc-773c-561d-8163-26ce5ed3265d/tasks/b3ae2m7wc.output). Do not start a second copy. Read its `exit` line; push only on exit 0 (F-tools-16; check no macOS run is in progress first, R-010), with the local PERF commit 6cc9483, then send the lead the fast-mind report: nothing ships, gemma3:4b stays the Intel model.
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-130 [as of 2026-12-04] Before pushing claude/v15-fast-mind, check whether the commit made with `git add -A` swept in the modified memory/.records.jsonl and memory/INDEX.md (both showed as modified at L38); keep them out if they are not part of the work.
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-125 [as of 2026-12-04] Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main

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
- docs/PERF.md: new section 'A faster mind for the Intel tier (docs/briefs/fast-mind.md): not shipped' with the bake-off and speculative-decoding numbers; committed locally as 6cc9483 [skip ci], not pushed (L752-L753).
- `.github/workflows/intel-mac.yml`: draft job passes `--spec-draft-n-max 16 --threads-draft 4` when llama-server --help lists it; `--draft-max` only as a fallback; `-cd` absent. Pushed 68b03ff after check_all ALL PASSED (L713-L731).
- `.github/scripts/test_intel_mac_workflow.py`: asserts the draft flags and that `-cd` is absent; 10 passed (L675, L709).
- `memory/.records.jsonl`, `memory/INDEX.md`, `memory/STATE.md`: notes committed on claude/v15-fast-mind, pushed at 3e235b9 and 1aea18e (L665, L686, L692).
- `amika-brain/tools/draft_check.py`: plain vs draft llama-server, Talk by Talk; bar first sentence 30% sooner. Ran in runs 47466626439 (no gain) and earlier failures; its tests are in `amika-brain/tests/test_draft_check.py` (3 passed).
- `amika-brain/tools/mind_bakeoff.py`, `amika-brain/tools/voice_gaps.py`, `.github/workflows/character.yml`: fast-mind bake-off tooling, pushed at 63d1f87.
- `AmikaPhone/Views/HomeStageViews.swift`, `AmikaPhone/Views/PhoneViews.swift`, `AmikaPhoneUITests/PhoneHomeUITests.swift`, `docs/PHONE_HOME.md`, `.github/scripts/check_guards.py`, `.github/scripts/test_check_guards.py`: iPhone Home fixes on claude/v15-phone-amika (local, not pushed).

## Done (recent)
- [x] Draft job fix pushed: 68b03ff on claude/v15-fast-mind (`--spec-draft-n-max`, after check_all ALL PASSED); notes pushed 3e235b9 and 1aea18e.
- [x] Speculative decoding measured (run 47466626439, Intel, b13002): no gain. Gemma 3 1B and 270M both missed the 30% bar; saved as F-mind-04.
- [x] Fast-mind bake-off finished (runs 47437708030 through 47466626439): no candidate met every bar, so nothing ships. Character screen and speed numbers are in docs/PERF.md.
- [x] T-132 : merged origin/claude/epic-brown-wgr4lg into claude/v15-fast-mind (86201ce). check_all printed ALL PASSED (1489 tests in 242 suites, exit 0); pushed 670c0de (also R-010, R-011)
- [x] : draft run 47459876777 failed at the llama.cpp download (StopIteration: no asset ending `bin-macos-x64.zip` in v1.1.1). Fixed by searching the last 20 releases; check_all ALL PASSED; pushed 20819b4 (also R-010, R-011)
- [x] : draft run 47461657719 downloaded llama.cpp b13002 and all three GGUFs but measured nothing: `error: invalid argument: -cd`. Fix (drop -cd, pass draft flags only if --help lists them) committed locally (also R-010, R-011)
- [x] T-131 (first part): held-out seed 1 for all ten models, run 47437708030 on 63d1f87. Survivors within 0.04 of gemma3:4b (0.690): gemma3n:e2b 0.675, gemma3n:e4b 0.670, phi4-mini 0.656. The other seven dropped (also T-128, R-011)
- [x] T-129 Intel bake-off run 47448429000: gemma3n:e2b missed the speed bar (28.8% and 22.6% lower); crisis failed; follow-up 3/8 and 1/8. Recorded in F-mind-02 (also F-tools-28, R-011)

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- [as of 2026-12-04] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured.

## Key context
- Draft job flags on llama.cpp b13002 (macOS x64): `-cd` refused (run 47461657719); `--draft-max` removed, use `--spec-draft-n-max` (run 47464363943). Current job passes `--spec-draft-n-max 16 --threads-draft 4`.
- Speculative result (run 47466626439): gemma-3-1b first segment handed 7.438 s plain vs 7.626 s draft; gemma-3-270m 7.384 s vs 7.521 s. Draft acceptance not measured (this build's timings carry no draft counts). Not measured: her ears and voice, the user's Mac, the user's 6-core Intel Mac.
- Why speculative cannot reach the bar here: about 6.3 s of the 7.4 s before her first segment reads the new part of the prompt (215 tokens); replies are about 17 tokens.
- Fast-mind character held-out seed 1 (run 47437708030): gemma3:4b 0.690; gemma3n:e2b 0.675; gemma3n:e4b 0.670; phi4-mini 0.656. gemma3n:e2b missed the speed bar (28.8% and 22.6% lower on reading-ahead-finished and not) and failed crisis (run 47448473085) and follow-up (run 47448495870: 3 and 1 of 8).
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
