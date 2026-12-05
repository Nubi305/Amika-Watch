---
title: State
type: state
through: "2026-12-05T12:52:08.317Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lead's JSON grammar item is built and tested locally, but nothing is committed or pushed yet. check_all is running on it, and Mind run 47519931896 (linux, proxy) is still in progress. **The grammar:** - Reply settings can now carry an optional grammar. A new JSON setting picks the most likely token at each step and must produce one JSON object, which is what Ollama's `format: "json"` gives the Python brain. - The engine applies the grammar before anything else picks a token. A grammar llama.cpp can't read now throws a new `badGrammar` error. **Tests:** - **Tiny model:** under a short…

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
- [ ] T-159 Lead: renumber the colliding note ids. From the phone-mind merges: D-279 duplicated the lead's D-315 (the agent kept D-315); the merge of b797eff added a second set of D-338 to D-352 and F-build-78 and F-build-79 appear twice; F-mind-17 and F-mind-18 each appear twice; F-build-78 names two notes (also T-159)

## Next
- [ ] T-171 [in progress] Mind run 47519931896 (head 0757177, jobs linux then proxy) was still queued at its plan job at 12:29:40Z. Monitor brkxdk5mt watches it (30 min). When the proxy job finishes, read the per-run lines for repack 0 (15 min limit) and repack 1 (10 min limit). Report to the lead: restore ms, tokens read, prefill tok/s, first token and decode, labelled as a proxy on the macos-15 runner, not the user's phone. Metal, peak memory and battery stay not measured. If repack 1 hits its limit, record it as hung with the last line printed.
- [ ] T-175 [in progress] Lead's JSON grammar item (cross-session message, L3241): built and tested locally, not committed. The MindLlama suite passes 20 of 20 (L3346). check_all plus check_guards runs in background task bqb9gjggh, logging to scratchpad check_all9.log; read its `check_all exit` line (R-003) before committing. Then push after run 47519931896 has no macOS job running (R-010, R-011), and…
- [ ] T-173 [blocked] Push the local notes commits, `3340a0a7` (Notes [skip ci]) on top of c60825f and 4e75c86 (F-mind-23, F-mind-24 included), with `[skip ci]`, together with the T-175 grammar commit. Blocked until run 47519931896 has no macOS job running (R-010).
- [ ] T-174 Send the lead answers 2 and 3 of the cross-session question: 2 is the cross-turn KV estimate (F-mind-24; nothing changed, about 148 tokens per turn instead of up to 485 at p50 with a full history); 3 is Metal (none on the macos-15 arm64 runner; GPU prefill stays not measured, real phone only). Answer 1 was already sent at L3056.
- [ ] T-172 After the proxy job ends: set `jobs: app` in docs/mind/RUN.md for the app run (simulator build, launch, unsigned device build), once only one macOS job runs at a time (R-010, R-011). Send the lead the run id. After the app run, the lead merges claude/v15-phone-mind; send the lead the final branch head.
- [ ] T-165 After run 47512835244 ends: add one line under the 'lead: first request' entry in docs/compile/REQUEST.md naming claude/v15-phone-mind and why (AmikaPhone changed), push without `[skip ci]` so compile.yml starts, and send the lead the run id and head.
- [ ] T-166 Keep the phone-eval job last in .github/workflows/mind.yml (test .github/scripts/test_mind_phone_eval.py pins it, on claude/v15-phone-eval at 30c96e21); if it must move, tell phone-eval.
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)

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
- [ ] T-170 [in progress] Guard test `.github/scripts/test_macos_jobs_select_xcode26.py` now passes 3 of 3 after the agent refined it to ignore quoted tool names and version queries; ci.yml install-macos was judged a false positive, so no selection line was added there (see D-346). check_all plus check_guards is running in background task buy6g9b69; read its log for the `check_all exit` line (R-003).…
- [ ] T-167 Other open items, not re-read in this session and unchanged: T-147 (watch the 8 phone-first workers listed in scratchpad phone_workers.txt; crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026: green -> ff main 0cc07275), T-113, T-123, T-124, T-116, T-125, T-140, T-141, T-142, T-143, T-144, T-145, T-146 (see the prior state).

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
- `AmikaCore/Sources/AmikaCore/Mind.swift`: MindSampling gains an optional `grammar`, a `jsonObjectGrammar` string and json(maxTokens:) (unverified); MindError gains `badGrammar`. Local only, not pushed (lead's grammar item, L3254 to L3269).
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`: sampler(_:vocab:) (unverified) throws and applies the grammar first, via llama_sampler_init_grammar; MindLlamaLog keeps marks valid after its 200,000-character cut (L3345). Local only, not pushed.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: grammar tests `aGrammarMakesTheGreedyReplyOneJSONObjectAndEnds`, `aGrammarLlamaCppCannotParseIsAnError` and `aConstrainedGreedyLearnReplyOnGemma3IsOneJSONObject` (serialized suite, runs where the gemma3 file is present). Full suite 20 of 20 passes. Local only, not pushed.
- `AmikaCore/Tests/AmikaCoreTests/MindTests.swift`: added `onlyTheLearnCallsSamplingHasAGrammar` and a Codable check for the grammar field; not yet run under check_all. Local only. (checked 2026-12-05: `AmikaCore/Tests/AmikaCoreTests/MindTests.swift` exists on disk)
- `memory/`: local notes commit 3340a0a7 ('Notes [skip ci]', after 4e75c86) with F-mind-23 and F-mind-24; not pushed (R-010).
- `AmikaCore/MindLlama/Sources/MindBench/main.swift`: `speed` subcommand: one cold turn, then restored runs; each line gives restore ms, tokens read, prefill tok/s, first token, decode. Pushed at 0757177.
- `.github/workflows/mind.yml`: proxy job: one cold turn then 5 restored runs per repack, a limit per repack (15 min repack 0, 10 min repack 1, via perl alarm), job timeout-minutes 60. Pushed at 0757177; keep phone-eval last (T-166).
- `docs/mind/RUN.md`: `jobs: linux,proxy` with a per-run breakdown line. Pushed at 0757177; T-172 changes it to `jobs: app` later.

## Done (recent)
- [x] Answered the lead's first question on first-token time (L3056): restore is used (250 new tokens read, 2,336 cached); restore 40 to 61 ms; cold turn 2,586 tokens in 81,771 ms; restored turn about 10.9 s at about 23 tok/s, which is prefill of the 250 new tokens.
- [x] Lead's JSON grammar item built locally (L3243 to L3346): optional grammar on MindSampling, badGrammar error, learn-call JSON check on gemma3 4B. Not pushed.
- [x] Fixed MindLlamaLog: after the 200,000-character cut, the next model load read its budget as zero (`budgetComesFromLlamaCpp`). Fixed by counting cut bytes so marks stay valid (L3326 to L3346).
- [x] Notes committed locally as 3340a0a7 (L3200); not pushed.
- [x] Mind run 47519931896: plan and linux jobs succeeded; MindBench build passed on the proxy job (L3219, L3355).
- [x] T-164 Proxy run 47514218560 (head dc1376f): repack 0 read (first token median 13,508 ms, generation median 2.99 tok/s on the macos-15 runner); repack 1 ran 36 min without finishing and was cancelled at timeout-minutes 45. Reported to the lead (L2896) (also F-ci-89, F-tools-46, R-002, R-010)
- [x] Saved F-mind-23: held-out turns read 119 tokens after the cached prefix at p50 (p90 161, max 485); history in 7 of 50 turns; her day (63) and context (33) are always new.
- [x] Saved F-mind-24: cross-turn KV estimate; four things in BrainSession's layout break pure appending. Nothing changed.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Scratchpad: `/tmp/claude-0/s/484831841817/scratchpad`. Check log: `/tmp/claude-0/s/484831841817/scratchpad/check_all9.log`.
- Run the MindLlama tests with `env -u LD_LIBRARY_PATH PATH=/opt/swift/usr/bin:/usr/bin:/bin swift test` in AmikaCore/MindLlama.
- Runs from push 0757177: Mind 47519931896 (linux and proxy in progress), Swift coverage 47519931873 (ubuntu-24.04, left running), amika-brain 47519931852 (Linux, left running), CI 47519931862 and Compile 47519931833 (macOS, cancelled).
- Local timing (this container, rough): cold turn 2,586 tokens in 81,771 ms (31.6 tok/s); restored turn 250 new tokens in about 10,800 ms (23 tok/s); restore 40 to 61 ms.
- Under the open JSON grammar the tiny stories model never closes its string and runs to the token limit, so the grammar tests use a short object grammar on the tiny model and the full JSON grammar on gemma3 4B.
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
