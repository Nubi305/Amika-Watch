---
title: State
type: state
through: "2026-12-05T10:55:01.625Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Swift brain is within 0.04 of Python gemma3:4b on the held-out set, on both seeds, in run 47508063289. I've reported the scores to the lead. The merge of the lead's latest branch is committed locally but not pushed: its check_all is still running, and I push only when it exits 0. | Seed | Python gemma3:4b | Swift brain | Gap | |---|---|---|---| | 1 | 0.692 | 0.687 | −0.005 | | 2 | 0.685 | 0.696 | +0.011 | - **What ran as the Swift brain:** the phone's own pieces. The mind is llama.cpp b13004 on the pinned gemma-3-4b-it Q4_K_M file (SHA-256 882e8d2d…), with a restored prefix, CPU, 4…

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
- [ ] T-158 [in progress] Wait for check_all #9 on the local merge fa2a4930 (the lead's a5ca8056 merged in, with the librarian's sync). It writes /tmp/claude-0/s/718606403280/scratchpad/check9.log and ends with an `exit=` line; the background wait is b2yqfktlj. Do not start a second copy. If exit 0: push fa2a4930 to claude/v15-phone-eval with `[skip ci]` (R-011), then tell the lead it is in.
- [ ] T-159 Hand-read the Swift replies that scored lower than Python in run 47508063289, starting with seed 1 'Tell me about the shrine' (109 tokens, score 0.4167, broke too_long and stage_direction; Python 44 tokens, 0.6667). Report what is wrong, and say which bars are not yet hand-read.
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
- `memory/findings/phone.md`: F-phone-21 saved (held-out run 47508063289 results, via the librarian's save, L2014).
- `memory/ARCHIVE.md`, `memory/decisions.md`, `memory/findings/ci.md`, `memory/findings/tools.md`: merge conflict markers from the lead's a5ca8056 removed (both sides kept); `node .context-librarian/cli.mjs sync` imported the hand edits and rendered them. Decisions D-337 text now says 'lead's D-335 step 2' (fa2a4930, not pushed).
- `.github/workflows/mind.yml`: phone-eval comments changed from D-328 to D-335 (fa2a4930, local, not pushed). The job itself was appended in 30c96e21 (pushed).
- `.github/scripts/test_mind_phone_eval.py`: docstring changed from D-328 to D-335 (fa2a4930, local, not pushed); 2 tests pass.
- `AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift`, `AmikaCore/Tests/AmikaCoreTests/BrainMemoryStoreTests.swift`, `AmikaCore/Sources/AmikaPhoneTurnKit/Core.swift`: comments changed from D-328 to D-335 (fa2a4930, local, not pushed). MemoryStoreBrainMemory itself was pushed in 30c96e21, with 5 tests.
- `.github/scripts/swift_brain.sh`, `.github/scripts/test_character_workflow.py`: pushed in adf03c7f; unchanged since.

## Done (recent)
- [x] T-154 check_all #8 exit 0 (1637 tests in 266 suites, L1886). Committed and pushed 30c96e21 to claude/v15-phone-eval with `[skip ci]`: MemoryStoreBrainMemory in AmikaCore, plus the phone-eval job in mind.yml.
- [x] T-155 phone-mind (session_01E2FzvkGMu3TTHLq54NUN8D) and the lead were messaged: mind.yml has a phone-eval job; the lead's D-335 steps 1 and 2 are done (L2010, L2011).
- [x] T-156 Held-out run 47508063289 (on adf03c7f) read and reported to the lead (L2010). Shipped brain, judge qwen2.5:7b x2, 84 replies per seed. Seed 1: python 0.692, swift 0.687, gap -0.005. Seed 2: python 0.685, swift 0.696, gap +0.011. Rules ok seed 1 0.833 to 0.869 (python to swift), seed 2 0.810 to 0.833.
- [x] Merged the lead's a5ca8056 into claude/v15-phone-eval as fa2a4930 (local). Conflicts in memory/ resolved; the librarian's sync ran; 20 tests pass (test_mind_phone_eval.py and test_character_workflow.py). Note ids: D-332 to D-337, F-ci-92, F-tools-55, F-phone-20 (governor test failed once under load), F-phone-21.
- [x] Run 47503796982 (3e720fc9) cancelled: the Swift setup failed with exit 132 because `| head -1` closed the pipe before the brain's `bye` reply; the fix reads the whole answer first. Recorded as D-328, F-ci-89 and F-phone-20 (the MindGovernor flake).
- [x] T-147 check_all exit 0 at L1715 (1632 Swift tests in 265 suites); pushed adf03c7f [skip ci] and dispatched held-out run 47508063289 on it (also T-116, R-011)
- [x] T-153 check_all exit 0 on the phone-eval merge state: 1632 Swift tests in 265 suites passed, including 'Her memory on the iPhone: parity with memory.py' (L1499). Commit and push still to do.
- [x] T-151 phone-mind's MindLlamaEngine landed: pushed 27ea2634 on claude/v15-phone-mind, merged by the lead in 30e0f524 and into claude/v15-phone-eval at 7196de25 (also T-151)

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- check_all: `.github/scripts/check_all.sh` with `export PATH=/opt/swift/usr/bin:$PATH`. It runs past 10 minutes: run it in the background (log to scratchpad) and read the log; never start a second copy. Last exit 0 at L1886 (1637 tests in 266 suites).
- Foreground waits over 600 s move to the background (F-tools-50 / E176): use a background wait with run_in_background and read its output file.
- Held-out run 47508063289 on adf03c7f: heldout, seeds 1,2, models gemma3:4b, brains python and swift, gguf phone. Report at /tmp/claude-0/s/718606403280/scratchpad/report.log. Swift brain = llama.cpp b13004, MindLlamaEngine, BrainSession, MemoryStore; CPU, 4 threads, ctx 4096.
- PhoneEval's tests and amika-phone-turn-mind need `LD_LIBRARY_PATH=AmikaCore/MindLlama/.llama/lib`; without it: `error while loading shared libraries: libggml.so.1: cannot open shared object file`.
- Lead's branch: claude/epic-brown-wgr4lg at a5ca8056 (merged into claude/v15-phone-eval at fa2a4930, local).
- MindGovernorTests.resignActiveCutsAGPUReplyAndNoGPUWorkFollows failed once under check_all load (F-phone-20); it passed 3/3 alone.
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
