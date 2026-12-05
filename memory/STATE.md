---
title: State
type: state
through: "2026-12-05T10:51:09.176Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The app doesn't use the screen yet. Its phone path never builds a `BrainPhoneTurn`, and with the Mac away, Hands gets no crisis verdict at all. **What I found:** - The card comes from the Bridge's verdict, or from the phrase list when the Mac is away (`PhoneModel.answerOnIPhone`, `PhoneCare.onReply`). - The reminder and message hold asks only the Bridge (`PhoneHands.line`). So with the Mac away, a flagged turn can still book a reminder. - Wiring the screen in means editing `PhoneModel.swift`, `PhoneHands.swift` and `SettingsGroupViews.swift`, none of which are mine. I've sent the lead a…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-172 Lead: say whether crisis-reach may edit AmikaPhone/Models/PhoneModel.swift, AmikaPhone/Services/PhoneHands.swift and AmikaPhone/Views/SettingsGroupViews.swift (asked at L2446), and which launch measurement you want: screen memory and load only, or simulator launch with and without the file (about 1 h of macOS build). Round 3 wiring waits on this.
- [ ] T-173 Lead: merge claude/v15-phone-ship at 7dc8e33 (AmikaPhone/Services/PhoneCrisisScreen.swift, `PhoneCrisisScreen.shared`) into claude/epic-brown-wgr4lg. Not on the lead yet (L2418); round 3 builds on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-174 [in progress] Read the background check_all run on the round 3 commit: task bq59hjw37 writes /tmp/claude-0/-home-user-Amika-Watch/169e526f-7ca2-5625-b444-5f2d728e3099/tasks/bq59hjw37.output and ends with an exit= line. Do not start a second copy. On exit=0, push claude/v15-crisis-reach (the local round 3 commit, not pushed yet).
- [ ] T-171 [blocked] Round 3 wiring: AmikaPhone's turn uses PhoneCrisisScreen.shared (no second loader); the card comes from CrisisScreenChoice and PhoneCare.onReply; the Settings row shows CrisisScreenChoice.settingsLine; cardEnabled comes from AmikaSettings.crisisCard. Blocked on T-172 (edit go-ahead) and T-173 (phone-ship merge). Do not touch phone-ship's download or bundle code.
- [ ] T-175 When round 3 touches AmikaPhone, run compile.yml as docs/compile/REQUEST.md says (a push without [skip ci]) and give its run id, or say "not compiled".
- [ ] T-176 Tell the lead the gap: with the Mac away, PhoneHands.line asks only the Bridge for a crisis verdict, so a flagged reminder or message can still be booked. Part of the plan sent at L2446; not yet answered.
- [ ] T-177 [blocked on T-172] Run the arm64 memory and launch measurements the lead picks. Until then the phone's memory and launch time are not measured.
- [ ] T-163 [blocked on the lead, see T-167] T-163 Export the lead's blind set with `--vectors --lines` only if the lead sends the lines.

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
- `AmikaCore/Sources/AmikaCore/CrisisScreen.swift`: adds `CrisisScreenChoice` (pinned file gives the model screen; missing or bad gives phrases only; `settingsLine`; care(verdict:userText:cardEnabled:) (unverified) for the reply's card). `CrisisScreen(modelURL: nil)` now sets status `.missing`. Committed locally, not pushed. (checked 2026-12-05: `AmikaCore/Sources/AmikaCore/CrisisScreen.swift`…
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenTurnTests.swift`: choice tests; 21 CrisisScreen tests in 4 suites pass on Linux. Local, not pushed.
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenParityTests.swift`: adds the footprint measurement (`CRISIS_SCREEN_MEMORY` line) next to the parity and timing lines. Local, not pushed.
- `memory/` (STATE.md, decisions.md, findings/crisis.md, .records.jsonl): notes pushed at L2359; the merge of lead 0578bd7 is local as 9d69617 [skip ci], not pushed.
- `docs/CRISIS.md`, `.github/workflows/intel-mac.yml`, `.github/scripts/test_intel_mac_workflow.py`: unchanged this session; from earlier round 2 work.

## Done (recent)
- [x] T-170 answered at L2356: the screen file sits in a folder inside the app; phone-ship's `PhoneCrisisScreen.shared` reads it once off main, `warmUp()` at launch, and the phone's turn asks it for its verdict. Agreed to use that one screen.
- [x] Merged lead 0578bd7 into claude/v15-crisis-reach locally as 9d69617 [skip ci] (L2392); it took the lead's side of memory/ conflicts.
- [x] Round 3 AmikaCore part done: `CrisisScreenChoice` and the care helper; 21 CrisisScreen tests pass on Linux (L2409, L2451).
- [x] Linux memory and timing for the screen (not the iPhone): resident 45.7 MB before, 161.0 MB loaded (+115.2 MB), 164.0 MB after the turns; load 2.57 s; a turn with the turn before known p50 62.6 ms, p95 91.3 ms, max 131.2 ms (366 turns) (L2462).
- [x] Parity still holds on the pinned fp16 file: 366 lines, 0 decisions differ, largest P(card) difference 0.0009 (L2462).
- [x] Notes-only commits pushed on claude/v15-crisis-reach (L2359), so the branch matched origin at that point.
- [x] T-168 check_all exit=0 on the merged branch (1643 tests in 267 suites) and push at 114998e; arm64 runs 47500222673 and 47504707430 both under the 50 ms bar (proxy, not the iPhone).
- [x] T-169 Send the lead the arm64 numbers after the push, as the lead asked: p50 23.1 ms and p95 40.7 ms (run 47500222673, proxy, not the iPhone), plus the new merge note and the note ids D-326 and F-build-71. [blocked until the push at T-168 is done]

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.

## Key context
- Branch claude/v15-crisis-reach: pushed through notes commit at L2359; local commits not pushed: 9d69617 (merge of lead 0578bd7) and the round 3 commit ("Crisis screen round 3: CrisisScreenChoice ... [skip ci]"), pending check_all.
- Lead origin/claude/epic-brown-wgr4lg is at 0578bd7 ("Bridge tests run with an empty model folder ... (F-build-77) [skip ci]").
- phone-ship branch claude/v15-phone-ship at 7dc8e33: AmikaPhone/Services/PhoneCrisisScreen.swift (`PhoneCrisisScreen.shared`, `warmUp()` called from AmikaPhone/AmikaPhoneApp.swift); status .missing or .bad gives phrases. Its build script is .github/scripts/build_crisis_screen.sh.
- Pinned screen file: 66,605,760 bytes, SHA-256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef, same on Linux and the arm64 runner; parity 366 lines, 0 decisions differ.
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
