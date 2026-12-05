---
title: State
type: state
through: "2026-12-05T07:23:19.997Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Waiting on the second check_all run. The ci.yml step is drafted, and project.yml plus mind.yml wait until check_all exits.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-147 Lead: say whether phone-mind may push a docs/mind/*.md commit without [skip ci] to trigger .github/workflows/mind.yml, and whether we host our own llama.cpp b13004 XCFramework with an ios-sim slice. The 20-turn parity run and the mind.yml trigger wait on this (T-147).
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-152 Lead: OK the two additions to AmikaCore/Sources/AmikaCore/DeleteAll.swift asked for at L912 (a `mindState` store case, and wiping her prefix state in Delete All). PhoneMind.swift stays out of the push, and T-151 waits on this.

## Next
- [ ] T-150 [in progress] Background check_all (task bcnqcxogp; output /tmp/claude-0/-home-user-Amika-Watch/fa7f166a-1004-526b-a080-876235eb439e/tasks/bcnqcxogp.output; log scratchpad check_all2.log) is running; Monitor bu8v774p3 waits for its `check_all exit` line. Do not start a second copy. The first run (ba5kq82ou) failed on Delete All, lint_isolation and scripts pytest. Gate on its exit code, not a pipe (also R-011, R-003)
- [ ] T-153 [blocked] Push claude/v15-phone-mind with [skip ci] (the lead asked for it now, R-011), without PhoneMind.swift. Blocked on check_all exit 0. Then send the lead the public Mind API signatures, one line each (the protocol's stream call, stop, counts, load/leaveGPU), with their doc comments (also R-003)
- [ ] T-154 After check_all passes: apply the drafted ci.yml cache and fetch step (scratchpad ci_step.yml; ci.yml not yet touched) and link MindLlama in project.yml (not yet touched). Commit.
- [ ] T-151 [blocked] Run tools/mind/fetch_llama_xcframework.sh (written at L938, not run) and compile the held PhoneMind.swift (scratchpad PhoneMind.swift.held, observers already @Sendable). Blocked on the lead's T-147 answer and the DeleteAll OK.
- [ ] T-149 phone-mind: make Fixtures/ollama_tokens.json by running tools/mind/ollama_tokens.py where Ollama and gemma3:4b exist (mind.yml's ollama-ids job). Until then the MindLlama test 'MindLlama: her prompt, token for token' fails with 'Fixtures/ollama_tokens.json is missing' (the 1 issue, L839).
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-148 Greedy parity: the 20-turn run (MindBench parity --count 20, unverified) waits on T-147; the 3-turn local run passed (restored == cold 3 of 3, L673).
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-145 Fifteen Fable sessions (tag fable) are running; review each that finishes and merge those that pass.
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main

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
- `AmikaCore/Sources/AmikaCore/MindChatTemplate.swift`: new; Ollama's gemma3 renderer, now the default; committed in fd0979b.
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`: render uses MindChatTemplate (parameter renamed `format` to clear a clash with the `template` property); residentBytes added; committed in fd0979b.
- `AmikaCore/Sources/AmikaCore/Mind.swift`: MindEngine protocol with doc comments; committed in fd0979b.
- `AmikaCore/Sources/AmikaCore/MindGovernor.swift` and `AmikaCore/Tests/AmikaCoreTests/MindGovernorTests.swift`: load/leaveGPU, residentBytes, governor API test; committed in fd0979b.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: token test waits on Fixtures/ollama_tokens.json (T-149); committed in fd0979b.
- `.github/workflows/mind.yml`: push filter now `docs/mind/**` on claude/v15-phone-mind, plus workflow_dispatch; committed in fd0979b.
- `tools/mind/fetch_llama_xcframework.sh`: new; builds the ios-sim slice from the pinned llama.cpp commit and assembles AmikaCore/MindLlama/Vendor/llama.xcframework. Not run yet; uncommitted.
- `AmikaPhone/Services/PhoneMind.swift`: removed from the index (staged deletion) and moved to the scratchpad; not pushed until Delete All covers her prefix state.
- `PhoneMind.swift.held` (scratchpad, with a pm_check copy): the held PhoneMind with PhoneMindFiles.deleteAll() and @Sendable observer closures.
- `memory/` (STATE.md, findings, .records.jsonl): committed in fd0979b.
- `pm_check/AmikaPhone/Services/PhoneMind.swift`: written (L982)
- `Tests/AmikaCoreTests/MindTests.swift`: written (L805)

## Done (recent)
- [x] phone-mind: committed locally 2002b13 (engine, prefix cache, governor, MindLlama, docs/mind filter, AmikaPhone.entitlements) and fd0979b (Ollama gemma3 template, phone-pocket's calls, memory notes). Not pushed (L782, L906).
- [x] phone-mind: Mind tests pass, 26 (swift test --filter Mind (unverified), L899). MindLlama: 15 of 16 pass; the Ollama fixture test is the one failure (L839).
- [x] phone-mind: check_all run 1 (ba5kq82ou) ran pytest to 3602 passed, 19 skipped (L846), then failed on Delete All, lint_isolation and scripts pytest (L873, L977).
- [x] phone-mind: MindEngine protocol and governor doc comments added; residentBytes exposed (L849 to L902).
- [x] phone-mind: restore gap explained: the saved gemma3 prefix state is byte-identical to the one read back (169,435,320 bytes, 0 differ); the logit gap comes from the cell layout past the SWA ring (L635, L644).
- [x] phone-mind: fresh builds now save, clear and restore their prefix; built vs fresh-engine restore max_abs_diff went from 1.1574 to 0 (L600, L656).
- [x] phone-mind: local parity on 3 turns: restored == cold 3 of 3, restored == one-pass 1 of 3; restore 41 to 58 ms (L673).
- [x] Notes: F-mind-11 saved, F-mind-08 superseded and archived; F-phone-06 corrected; progress message sent to the lead (L737).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004 (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch claude/v15-phone-mind. Local commits 2002b13 and fd0979b; nothing pushed yet.
- Lead's cross-session message (L772): push now with [skip ci], even unfinished, as long as swift test passes; mark the public API with doc comments; send signatures one line each. The lead renumbers D-271..274 at merge (they collide with other branches).
- check_all: bash .github/scripts/check_all.sh > <log> 2>&1; echo "check_all exit $?" (unverified). This session's scratchpad: /tmp/claude-0/s/484831841817/scratchpad.
- Swift: PATH=/opt/swift/usr/bin:$PATH (Swift 6.2.4). AmikaCore: swift test --filter Mind (unverified). MindLlama: `swift test` in AmikaCore/MindLlama.
- Delete All guard: test everyStoringCallInTheAppsIsAListedStore (AmikaCore/Tests/AmikaCoreTests/DeleteAllTests.swift:24) failed on `AmikaPhone/Services/PhoneMind.swift FileManager.default.urls(for:`.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
