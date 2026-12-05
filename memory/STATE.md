---
title: State
type: state
through: "2026-12-05T08:57:32.287Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The persona change is held up by one file outside my list. I've asked the lead whether I may commit it and won't push until they answer. - **What failed:** the lead's merge added a Swift-brain parity fixture, `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json`, which records her prompt. With my persona change, `check_all.sh` fails on it in two places: the Python freshness test and the Swift parity test. - **What I checked:** `record_turns.py` regenerates the fixture on my tree (280 turns, exit 0). On the lead's own tree, `--check` passes and prints the same "turn failed: EmptyReply"…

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
- [ ] T-149 Lead: answer whether the her-warmth worker may commit the regenerated `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json` (asked at L726). Until then nothing past c1c1900 is pushed on `claude/v15-her-warmth`.

## Next
- [ ] T-150 [in progress] Background `check_all.sh` on the local tree (cab5029, 976254a, with the regenerated brain_turns.json uncommitted): task by9g9k1nn, output /tmp/claude-0/-home-user-Amika-Watch/1e93b0ad-97a3-5225-b570-a5084253b9ed/tasks/by9g9k1nn.output, log /tmp/claude-0/s/096234784059/scratchpad/check8.log, ends with 'check_all exit N'. Do not start a second copy. Read its exit line.
- [ ] T-151 [blocked] Push cab5029, 976254a and a36534b to `claude/v15-her-warmth` only after check8 exits 0 and the lead answers about the fixture; commit the fixture as its own commit first.
- [ ] T-152 After the push, dispatch character.yml on her branch and on the lead's (epic-brown-wgr4lg): held-out on seeds 1,2 and the crisis set; on her branch alone: week, follow-up, memory-long. Then a cost run for the token count Ollama reads (not measured yet). Also check whether the round-1 spoken regression (F-character-80) is fixed in shipped warmth-r3a; its spoken was 0.608 on tune seed 1.
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review. T-144:…
- [ ] T-146 [in progress] Check whether Opus runs again. The weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time). Still open: T-113 and T-123 (background check_all on claude/v15-phone-amika for the three Home fixes; do not start a second copy; read its exit line from…
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review on Opus if it has reset). Merge those that pass. Also T-140: review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time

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
- `amika-brain/amika_brain/persona/persona.md`, `format.md`, `examples.json`: now warmth-r3a's files, committed locally as cab5029 and not pushed; 8,517 characters (was 8,581).
- `amika-brain/tests/test_persona.py`: the last example is checked as his silence answered in a few words that name nothing; the prompt-length cap is checked.
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json`: regenerated by `amika-brain/tools/record_turns.py` (280 turns, exit 0); not committed; waits on the lead (T-149).
- testkit/evals/character/variants/now-lean/examples.json (unverified) and now-lean-noday/examples.json (unverified): synced to the shipped examples (cab5029), as F-build-45 requires.
- `testkit/evals/character/variants/warmth-r2b/`, `warmth-r3a/`, `warmth-r4/`: removed with git rm in cab5029; no warmth-* tune variants remain on the branch.
- `memory/` (STATE.md, decisions.md, findings/character.md, findings/ci.md): merge conflicts from the lead's epic-brown-wgr4lg; STATE.md taken as the lead's; merge committed as 976254a, notes as a36534b (local).
- `testkit/evals/character/variants/warmth-r4/examples.json`: knee example changed to 'A week is too long. Please see a doctor, okay? I worry.' and pushed in c1c1900 (the variant was deleted later).
- `.github/workflows/character.yml` (from the lead's merge): adds `brains` and `gguf` inputs; defaults keep the Python brain on Ollama, so runs stay comparable.
- tune-$r.log and ../leadcheck.log (scratchpad only): the round 4 report log and the lead tree's `record_turns.py --check` output.

## Done (recent)
- [x] Round 4 tune run 47497271622 (success) on c1c1900: warmth-r3a ALL 0.706 / 0.726 (format breaks 6 / 3); warmth-r4 ALL 0.693 / 0.686 (format breaks 8 / 8). Round 4 lost.
- [x] check_all exit 0 on c1c1900 after warmth-r4's knee example was cut to one question; pushed c1c1900 and started the round 4 tune.
- [x] Shipped warmth-r3a's persona as cab5029 (local): averages ALL 0.719 across two tune windows against 0.714 for r2b, within noise; warmth about 3.2.
- [x] Merged the lead's epic-brown-wgr4lg into claude/v15-her-warmth as 976254a; the lead's character.yml inputs came in with it.
- [x] Round 3 tune run 47490135780 and round 2 run 47485904273 (warmth-r2b best on round 2) are recorded in F-character-81.
- [x] Her-warmth round 2 tune run 47485904273 (success) on claude/v15-her-warmth at 403c31e: warmth-r2b ALL 0.721 / 0.716 (best); control warmth-quiet-last 0.710 / 0.705; warmth-r2a 0.709 / 0.706.
- [x] Her-warmth round 3 tune run 47490135780 on 64088d9 (failure): warmth-r2b ALL 0.713 / 0.707, warmth-r3a 0.706 / 0.738, warmth-r3b 0.723 / 0.700 (seed 1 incomplete, one shard failed on the Ollama download; see F-ci-84).
- [x] Merged the lead's 0cc0727 into claude/v15-her-warmth (merge bbe8577 with round 3 variants); check_all exit 0 (check4.log, 'ALL PASSED'); pushed as 64088d9.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Fixture fix: `python amika-brain/tools/record_turns.py` from the repo root (280 turns). The 'turn failed: EmptyReply' lines are normal; the lead's tree prints them too. `--check` reports staleness.
- Failure before the fix: test_brain_swift.py::test_turn_vectors_are_current raised `AssertionError: brain_turns.json is behind the Python brain: run amika-brain/tools/record_turns.py`, and Swift BrainParityTests.everyRecordedTurnIsEqual failed.
- Round 4 knee failure: test_every_variant_loads_as_her_persona_and_its_examples_keep_her_own_rules raised `assert ['many_questions'] == []`. The eval allows at most one question per reply.
- Bars for her-warmth: held-out ALL within 0.04 of the lead's held-out ALL (lead run 47449967690: 0.687 and 0.688, warmth 3.15 and 3.18). Warmth must be at least the lead's warmth + 0.3 (seed 1 would need about 3.45). Warmth has stayed near 3.2 on tune through rounds 2 and 3.
- Prompt cap: her prompt must stay under 8,581 characters; shipped warmth-r3a is 8,517.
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
