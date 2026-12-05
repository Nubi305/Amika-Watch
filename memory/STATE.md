---
title: State
type: state
through: "2026-12-05T13:05:28.316Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Held-out on the app's path meets the bar on both seeds: Swift is within 0.04 of Python (run 47520861050, commit 1557e39a). | Run | Prefix boundary | Seed 1 python / swift | Seed 2 python / swift | |---|---|---|---| | 47520861050 (app's path) | system + 12 example exchanges (25 messages), as the run itself reports it | 0.674 / 0.686 (+0.012) | 0.668 / 0.694 (+0.026) | | 47508063289 (earlier) | system message only (1 message) | 0.692 / 0.687 (−0.005) | 0.685 / 0.696 (+0.011) | Python's own score moved between the two runs, so each run should only be compared within itself. - **Same prompts:**…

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
- [ ] T-162 [in progress] Round 2 at c2345a4f (learn=on on the Swift brain): runs 47522868723 (memory-long, learn off and on), 47522876068 (follow-up), 47522889642 (crisis), 47522913764 (week, plants none) were dispatched; mapped by dispatch order, so confirm each run's set from its jobs. A background wait (task bu5cwybol) reports when they finish. Then read each python vs swift in one window, report memory-long's learned counts (both brains), in_prompt_missed and contradicted lists, and the Swift learn call's raw answers (LEARN RAW lines). Any bar not run is reported as 'not measured' by name.
- [ ] T-160 [in progress] PhoneEval's executable uses the PhoneMind target (MindLlamaEngine under MindGovernor, read by her turn through BrainMindModel). `PhoneMindTests` and `GovernorTests` still have to pass; then confirm `.github/scripts/swift_brain.sh` and character.yml point at amika-phone-turn-mind.
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-164 Anger dodge on the held-out set: held-out answered<=2 on anger replies was Python 8 of 12, Swift 7 of 12 (both seeds). Keep measuring it; her-warmth owns the fix (lead's message).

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
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).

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
- `AmikaCore/Tests/AmikaPhoneTurnTests/OffPool.swift`: new (c2345a4f and 1557e39a). answer(_:_:) (unverified) runs one channel line on a thread of its own and the test awaits it, so turn tests don't block Swift's shared pool.
- `AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift`: her mind as the app runs it (GovernorMind through BrainMindModel, whole persona prefix restored, MindSampling.her with the turn's seed); learn-call tests added; 22 tests in 3 suites pass.
- `AmikaCore/Tests/AmikaPhoneTurnTests/CoreTests.swift` and `ChannelTests.swift`: turn tests made async and moved off the pool (OffPool.swift); learn=on refused on a turn with no learn call; stub clock fixed to 1_795_162_500.
- `AmikaCore/Sources/AmikaPhoneTurnKit/Core.swift`: CoreTurn takes `any TurnModel`; Model gains learnCall(_:) (greedy, MemoryLearnCall.maxTokens, prefixCount 0) for learn=on.
- `AmikaCore/Sources/AmikaPhoneTurnKit/Pieces.swift` and `Channel.swift`: EvalTurn gains startLearning(_:) and a learn-call op (learnNow, wait_learning, learning flag); Channel's start op takes learn.
- `AmikaCore/Sources/AmikaPhoneTurnKit/Governor.swift`: tap()/failed() helpers replace async lock calls.
- `AmikaCore/PhoneEval/Sources/PhoneMind/PhoneMind.swift` and `AmikaCore/PhoneEval/Tests/PhoneMindTests/PhoneMindTests.swift`: the eval's mind (MindLlamaEngine under MindGovernor); PhoneEngineMind removed.
- `testkit/evals/amika_evals/character/memory_long.py`: counts facts the learn call kept for both brains; logs the Swift brain's raw learn answers (learn_raw); excluded from the printed seeded summary.
- `testkit/evals/amika_evals/character/brains.py`: the swift brain's learn-call account (result: calls, kept, raw); wait_learning on the pipe.
- `testkit/evals/tests/test_brains.py`: swift flow test runs memory-long with learn on; the echo mind's non-JSON answer keeps nothing.
- `memory/findings/phone.md`: F-phone-25 (test deadlock on the shared pool), F-phone-26 (no JSON mode on the phone's engine), F-phone-27 (held-out on the app's path).
- `drops52.txt`: written (L3034)

## Done (recent)
- [x] Lead's b797eff0 (BrainMindModel) merged into claude/v15-phone-eval; the lead's compile.yml 47513740944 was green on it.
- [x] T-161 Held-out on the app's path, run 47520861050 (1557e39a): both seeds within 0.04. s1 python 0.674 swift 0.686 (+0.012); s2 python 0.668 swift 0.694 (+0.026). Prefix boundary as reported: system + 12 example exchanges (25 messages). First-turn prompts identical 70/70 per seed. Reported to lead; hand-read of 51 drops done.
- [x] T-157 Governor/GovernorTests and the full AmikaCore suite pass: 1689 tests in 277 suites (check_all ALL PASSED at c2345a4f).
- [x] T-163 Pushed 1557e39a (eval on BrainMindModel, persona prefix, [skip ci]) and c2345a4f (learn on for the Swift brain, [skip ci]); notes pushed at a2229e84 and after F-phone-27 (also R-011)
- [x] Eval pushed as 1557e39a: the eval's Swift brain now runs on BrainMindModel with prefix = persona.prefixMessages; learn on at c2345a4f (L1, C1).
- [x] Round 2 runs dispatched at c2345a4f: memory-long 47522868723, follow-up 47522876068, crisis 47522889642, week 47522913764; held-out re-run 47520861050 (C1).
- [x] Governor.swift compiles: async lock calls replaced by tap()/failed() (L2518, L2529).
- [x] PhoneEngineMind replaced by PhoneMind; grep found no remaining references (L2568, L2577).

## Open questions
- Lead: should phone-mind add a JSON grammar to MindSampling/MindLlamaEngine for the learn call? Asked at C1 and again; until answered the Swift learn call is read as written (F-phone-26).
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057). Hand-read of run 47508063289 found it in both brains' her-h5 and her-h2 replies.
- Lead: confirm D-288 (Hugging Face as the one public host for the phone's model weights); still awaiting the lead's confirmation.

## Key context
- Prefix boundary: the old EngineMind kept only the system message as the cached prefix; BrainMindModel uses `persona.prefixMessages` = 1 + 2 x examples. Per F-mind-11 a different cache layout can move logits by about 1, so sampled text can differ.
- Held-out run 47508063289 on adf03c7f (system-only prefix): heldout, seeds 1,2, gemma3:4b, brains python and swift, gguf phone; judge qwen2.5:7b x2; 84 replies per seed. Seed 1: python 0.692, swift 0.687, gap -0.005. Seed 2: python 0.685, swift 0.696, gap +0.011. Report at /tmp/claude-0/s/718606403280/scratchpad/report.log.
- Swift: run `export PATH=/opt/swift/usr/bin:$PATH` first (F-build-65). Run swift in AmikaCore/. A foreground swift test passes 600 s and moves to the background; read the output file, never start a second copy.
- Background swift test output: /tmp/claude-0/-home-user-Amika-Watch/8072da25-1f8b-530b-84cf-418661df7791/tasks/baog4o2a2.output.
- Python tests: `amika-watch-bridge/.venv/bin/python -m pytest`. Plain `python3 -m pytest` fails with `ModuleNotFoundError: No module named 'aiohttp'` (L2380).
- Branch claude/v15-phone-eval holds the eval work; local merge 1f3dbbf5 (lead's b797eff0).
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- macos-15 runner image has only the 26.2 SDK (F-ci-83). The daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
