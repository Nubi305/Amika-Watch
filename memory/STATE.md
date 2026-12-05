---
title: State
type: state
through: "2026-12-05T10:26:35.731Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: check_all #8 is still running in the background. When it reports, I'll commit and push the decision-1 and decision-2 work.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-154 [in progress] Wait for check_all #8 on the uncommitted work (background task bck41gfw0, output /tmp/claude-0/-home-user-Amika-Watch/8072da25-1f8b-530b-84cf-418661df7791/tasks/bck41gfw0.output, ends with an `exit=` line). It covers AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift, the Keeper swap in Core.swift, the mind.yml phone-eval job and test_mind_phone_eval.py. Do not start a second copy. If exit 0: commit, push to claude/v15-phone-eval with `[skip ci]`.
- [ ] T-155 Tell phone-mind (session_01E2FzvkGMu3TTHLq54NUN8D) that mind.yml now has a phone-eval job, and tell the lead that the lead's decisions 1 (MemoryStoreBrainMemory) and 2 (phone-eval job) are done once pushed.
- [ ] T-156 Read held-out run 47508063289 (on adf03c7f, in progress: heldout, seeds 1,2, models gemma3:4b, brains python,swift, gguf phone) when it ends; report the run id, both scores and the gap per seed to the lead (lead's step 3).
- [ ] T-157 Round 2 (lead's step 4): learn=on for swift via MemoryStore.learnInferred / MemoryLearnCall (not implemented yet, not measured), then memory-long, follow-up, week (healthy plant) and crisis, each python vs swift in one window; any bar not run is reported as 'not measured' by name.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145. After that: T-143 heart B5 follow-up and the talkloop name-memory failure, then T-005 (M2b Look from Watch with the iPhone locked, real-device check) and T-006 (M3 WidgetKit complication, hourly notifications, spoken time).

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-05._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #18 iPhone 17 Pro Max on iOS 27: phone-brain and device-day workers (review and merge)
- [in progress] #19 Wave 3: memory-life, trust-care, look-her, own-voice (review and merge each)
- [in progress] #20 Wave 4: install-week, mail-truth, intel-waits, wrist (review and merge each)
- [in progress] #22 Wave 6: device-truth, watch-reply open; first-word, mouth-everywhere, phone-amika, her-tone (b23d9384, early deep_done not shipped) merged
- [in progress] #27 listen-ahead: brief committed (4835c23c, pushed), sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v); review on report
- [done] #24 Deciding run 47457820967 on 8ea4dc20: RED on wiring-thread only (content moves 42 pt during audit); Home AX5 and Onboarding green; sent to phone-amika; main not moved
- [done] #26 her-day rounds 4+5 merged and pushed (31415634, [skip ci]); deciding run waits for phone-amika's wiring-thread fix
- [done] #25 Wave 8 done: fast-mind (not shipped, tools merged 04c156f3), her-day rounds 4+5 merged; lead pushed at 4835c23c
- … 14 done earlier

## Files
- `AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift`: new, uncommitted. `MemoryStoreBrainMemory` (brain.py `_archive`, recall and recent turns over MemoryStore), the lead's D-328 step 1; 5 tests pass.
- `AmikaCore/Tests/AmikaCoreTests/BrainMemoryStoreTests.swift`: new, uncommitted; 5 tests pass.
- `AmikaCore/Sources/AmikaPhoneTurnKit/Core.swift`: uncommitted; the Keeper glue is replaced by MemoryStoreBrainMemory. AmikaPhoneTurnTests and BrainMemoryStoreTests: 19 pass.
- `.github/workflows/mind.yml`: uncommitted; appended job `phone-eval` (needs plan, container swift:6.2-noble, runs build_llama_linux.sh then PhoneEval's swift test with LD_LIBRARY_PATH set to AmikaCore/MindLlama/.llama/lib). The lead's D-328 step 2.
- `.github/scripts/test_mind_phone_eval.py`: new, uncommitted; 2 tests pass (phone-eval job exists, is last, runs with LD_LIBRARY_PATH).
- `.github/scripts/swift_brain.sh`: pushed in adf03c7f. Reads the brain's whole answer into a variable before showing its first line (both the Ollama and GGUF paths), so no pipe to head.
- `.github/scripts/test_character_workflow.py`: pushed in adf03c7f. New test forbids a pipe to head in swift_brain.sh; 18 pass.
- `AmikaCore/PhoneEval/` (Package.swift, Sources, Tests), `AmikaCore/Sources/AmikaPhoneTurnKit/Channel.swift`, `Pieces.swift`, `AmikaCore/Package.swift`, `testkit/evals/tests/test_brains.py`, `AmikaCore/Tests/AmikaPhoneTurnTests/CoreTests.swift`: committed in 3e720fc9 and pushed; the merge 7196de25 went up with it.
- memory/ notes (decisions.md, findings/*.md, STATE.md, INDEX.md): committed with 3e720fc9 and adf03c7f via git add -A.

## Done (recent)
- [x] Run 47503796982 (3e720fc9) cancelled: the Swift setup failed with exit 132 because `| head -1` closed the pipe before the brain's `bye` reply; the fix reads the whole answer first. Recorded as D-328, F-ci-89 and F-phone-20 (the MindGovernor flake).
- [x] T-147 check_all exit 0 at L1715 (1632 Swift tests in 265 suites); pushed adf03c7f [skip ci] and dispatched held-out run 47508063289 on it (also T-116, R-011)
- [x] T-153 check_all exit 0 on the phone-eval merge state: 1632 Swift tests in 265 suites passed, including 'Her memory on the iPhone: parity with memory.py' (L1499). Commit and push still to do.
- [x] T-151 phone-mind's MindLlamaEngine landed: pushed 27ea2634 on claude/v15-phone-mind, merged by the lead in 30e0f524 and into claude/v15-phone-eval at 7196de25 (also T-151)
- [x] T-150 Swift adapters Core.swift and CoreTests.swift written against BrainSession and MemoryStore.
- [x] T-148 Character run 47490543858 read: python and python-pipe `prompt_sha` equal on all 76 first turns; the 9 that differ follow earlier drift in the replies.
- [x] T-152 check_all exit 0 (1511 Swift tests) twice, then claude/v15-phone-eval pushed with [skip ci] (L860); the report-header and phone-engine commits were pushed after another exit 0 (L1130, L1134).
- [x] T-149 Pushed 76e8bb9b (llama.cpp b13004) and the notes after check_all exit 0 (1511 Swift tests) (L577, L581).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- check_all: `.github/scripts/check_all.sh` with `export PATH=/opt/swift/usr/bin:$PATH`. It runs past 10 minutes: run it in the background and read its output file, never a second copy. Last exit 0 at L1715 (1632 Swift tests in 265 suites).
- PhoneEval's tests and amika-phone-turn-mind need `LD_LIBRARY_PATH=AmikaCore/MindLlama/.llama/lib`; without it the test binary fails with `error while loading shared libraries: libggml.so.1: cannot open shared object file` (L1839).
- MindGovernorTests.resignActiveCutsAGPUReplyAndNoGPUWorkFollows failed once under check_all load (MindGovernorTests.swift:168); it passed 3/3 alone. Phone-mind's test.
- Phone GGUF pin: ggml-org/gemma-3-4b-it-GGUF at d0976223747697cb51e056d85c532013931fe52e, file gemma-3-4b-it-Q4_K_M.gguf, sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863.
- Smoke test: the harness prompt on stories260K.gguf (sha 270cba1bd5109f42d03350f60406024560464db173c0e387d91f0426d3bd256d, 1,185,376 bytes) failed with `the phone's engine failed: tooLong(tokens: 7563, context: 4096)`. Gemma 3 tokenizer counts for the held-out prompts are 2,455 and 2,811 tokens, inside the phone's 4,096 context (gemma3-vocab.gguf 6,513,041 bytes).
- Phone-mind session: session_01E2FzvkGMu3TTHLq54NUN8D. Lead messages go through send_message to @parent.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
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
