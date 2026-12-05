---
title: State
type: state
through: "2026-12-05T06:46:43.265Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I'm waiting on the full `check_all.sh` run, which is still going (it's on the Bridge pytest step), so nothing is pushed yet and the lead hasn't had a report. All the earlier steps printed no failure, but the pass/fail summary only comes at the end. What's done and committed on `claude/v15-phone-turn` (no CI run yet, so there are no run ids): - **Her turn in Swift:** all 280 recorded turns match the Python brain. That covers the held-out, crisis, gates, week, follow-up and memory-long sets. The prompt is byte-identical, and history, events, spoken text, every gate's fired count and the kept…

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
- [ ] T-148 Wait for the lead's reply on the phone-turn report; re-run amika-brain/tools/phone_turn_vectors.sh after each merge

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-147 [in progress] phone-turn (branch claude/v15-phone-turn): BrainParity (4 tests) and ContextLineParity (5 tests) pass on Linux and the work is committed locally with [skip ci], not pushed. check_all.sh was started in the background (task bexjw31ic, log /tmp/claude-0/s/382474846744/scratchpad/checkall.log, started at L694). Wait for its completion notice, read its tail, and gate on its exit code (`rc=`) and ALL PASSED, not on a pipe (F-tools-16). Do not start a second copy. Only on pass, push claude/v15-phone-turn (R-003), then send the lead one report with the branch head via…
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running (perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife). Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.…
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).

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
- `AmikaCore/Tests/AmikaCoreTests/BrainParityTests.swift`: replays all 280 recorded turns through the Swift turn; 4 tests pass (drift confirmed by a one-character change to persona/format.md, restored).
- `AmikaCore/Tests/AmikaCoreTests/ContextLineParityTests.swift`: new; 5 tests replay context_lines.json (outside-text nets, calendars, day parts, whole lines, moment lines); all pass.
- `AmikaCore/Sources/AmikaCore/ContextLine.swift`: new; Swift port of the Bridge's context line, sanitize nets, calendar parts and moment lines; `withheld` default moved into the body to fix the internal-access error (L587).
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/context_lines.json`: generated by record_context.py; 328 texts, 464 context lines, 40 calendars, 36 moment lines.
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json`: regenerated after record_turns.py kept-turn fix; 280 turns, fired counts honesty 6, crisis 10, recall 10, story 4, canon 13, day 5, name 3.
- `amika-brain/tools/record_turns.py`: kept turns now found by turn_id in current['runs'] (the Bridge's protect and speech_done run after the turn); user_name_after set with setdefault.
- `amika-brain/tools/record_context.py`: new; records the Bridge's context line, nets, calendars and moment lines from its own test texts; pydantic length caps respected.
- `amika-brain/tools/phone_turn_vectors.sh`: new; one command rewrites BrainRules.swift and all three vectors, `--check` verifies (about 19 s).
- `amika-brain/tests/test_brain_swift.py`: new; 5 passed; fails when the Swift vectors are behind the Python.
- `amika-brain/tools/gen_brain_swift.py`: now also reads sanitize.py and moments.py notes into BrainRules.swift (L525).
- `AmikaCore/Sources/AmikaCore/BrainRules.swift`: GENERATED by gen_brain_swift.py; do not edit by hand.
- `AmikaCore/Sources/AmikaCore/BrainPersona.swift`: adds static bundled(_:userName:city:) (unverified), which finds the persona folder in the app bundle.
- `project.yml`: AmikaPhone sources add amika-brain/amika_brain/persona as a folder reference, buildPhase resources.
- `amika-brain/amika_brain/persona/format.md`: appended a test character and restored from a backup (L488); content unchanged.
- `memory/` (STATE.md, decisions.md, INDEX.md, findings/build.md, findings/tools.md, .records.jsonl): committed in the phone-turn commit; D-273 saved there.

## Done (recent)
- [x] phone-turn: Swift turn equals the Python brain on all 280 recorded turns (prompt byte for byte, history, events, spoken segments, fired counts, kept turn); BrainParity passes (also R-003)
- [x] phone-turn: context line equal to the Bridge on 328 outside texts, 464 lines, 40 calendars and 36 moment lines; ContextLineParity passes.
- [x] phone-turn: phone_turn_vectors.sh --check current; test_brain_swift.py 5 passed; lint_plists and check_guards report no problems.
- [x] phone-turn: project.yml copies the persona folder into AmikaPhone's resources; BrainPersona.bundled added.
- [x] phone-turn: decision D-273 saved (her turn and context line in Swift, proved equal by recorded vectors).
- [x] phone-turn: local commit on claude/v15-phone-turn merges origin/claude/epic-brown-wgr4lg (already up to date); not pushed yet.
- [x] phone-turn: `swift build` in AmikaCore passes after the name and closure fixes (L326); the Python generator and the Swift port files are written.
- [x] phone-turn: record_turns.py output is identical across two runs (`cmp` SAME, L374); 280 turns with honesty 6, crisis 10, recall 10, story 4, canon 13, day 5, name 3 gates firing (L382).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Python for amika-brain tools: amika-watch-bridge/.venv/bin/python (amika-brain has no venv of its own).
- Regenerate the phone-turn vectors with `amika-brain/tools/phone_turn_vectors.sh`; `--check` verifies them.
- Not measured: a real model's output on the phone (the vectors replay made-up raw outputs, because artifact downloads are refused, F-tools-46) and the iOS build with the project.yml change (needs macOS).
- Brief: docs/briefs/phone-turn.md. phone-turn owns AmikaCore Brain*.swift and Context*.swift, its generator scripts and the persona copy. Ask the lead before changing amika-brain/amika_brain/ or the Bridge.
- Messaging the lead: SendMessage fails with 'to must be a bare teammate name — there is only one team per session'; use mcp__claude-code-remote__send_message with session_id.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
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
