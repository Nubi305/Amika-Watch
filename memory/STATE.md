---
title: State
type: state
through: "2026-12-05T06:07:05.748Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed round 5 locally as f341c0f; nothing from this round is pushed yet. The full local check is running, and the push waits for it to pass. **What round 5 adds:** - **Learning after a Talk:** once her reply has gone out and 20 quiet seconds pass, she asks her own model what the exchange says about him, as the Python brain does. - **What stops or skips it:** a new turn stops a call in flight and nothing from it is saved. A turn the crisis screen flagged is never learned from, and neither are her own notes or turns her memory didn't save. A reply that isn't valid JSON saves nothing and…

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
- [ ] T-183 User: run the not-measured phone items on a real iPhone (iOS file access while locked, her mind's load time, first sound, memory, heat, learn-call cost); round 4 and round 5 say these are not measured until then.

## Next
- [ ] T-184 Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-185 If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine
- [ ] T-186 Report round 6 to the lead (@parent) with run ids

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-150 [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)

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
- [in progress] #27 listen-ahead merged locally 06e607f3 (ears 1.84→0.54 s; Intel first sound 1.96–2.97 s sooner); round 2: dropped-turn read cost; check_all running; push after run 47474147288
- [to do] #28 crisis-reach (session_01E2FzvkFbWcPMVeTej6HUA2): Intel crisis screen; blind set kept by lead in scratchpad/blind (today 9/30, 1/29 false)
- [to do] #30 her-warmth (session_01E2FzvmWicWbEU7sJVdYnx4): held-out +0.04, warmth +0.3, anger ≥0.60, silence ≥0.70, prompt no longer
- [in progress] #31 Phone-first plan written (docs/PHONE_FIRST.md, 0a0f0784 local); waiting for the user's go to start 8 workers + crisis-reach round 2
- [to do] #32 Deciding run 47485494026 on 0cc07275 (two iPhone shards + listen-ahead Swift); check-in 07:02 UTC
- [done] #26 her-day rounds 4+5 merged and pushed (31415634, [skip ci]); deciding run waits for phone-amika's wiring-thread fix
- [done] #25 Wave 8 done: fast-mind (not shipped, tools merged 04c156f3), her-day rounds 4+5 merged; lead pushed at 4835c23c
- [done] #29 Deciding run 47474147288: apple timed out at 115 min (no test failure known); suite sharded (0cc07275); next deciding run 47485494026
- … 15 done earlier

## Files
- `memory/`: notes commit 7c7c55a area; notes commits are local after the round 4 push and must be pushed with the code (`Notes [skip ci]`). Before committing memory/ files, check the diff.
- `AmikaCore/Sources/AmikaCore/BrainLearn.swift`: BrainLearner (her learn call after a kept Talk, stop on a new turn, Delete All drops the queue) and MindGovernorLearnMind (f341c0f, not pushed).
- `AmikaCore/Tests/AmikaCoreTests/BrainLearnTests.swift`: 9 Linux tests for the learner, plus 2 for the governor adapter (MindGovernorLearn); all pass (f341c0f, not pushed).
- `AmikaPhone/Models/PhoneModel.swift`: calls PhoneHerMind.shared.heard() at the start of each Talk path (answerAudio, the typed path, phoneTurn) so a learn call stops (f341c0f, not pushed).
- `AmikaPhone/Services/PhoneHerMind.swift`: holds the learner, HerTurnEnding (her kept turn, read once her reply has gone out), and the learn after a reply (f341c0f, not pushed).
- `tools/learncost/Package.swift` and `tools/learncost/Sources/LearnCost/main.swift`: a runner proxy that measures her turns with and without the learn call on MindLlamaEngine; `--smoke` runs one learn call alone (f341c0f, not pushed).
- `.github/workflows/learn-cost.yml`: Linux only, runs tools/learncost with her pinned GGUF; started by a change to docs/learncost/RUN.md (f341c0f, not pushed).
- `.github/scripts/test_learn_cost_workflow.py`: 3 tests of the workflow file; they pass (f341c0f, not pushed).
- `docs/learncost/RUN.md`: one line per learn-cost request; the first request is phone-turn round 5 (not pushed).
- `docs/compile/REQUEST.md`: the round 4 line (7c7c55a) is in it; the merge kept the lead's probe line last (pushed).
- `AmikaCore/Sources/AmikaCore/HerMemoryFiles.swift`, `TurnVerdicts.swift`, `AmikaCore/Tests/AmikaCoreTests/PhoneTurnRound4Tests.swift`, `AmikaPhone/Services/PhoneHerMind.swift`: round 4 code (a619b31), pushed in 7c7c55a.

## Done (recent)
- [x] Compile run 47525390079 on 019afd5 succeeded (apple job and every test target built). Round 4 reported to the lead; the lead branch merged was d047b64, not the 2209 hash first written.
- [x] Lead branch claude/epic-brown-wgr4lg (d047b64) and claude/v15-phone-mind (ea6d243, MindSampling.json) merged into claude/v15-phone-turn: 959a545 and the round 5 base.
- [x] Phone-turn round 5 code committed locally as f341c0f: her learn call after a kept Talk, tested on Linux (11 tests pass); not pushed.
- [x] T-148 Phone-turn round 3 pushed at 79236fc (code 3de40a7): check_all.sh passed locally (AmikaCore 1699 tests in 280 suites; Bridge 3661 passed, 21 skipped; amika-brain 1113 passed); compile.yml 47516591664 succeeded on a320a2e; reported to the lead, who accepted it and merged it locally.
- [x] Lead branch fb088c1 merged into claude/v15-phone-turn as efef14e (round 4 base), with no conflicts after the notes commit.
- [x] T-051 desktop-c reached 18 of 18 Mac UI tests in run 47052876123 and its code is merged; only its notes commit f6978657 is not.
- [x] T-072 and T-127: Mac app Touch Bar item closed by the same desktop-c result (no longer blocked).
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix (SegmentStream reads tags first); fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] listen-ahead brief committed (4835c23c) and sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v).
- [x] Lead at 419bea4 holds talkloop, alerts, redteam, listening, lab, heart, design, pairing and installer; the lead merged heart (D-49 verified; B5 follow-up), design f248378 with pairing 22904fb, installer c8870e9 and lab 698eb8f during the account limit (E178).
- [x] Lead merged lite and watch-interaction at 4bf6a56.
- [x] C1: OpenAmika-on-Mac study finished (docs/OPENAMIKA_ON_MAC.md); D-53 and D-54 recorded.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Round 5: the learn call runs after her reply has gone out and 20 s of quiet; a new turn stops it (`_stop_learning` in brain.py); a flagged crisis turn is never learned from; a reply that does not parse as JSON stores nothing and is counted. Port of brain.py `_archive` → `_learn_later` → `_learn`.
- Swift on this Linux PC: `export PATH=/opt/swift/usr/bin:$PATH` before swift build or swift test (F-build-65).
- Tiny-model check: stories260K.gguf gave `model failed: MindError` on every full turn (prompt=0); `LearnCost --smoke` on the same file ran one learn call: prompt=405 read=405 generated=40. Not a measurement.
- Push rules: never push while a macOS run is in progress (R-010); while the macOS jam lasts, `[skip ci]` on intermediate pushes (R-011); push only after check_all exits 0 (R-003, R-004) (also F-ci-66)
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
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
