---
title: State
type: state
through: "2026-12-05T14:04:52.295Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Phone-mind: cross-turn LCP KV reuse pushed (d88fc081 code [skip ci], a0f8380d RUN.md jobs: proxy) after merging lead d047b645; check_all exit 0, guards clean, MindLlama 24/24. Proxy run 47528450478 (Mind) in progress: MindBench chat 14 turns reuse 0 then 1; report table and three bars to the lead (@parent) when done. Also tell lead: amika-brain run 47519931852 failed test_context_vectors_are_current (No module named pydantic, not mine); duplicate note ids D-365..367, F-build-90/91, F-ci-94 flagged. F-mind-27: KV bytes fix (266,338,304 bytes gemma n_ctx 4096 locally).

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
- [ ] T-179 Lead: `amika-brain.yml`'s `tests` job installs no pydantic, so `test_context_vectors_are_current` fails on run 47519931852 (07571773, job 145673768418). The other two amika-brain jobs pass; this is not from the phone-mind branch.

## Next
- [ ] T-178 MindBench chat bench plus mind.yml proxy: a made-up 14-turn chat with and without reuse; per turn first token, prefill tok/s, read, LCP; peak RSS (getrusage), n_ctx, KV bytes (the proxy budget showed kv 0: check the log parse on gemma); reply re-tokenization mismatch count. Bars: turn 12 first token ≤ 1.5× turn 2; greedy identical; RSS ≤ today + 10%
- [ ] T-180 T-113, T-123, T-170 [in progress] Background check runs: read each log's `check_all exit` or EXIT line (T-113 log /tmp/claude-0/s/415220326351/scratchpad/check_all.log; T-123 task blysg3acv; T-170 task buy6g9b69, R-003). Do not start second copies; the T-113 run began before the last Home edits.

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
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`: cross-turn LCP reuse (`reuseAcrossTurns`, held token ids, `keep()`, reuse branch in `reply()`), off by default; buffer-size lines kept apart from the log cut (F-mind-27). Pushed in d88fc081.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: 14-turn reuse test, prefix-change fallback test, `bufferSizesOutliveTheLogsCut`, gemma KV-bytes check. 24 of 24 pass on Linux. Pushed in d88fc081.
- `AmikaCore/MindLlama/Sources/MindBench/main.swift`: `chat` mode (reuse off or on, 14 turns, per-turn JSON, RSS, KV, re-tokenization mismatches). Pushed in d88fc081.
- `.github/workflows/mind.yml`: proxy job runs two `MindBench chat` runs (reuse off, then on), each with its own time limit; artifact path `chat-*`. Pushed in d88fc081.
- `docs/mind/RUN.md`: `jobs: proxy` (only the proxy job runs). Pushed as a0f8380d after the code push.
- `tools/mind/chat_reuse_report.py` and `.github/scripts/test_chat_reuse_report.py` (3 pass): per-turn table and the three bars. Pushed with the code.
- `memory/`: notes merge 8d72e56d of the lead's d047b645 into claude/v15-phone-mind. Duplicate note ids D-365, D-366, D-367, F-build-90, F-build-91, F-ci-94 need renumbering by the lead.

## Done (recent)
- [x] T-176 Cross-turn KV reuse by LCP in MindLlamaEngine (off by default, D-378) built and pushed as d88fc081 [skip ci] after merging lead d047b645.
- [x] T-173 Pushed the code as d88fc081 with [skip ci], then RUN.md alone as a0f8380d (`jobs: proxy`), so ci.yml and compile.yml did not start. Mind run 47528450478 started.
- [x] T-177 Linux tests before the push: check_all exit 0, guards clean, MindLlama 24/24.
- [x] F-mind-27: gemma's `MindBudget.kvBytes` read 0 because the 200,000-byte log cut dropped the `KV buffer size` lines; fixed, local gemma KV 266,338,304 bytes.
- [x] 540888c9 pushed on claude/v15-phone-mind: JSON grammar (ea6d2431) plus the merge of the lead's fb088c10. check_all passed (AmikaCore 1,701 tests, MindLlama 20/20, guards clean) after rebuilding the stale release amika-phone-turn (F-build-89); brains tests 12/12.
- [x] 8d72e56d (local, not pushed): merged the lead's d047b645 (58b85d3d PocketUITests, b4a63919 check_all) into claude/v15-phone-mind. Duplicate note ids D-365, D-366, D-367, F-build-90, F-build-91, F-ci-94 now appear twice; flagged to the librarian for renumbering.
- [x] Local Linux smoke of `MindBench chat` (gemma3 4B, 4 threads, 3 turns): reply identical with and without reuse; turn 3 read 139 tokens in 3,093 ms without reuse and 106 tokens with reuse (kept 2,369). Proxy and bench numbers only; not the phone.
- [x] Told the lead (grammar and merge) and phone-eval (learn call can use MindSampling.json). Lead replied: merges 540888c9 after its push, fixed the check_all quirk in b4a63919, and said go ahead with the LCP round on its bars.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch claude/v15-phone-mind: pushed head d88fc081 (code, [skip ci]) then a0f8380d (RUN.md). Mind proxy run 47528450478 is in progress.
- Full local check: `PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh > <log> 2>&1`; it takes more than 600 s, so run it in the background.
- MindBench chat: `MindBench chat --model GGUF --sha SHA256 --turns eval_turns.json [--reuse 1] [--chat-turns 14] [--max 32] [--out JSON]`. Report: `python3 tools/mind/chat_reuse_report.py chat-reuse0.json chat-reuse1.json`; label it proxy, not the phone.
- Push order for code plus RUN.md (F-ci-98): push the code with [skip ci] first, then a commit that changes only docs/mind/RUN.md. A code push that starts mind.yml also starts ci.yml and compile.yml (macOS), against R-011.
- Local Linux smoke (F-mind-28): reply identical with and without reuse; turn 3 read 106 tokens with reuse vs 139 without. Not the phone or the macOS proxy.
- The macos-15 runner's default Xcode has Swift 6.1; mind.yml selects Xcode 26 first (D-372, F-ci-96).
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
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
