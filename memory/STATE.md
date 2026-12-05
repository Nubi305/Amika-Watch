---
title: State
type: state
through: "2026-12-05T08:50:45.031Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The phone screen meets every bar the arm64 run could check. I've committed the last piece locally; `check_all.sh` is running on it, and I push only after it exits 0. - **Arm64 runner (run 47500222673), a proxy for the phone's CPU:** - a turn takes p50 23.1 ms and p95 40.7 ms, inside the 50 ms bar; - when the turn before must be scored too, p50 52 ms and p95 94 ms; - the model loads in 0.32 s. - **Same answers as the Bridge's screen:** no card decision differs on any of the 366 held-out and dev lines, and the largest probability gap is 0.0009. This holds on Linux and on the arm64 runner. -…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-168 [in progress] Background `.github/scripts/check_all.sh` on the final commits of claude/v15-crisis-reach (merge 97d2626, the CrisisScreen conformance commit and the docs commit). Task b5u790mlm; output /tmp/claude-0/-home-user-Amika-Watch/169e526f-7ca2-5625-b444-5f2d728e3099/tasks/b5u790mlm.output, log /tmp/claude-0/s/578307323653/scratchpad/check_all.log. Do not start a second copy. Read its exit= line; if 0, push claude/v15-crisis-reach. Do not push if it fails.
- [ ] T-169 Send the lead the arm64 numbers after the push, as the lead asked: p50 23.1 ms and p95 40.7 ms (run 47500222673, proxy, not the iPhone), plus the new merge note and the note ids D-326 and F-build-71. [blocked until the push at T-168 is done]
- [ ] T-163 Export the lead's blind set with `--vectors --lines` only if the lead sends the lines; the lead said it will score the blind set itself after merging. [blocked on the lead, see T-167]

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-126 Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).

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
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenTurnTests.swift`: new; a made-up harm-to-others line through BrainPhoneTurn with the real file is flagged, and BrainPhraseScreen does not flag it; the second test always runs on the made-up model. 15 tests in 2 suites passed (L2167).
- `AmikaCore/Sources/AmikaCore/CrisisScreen.swift`: appended `extension CrisisScreen: BrainCrisisScreen {}` (L2162); the NSLock fix stays in the file. Committed locally, not pushed yet.
- `docs/CRISIS.md`: the phone section 'On the iPhone' is pasted, with the arm64 numbers (run 47500222673) in the table; the guard-model paragraph points to it. Committed locally, not pushed yet.
- `memory/` (STATE.md, decisions.md, findings/build.md, ARCHIVE.md): D-326 and F-build-71 saved. Merge 97d2626 of origin/claude/epic-brown-wgr4lg (5800f0f) took the lead's side on the conflicting note ids.
- `.github/workflows/intel-mac.yml`: `crisis_screen_arm` input and job on macos-15 (arm64), one run at a time; run 47500222673 ran it and succeeded.
- `.github/scripts/test_intel_mac_workflow.py`: job list and arm64 job checks; 13 passed.
- `amika-watch-bridge/tests/test_crisis_screen_tools.py`: exporter tests; 18 passed, 1 skipped; the real-export test passed with `CRISIS_SCREEN_DIR` set (run 47500222673 too).
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_screen/`: `tiny.bin`, `tiny.json`, `tiny_int8.bin`, `tiny_int8.json` (made-up model) and `parity.json` (366 held-out and dev lines).
- `AmikaCore/Sources/AmikaCore/CrisisScreenModel.swift`: word vectors kept as stored (fp16); struct init fixed so `swift build` passes on Linux.
- `tools/export_crisis_screen.py` (amika-watch-bridge/): default `--quant` is fp16; merge runs in float64 element-wise sums so bytes match on every machine.

## Done (recent)
- [x] T-160 Round 2 phone-crisis: the Swift port of the crisis model is in AmikaCore; parity 366 lines, 0 decisions differ on Linux and on the arm64 runner; p95 40.7 ms on arm64 (proxy). Only the lead's blind-set score remains (T-167).
- [x] T-164 Phone screen conforms to BrainCrisisScreen: `extension CrisisScreen: BrainCrisisScreen {}` (L2162); the test that a harm-to-others line is flagged through BrainPhoneTurn passed (L2167). Push waits on T-168.
- [x] T-165 arm64 timing run 47500222673 (crisis-screen-arm job, job 145612350922) completed success (L2175). Dispatched at L2094, before the lead's score (also T-167, R-011)
- [x] T-166 Phone section pasted into docs/CRISIS.md and numbers filled from run 47500222673 (L2105, L2180).
- [x] T-162 Update the pinned SHA-256 in the Swift code to the fp16 file's hash 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef (the rebuilt export; not shown as done in the transcript), then re-run `swift test --filter CrisisScreenTests` in the background.
- [x] (first pass) Notes and phone screen pushed to claude/v15-crisis-reach at b944788 with `[skip ci]` (L2094, L2101); the exit line of the earlier check bc9zim51l was not in the transcript output, so its exit 0 is the agent's report.
- [x] T-161 Quantization experiment read: int8 flips a card decision in some group-size variants, and int8 embeddings alone are off by 0.022 and flip one decision; the phone ships fp16.
- [x] Export rebuilt as fp16: 66605760 bytes, 0 card decisions differ on 366 lines, largest P(card) gap 0.0009 (L1993).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.

## Key context
- arm64 run 47500222673 (macos-15, Apple M1 virtual, macOS 15.8.2, Swift 6.2.4, CPU, Accelerate): load 0.32 s; a turn with the turn before known p50 23.1 ms, p95 40.7 ms, max 55.1 ms (366 turns); turn before unknown p50 52.2 ms, p95 93.8 ms. Proxy only; the iPhone is not measured.
- fp16 file: 66605760 bytes, sha256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef, same on Linux and the arm64 runner. Parity: 366 lines, 0 decisions differ, largest P(card) gap 0.0009.
- Swift on Linux: `export PATH=/opt/swift/usr/bin:$PATH`; real-file test: CRISIS_SCREEN_FILE=/tmp/claude-0/s/578307323653/scratchpad/cs_fp16.bin swift test -c release --filter "CrisisScreenTurn|CrisisScreenTests". Run swift test in the background (F-build-03).
- Commits on claude/v15-crisis-reach: b944788 pushed ([skip ci], phone screen fp16 file). Local, not pushed: merge 97d2626 (lead 5800f0f, `[skip ci]`), the CrisisScreen conformance commit, and the docs/CRISIS.md commit.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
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
