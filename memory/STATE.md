---
title: State
type: state
through: "2026-12-05T10:44:50.086Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: phone-eval appended a `phone-eval` job at the end of mind.yml on their branch. I'll keep it as the last job when I next edit the file. They also report that the Swift brain on my engine came within 0.04 of Python gemma3:4b on held-out run 47508063289: s1 0.687 vs 0.692, s2 0.696 vs 0.685. That's the lead's deciding bar. Still waiting on the device build.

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
- [ ] T-159 Lead: renumber the colliding note ids from the phone-mind merge (D-279 duplicated the lead's D-315; the agent kept D-315) (T-159).

## Next
- [ ] T-162 [in progress] App run 47506549279 (commit 7f58911, `jobs: app` in docs/mind/RUN.md): setup, XCFramework fetch, xcodegen, the AmikaPhone simulator build with MindLlama linked, and the simulator launch (llama.framework loaded) have passed. The unsigned device build was running at L2329. Read its final step from the log when the run ends; report any step that did not run as 'not measured' (also R-010)
- [ ] T-163 [blocked] Push the local notes commit `0674264` on claude/v15-phone-mind (not pushed; R-010 forbids a push during a macOS run). Push it right after run 47506549279 ends.
- [ ] T-164 [blocked] Lead's request (0578bd73, deciding run 47510274805): merge `0578bd73` into claude/v15-phone-mind after run 47506549279 ends, push, then rerun the app job for launch and device build and send the branch head to the lead.
- [ ] T-165 If the round touches AmikaPhone: also run compile.yml (docs/compile/REQUEST.md, push without [skip ci]) and send the run id to the lead.
- [ ] T-148 After the app run: the 20-turn restore check on Linux (mind.yml linux: restored vs cold must be 20/20; report the one-pass gap), then the proxy job on macOS, one macOS run at a time.
- [ ] T-166 Keep the phone-eval job last in .github/workflows/mind.yml (the test .github/scripts/test_mind_phone_eval.py pins it, on claude/v15-phone-eval at 30c96e21); if it must move, tell phone-eval.
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-167 Other open items from the earlier list, not re-read this session and unchanged: T-113, T-123, T-124, T-116, T-125, T-140, T-141, T-142, T-143, T-144, T-145, T-146 (see the prior state).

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
- `memory/findings/mind.md`: F-mind-17 saved (20-turn greedy parity, restored == cold 20/20, restored vs one pass 12/20 text, logit gap 0.94 to 2.31); the lead renumbers ids at merge.
- memory/ (notes): commit `63f68b9` pushed to claude/v15-phone-mind; commit `0674264` is local only, not pushed.
- `.github/workflows/mind.yml`: linux job prints each turn's logit gaps and restore time to the job log and runs swift test with `set -o pipefail`; phone-eval job exists only on claude/v15-phone-eval and must stay last.
- `docs/mind/RUN.md`: `jobs:` line set to `jobs: app` at 7f58911, which queued app run 47506549279.
- `tools/mind/build_llama_linux.sh`: one compiler family for llama.cpp's C and C++ (clang when present); `git log` shows the commit as 89a2191, the lead accepted it; earlier notes said f5e4617.
- `AmikaCore/MindLlama/`: no source change in this stretch; 16 tests in 4 suites pass.
- `AmikaPhone/Services/ModelDownloads.swift`: fixed by the lead in a5ca805 and merged into claude/v15-phone-mind as b8fd750; not edited by us.
- `memory/STATE.md`: merge of the lead's a5ca805 into claude/v15-phone-mind as b8fd750; kept our version of the conflicted file.

## Done (recent)
- [x] T-160 Linux parity run 47504561699 (commit f5e4617) finished: restored vs cold equal text 20/20, first-token logits identical (max_abs_diff 0) on 20/20; restored vs one pass equal text 12/20, first-token logit gap 0.94 to 2.31 (spread 62 to 75), same top token 20/20; restore 34 to 36 ms. Reported to the lead; the lead accepted it and the clang fix (L2316) (also R-010)
- [x] T-158 Lead's a5ca805 merged as b8fd750: check_all exit 0, ALL PASSED, 1,628 tests in 264 suites (also R-003).
- [x] Notes pushed as 63f68b9 after the app run was queued.
- [x] App run 47506549279 (7f58911): AmikaPhone simulator build with MindLlama linked passed and the simulator launch passed with llama.framework loaded (L2326).
- [x] Held-out run 47508063289 (phone-eval, Swift brain on the restored-prefix CPU engine, b13004, ctx 4096): within 0.04 of Python gemma3:4b (s1 0.687 vs 0.692; s2 0.696 vs 0.685), reported by phone-eval (L2340).
- [x] T-161 The lead fixed `NSURLErrorCannotResumeDownload` in ModelDownloads.swift (a5ca805) and the governor test race (F-build-73); merged into claude/v15-phone-mind as b8fd750.
- [x] Linux run 47503477788 (a5a80fe) failed at the llama.cpp build (`cc: error: unrecognized command-line option '-Wunreachable-code-break'`); fixed in f5e4617; MindLlama tests passed on run 47504561699 (16 tests, with LD_LIBRARY_PATH unset locally).
- [x] Notes pushed as 72d835a (after 59df6d5 at the macOS run's end). Linux parity job a5a80fe pushed; workflow tests 280 passed and check_guards 15 guards passed (`.github/scripts`) (also R-010)

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch `claude/v15-phone-mind`: remote head `63f68b9` (notes); local `0674264` not pushed. Lead branch `claude/epic-brown-wgr4lg` is at 0578bd73 (lead's deciding run 47510274805).
- Runs: app 47506549279 (7f58911, in progress at the device build). Linux 47504561699 (f5e4617) finished. Earlier: 47503477788 failed at the llama.cpp build; app 47502260824 failed on the ModelDownloads compile.
- R-010: no push while a macOS run is in progress; a push cancels the running macOS job. Notes-only [skip ci] pushes start no workflow.
- Monitor b3l8avxih watches the app run's steps (30 min expiry from L2254); re-arm if still needed.
- Lead's note ids are renumbered at merge; F-mind-17 may change.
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
