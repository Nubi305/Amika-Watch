---
title: State
type: state
through: "2026-12-05T06:07:05.748Z"
through: "2026-12-05T08:23:56.179Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Phone-first goal: report and plan in docs/PHONE_FIRST.md (F-phone-01..05); user said Ok; 8 workers started 06:06 UTC from 48498344. Deciding run 47474147288 timed out on the iPhone UI step; suite sharded (F-ci-84), deciding run 47485494026 running. Next steps: - Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC):…
- **Last step**: Waiting for `check_all.sh` on commit 3. I'll push after it passes, then dispatch the arm64 job.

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
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).

## Next
- [ ] T-168 [in progress] Background `.github/scripts/check_all.sh` (task bc9zim51l, started at L2055 on the third commit, the 'Phone crisis screen: fp16 file pinned...' commit; output /tmp/claude-0/-home-user-Amika-Watch/169e526f-7ca2-5625-b444-5f2d728e3099/tasks/bc9zim51l.output, log /tmp/claude-0/s/578307323653/scratchpad/check_all.log). Do not start a second copy. Read its exit line; if 0, push claude/v15-crisis-reach (ed249eb, ef27290 and the third commit). Do not push if it fails.
- [ ] T-160 Round 2 (phone-crisis): wait for the lead to merge 04e98ba, then read docs/briefs/phone-crisis.md (origin claude/v15-phone-mind) and BrainPhoneTurn.swift (claude/v15-phone-turn, read-only); Swift port of crisis_model in AmikaCore conforming to BrainCrisisScreen; int8/fp16 size; same previous_flagged reading; parity tests vs Python on held-out and dev sets; p95 on arm64 runner.
- [ ] T-162 Update the pinned SHA-256 in the Swift code to the fp16 file's hash 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef (the rebuilt export; not shown as done in the transcript), then re-run `swift test --filter CrisisScreenTests` in the background.
- [ ] T-166 Paste the drafted phone section (scratchpad /tmp/claude-0/s/578307323653/scratchpad/crisis_phone.md) into docs/CRISIS.md under 'On the iPhone'; then run check_all.sh to exit 0 before any push.
- [ ] T-165 [blocked until T-167 exits 0] Dispatch the `crisis_screen_arm` input of intel-mac.yml (macos-15 arm64, one run at a time). It is the arm64 p95 proxy (target at most 50 ms), not a phone measurement. The macOS runner jam rule (R-011) still applies.
- [ ] T-163 Export the lead's blind set with `--vectors --lines` once the lead sends the lines. Parity on the held-out and dev sets already ran (see context).
- [ ] T-164 Conform the phone screen to BrainCrisisScreen (BrainPhoneTurn.swift on origin claude/v15-phone-turn, read-only). The agent gives the verdict only; the lead wires Hands and tests that a flagged turn books nothing.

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
- `docs/briefs/listen-ahead.md`: brief for fast-mind's speculative end-of-turn work; sent to fast-mind, report pending (T-140)
- `docs/DECISIONS.md`: decisions log; D-06 vision route still open
- `docs/PLAN.md`: milestone plan (M1 Bridge done, M2 code complete, M2b and M3 next)
- `docs/BUILD_ON_MAC.md`: steps for the user to run swift test, xcodegen and xcodebuild test for both schemes on the Mac (T-004)
- `docs/briefs/mac-app.md`: brief for the native Mac app the desktop session builds under D-52
- `docs/briefs/CONTINUATIONS.md`: lists the stopped work restarted as -b branches on Fable
- `docs/briefs/dayinlife.md`: brief for the end-to-end day with Amika; Fable session dayinlife
- `docs/OPENAMIKA_ON_MAC.md`: study of OpenAmika on a Mac (done; findings in F-setup-02)
- `AmikaPhone/Views/HomeStageViews.swift`: Home header grouped in one padded container; composer placeholder its own wrapping Text (local, not pushed)
- `AmikaPhone/Views/PhoneViews.swift`: HomeStage minHeight so status chips start under the tab bar (local, not pushed)
- `AmikaPhoneUITests/PhoneHomeUITests.swift`: scrolls to top before look-window audits; HOME-CHIP check (local, not pushed)
- `docs/PHONE_HOME.md`: Home docs updated for the composer changes (local, not pushed)

## Done (recent)
- [x] T-051 desktop-c reached 18 of 18 Mac UI tests in run 47052876123 and its code is merged; only its notes commit f6978657 is not.
- [x] T-072 and T-127: Mac app Touch Bar item closed by the same desktop-c result (no longer blocked).
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix (SegmentStream reads tags first); fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] listen-ahead brief committed (4835c23c) and sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v).
- [x] Lead at 419bea4 holds talkloop, alerts, redteam, listening, lab, heart, design, pairing and installer; the lead merged heart (D-49 verified; B5 follow-up), design f248378 with pairing 22904fb, installer c8870e9 and lab 698eb8f during the account limit (E178).
- [x] Lead merged lite and watch-interaction at 4bf6a56.
- [x] C1: OpenAmika-on-Mac study finished (docs/OPENAMIKA_ON_MAC.md); D-53 and D-54 recorded.
- `tools/export_crisis_screen.py` (amika-watch-bridge/): default `--quant` is now fp16; the merge runs in float64 element-wise sums so the bytes match on every machine; `--tiny` writes `tiny.bin` (fp16) and `tiny_int8.bin`, each with its answers.
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_screen/`: `tiny.bin`, `tiny.json`, `tiny_int8.bin`, `tiny_int8.json` (made-up model, regenerated) and `parity.json` (the Python screen's answers on 366 held-out and dev lines).
- `AmikaCore/Sources/AmikaCore/CrisisScreenModel.swift`: word vectors kept as stored (fp16 halves them; int8 rows removed); struct init fixed (L2009) so `swift build` passes on Linux.
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenTests.swift`: loads the tiny fp16 and int8 fixtures; 13 tests pass.
- `.github/workflows/intel-mac.yml`: new `crisis_screen_arm` input and job on macos-15 (arm64), one run at a time, runs only with that input (lead's answer).
- `.github/scripts/test_intel_mac_workflow.py`: job list and arm64 job checks added; 13 passed.
- `amika-watch-bridge/tests/test_crisis_screen_tools.py`: exporter tests added; 18 passed, 1 skipped; the real-export test passed with `CRISIS_SCREEN_DIR` set.
- `docs/CRISIS.md`: 'The screen' section done; the phone section ('On the iPhone') is still to write (draft in scratchpad).
- Commits on claude/v15-crisis-reach, not pushed: ed249eb (WIP, [skip ci], includes memory/), ef27290 (export float64 merge, [skip ci]), and the third commit 'Phone crisis screen: fp16 file pinned (int8 moved P(card) by 0.066), parity vectors...' (hash not shown in transcript).
- `/tmp/claude-0/s/578307323653/scratchpad/crisis_phone.md`: written (L2069)

## Done (recent)
- [x] T-161 Quantization experiment read: int8 flips a card decision in some group-size variants, and int8 embeddings alone are off by 0.022 and flip one decision; the phone ships fp16.
- [x] Export rebuilt as fp16: 66605760 bytes, 0 card decisions differ on 366 lines, largest P(card) gap 0.0009 (L1993).
- [x] Parity on this Linux PC with the fp16 file: 0 decisions differ on 366 lines; dev card 40/41, dev2 27/30, dev3 29/30, dev4 25/30, dev5 30/30, held-out 23/23 (L2017). Not the arm64 runner.
- [x] Lead's answers received (L1944): verdict only; the lead wires the phone holds; arm64 timing job approved as the `crisis_screen_arm` input.
- [x] Check_all run before the fixes failed on the Swift struct init (L2001); fixed at L2009 and `swift test --filter CrisisScreenTests` passed 13 of 13.
- [x] T-153 Lead scored round 1 blind set at 04e98ba: card 29/30 (self-harm 17/18, harm to others 12/12), false cards 3/29 vs bar 2; accepted; round 1 stays portable (D-277), see F-crisis-07.
- [x] Phone-crisis round 2 Swift port written in AmikaCore (tokenizer, model, SHA-256 pin, CrisisScreen.swift); `swift build` passes on Linux after the NSLock fix.
- [x] `swift test --filter CrisisScreenTests`: 13 tests passed on Linux with the made-up tiny model (tokenizer, forward pass, two-turn rule, pin refusal, no network or Core ML or Metal names).

## Open questions
- Lead: should the weights stay out of git? The lead's reply (L1944) is cut off after 'send me the same'; it says ci.yml's apple job gets the step too (cached, keyed by the pins) and that with no file the app falls back to BrainPhraseScreen and logs it.
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.

## Key context
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- macos-15 runner image has only the 26.2 SDK (F-ci-83). The daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- Round 2 bars (docs/briefs/phone-crisis.md on origin claude/v15-phone-mind): identical card decisions on held-out and dev sets; probabilities within 0.02; p95 at most 50 ms per turn on the arm64 macOS runner (proxy); offline, CPU only; the .ipa is about 99 MB with her voice and the bar is at most 200 MB; the lead scores the blind set.
- fp16 file: scratchpad `cs_fp16.bin`, 66605760 bytes, sha256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef. This replaces the older bf74f72e... and the int8 8ac3692b... (both made before the float64 merge).
- Parity on Linux (CRISIS_SCREEN_FILE=<cs_fp16.bin> swift test -c release --filter CrisisScreenParity (unverified)): 366 lines, 0 differ, largest P(card) gap 0.0009; load 0.71 s; a turn with the turn before known p50 57.1 ms, p95 83.3 ms, max 99.9 ms; turn before unknown p50 114.2 ms, p95 197.8 ms. Measured on this Linux PC, not the iPhone.
- Swift: toolchain at /opt/swift/usr/bin (Swift 6.2.4); run `swift test` from AmikaCore/ in the background (F-build-03). Python: `.venv/bin/python -m pytest -q tests/test_crisis_screen_tools.py` in amika-watch-bridge/.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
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
