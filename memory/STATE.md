---
title: State
type: state
through: "2026-12-05T07:38:03.090Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I pushed the notes on their own (7b0cde6). The code that's still uncommitted waits for check_all to pass before it goes up. That batch holds: - the Delete All entry for her saved prefix, plus a test for it; - `PhoneMind.swift`, back in the app; - the llama.cpp framework script, with its wiring in project.yml and ci.yml. Mind run 47494827379 (`ollama-ids`) is still waiting in the queue.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

## Next
- [ ] T-155 After check_all passes: push the Delete All + PhoneMind + XCFramework batch with [skip ci]
- [ ] T-156 Fetch the ollama-tokens artifact from Mind run 47494827379 into AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/ollama_tokens.json; check render and token parity on 50 turns; check /api/show top_k/top_p
- [ ] T-148 Then run mind.yml linux (20-turn parity: restored vs cold must be 20/20; report the one-pass gap), then app (macOS), then proxy (macOS), one macOS at a time
- [ ] T-146 Check whether Opus runs again (weekly limit reset Dec 5 01:00 UTC, now passed). If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-154 After check_all passes: apply the drafted ci.yml cache and fetch step (scratchpad ci_step.yml; ci.yml not yet touched) and link MindLlama in project.yml (not yet touched). Commit.
- [ ] T-151 [blocked] Run tools/mind/fetch_llama_xcframework.sh (written at L938, not run) and compile the held PhoneMind.swift (scratchpad PhoneMind.swift.held, observers already @Sendable). Blocked on the lead's T-147 answer and the DeleteAll OK.
- [ ] T-149 phone-mind: make Fixtures/ollama_tokens.json by running tools/mind/ollama_tokens.py where Ollama and gemma3:4b exist (mind.yml's ollama-ids job). Until then the MindLlama test 'MindLlama: her prompt, token for token' fails with 'Fixtures/ollama_tokens.json is missing' (the 1 issue, L839).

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
- `memory/STATE.md`, `memory/.records.jsonl`: notes pushed as 7b0cde6 (checkpoint); the notes commit 9348a6a came before.
- `docs/mind/RUN.md`: jobs line set to `jobs: ollama-ids`; pushed in 3776b9d, which started Mind run 47494827379. Git status at L1105 still shows it modified.
- `.github/workflows/mind.yml`: uncommitted. Jobs linux, app and proxy; the app job runs tools/mind/fetch_llama_xcframework.sh --official and builds for the simulator and unsigned device; build filters use awk NR<=60 instead of head (SIGPIPE).
- `tools/mind/fetch_llama_xcframework.sh`: untracked, not committed, made executable (L1101). Builds the ios-sim slice from the pinned llama.cpp b13004 commit and assembles AmikaCore/MindLlama/Vendor/llama.xcframework. Approved by the lead (D-271). Run on macOS, not on this Linux PC.
- `AmikaPhone/Services/PhoneMind.swift`: untracked, restored from PhoneMind.swift.held into the app; observers are @Sendable. Goes with T-155.
- `AmikaCore/Sources/AmikaCore/DeleteAll.swift`: uncommitted. Adds the mindState store case and her prefix-state wipe, approved by the lead (L1017).
- `AmikaPhone/Models/PhoneModel.swift`: uncommitted. wipeThisPhone calls the PhoneMindFiles deleteAll.
- `AmikaCore/Tests/AmikaCoreTests/MindTests.swift`: uncommitted. Adds MindDeleteAllTests (wipeThisPhoneDeletesHerPrefixState); 21 tests in 6 suites passed (L1080).
- `AmikaCore/MindLlama/Package.swift`: uncommitted. XCFramework binary target from Vendor/llama.xcframework.
- `AmikaCore/MindLlama/.gitignore`: uncommitted change (git-ignores the Vendor framework).
- `project.yml`: uncommitted. MindLlama package added and linked to AmikaPhone.
- `.github/workflows/ci.yml`: uncommitted. llama.xcframework cache step (key from the script's hash) and fetch step, from scratchpad ci_step.yml; yaml checked.
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`, `AmikaCore/Sources/AmikaCore/Mind.swift`, `AmikaCore/Sources/AmikaCore/MindGovernor.swift`, `AmikaCore/Sources/AmikaCore/MindChatTemplate.swift`, `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: committed in fd0979b and 2002b13, pushed in 9348a6a.

## Done (recent)
- [x] T-150 check_all (task bcnqcxogp, log check_all2.log) passed: 1082, 341 and 3602 pytest passes, check_guards 15 guards clean, and swift test 1526 tests in 247 suites; ALL PASSED, exit 0 (L1042). Its first run had failed on Delete All, lint_isolation and scripts pytest (also R-011, R-003)
- [x] T-152 the lead approved the two DeleteAll.swift additions (a `mindState` store case and wiping her prefix state) (also T-151)
- [x] T-147 The lead approved fetch_llama_xcframework.sh mixing the release slices with a sim slice built from the pin (D-271) (L1017) (also T-147)
- [x] T-153 claude/v15-phone-mind pushed at 9348a6a with the engine, prefix cache, governor, MindLlama, Ollama gemma3 template and the docs/mind filter, after check_all passed. PhoneMind.swift and the Delete All change were NOT in that push (also R-011, R-003)
- [x] Pushed 3776b9d (docs/mind/RUN.md only) to start Mind run 47494827379 (ollama-ids); the ci.yml paths-ignore skipped the macOS jobs (L1056, L1060).
- [x] Pushed 7b0cde6: notes only, [skip ci] (L1147).
- [x] phone-mind: fresh builds save, clear and restore their prefix; built vs fresh-engine restore max_abs_diff went from 1.1574 to 0 (L600, L656).
- [x] phone-mind: local parity on 3 turns: restored == cold 3 of 3, restored == one-pass 1 of 3; restore 41 to 58 ms (L673).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004 (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch claude/v15-phone-mind: origin head 7b0cde6 (notes), 3776b9d (docs/mind/RUN.md), 9348a6a (code). Local uncommitted batch is the one in T-155.
- Scratchpad for this session: /tmp/claude-0/s/484831841817/scratchpad (check_all2.log, check_all3.log). Task output files: /tmp/claude-0/-home-user-Amika-Watch/fa7f166a-1004-526b-a080-876235eb439e/tasks/ (bfmmt9qr6.output, bcnqcxogp.output).
- Swift on this Linux PC: /opt/swift/usr/bin/swift (6.2.4). Run AmikaCore tests in the background; a foreground run is killed at the time limit (F-build-03).
- Lead's cross-session message: push with [skip ci] even if unfinished, as long as swift test passes; mark the public API with doc comments; send signatures one line each. The lead renumbers D-271..274 at merge. The lead is sending signatures to phone-turn, phone-pocket and phone-eval, and told them to fetch fd0979b.
- Lead's words, L1017: "Delete All removing her prefix state is right: it holds nothing of his and is rebuilt on the next reply."
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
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
