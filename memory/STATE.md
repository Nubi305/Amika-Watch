---
title: State
type: state
through: "2026-12-05T13:39:40.968Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Round 4 is on hold: I can't push until the lead says whether I or phone-turn should delete one line in phone-turn's test file. My first change from the lead's review (`0162847`, already pushed) made the shared screen's card switch read-only. That stops one test on the lead's branch from compiling: `BrainOnIPhoneTests.swift:179` sets `model.cardEnabled = false`. Its point (her actions are held whatever the switch says) holds without the line. With it removed locally, all 1701 Swift tests pass, but the full test script fails as committed, so nothing of round 4 is pushed yet. **Item 2, the load…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-179 Lead: say whether the agent or phone-turn deletes the line `model.cardEnabled = false` at AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift:179 (it no longer compiles after the card-switch change in 0162847). Round 4's push waits on it; the full test script fails as committed.
- [ ] T-177 Lead: pick the launch measurement (screen memory and load are done at run 47515334589; simulator launch with and without the file is about 1 h of macOS build, or say skip). Launch time stays not measured until then (also T-172)
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-180 [in progress] Round 4 item 2 (crisis-screen load peak, lead's cross-session message at L2944): the work is committed locally, not pushed (crisis commit plus merge cdfa28b of lead fb088c1). Once the lead answers the BrainOnIPhoneTests.swift:179 question, delete the line if the lead agrees, rerun check_all in the background (the last run exited 1 on that line; the fixed tree passed 1701 Swift tests in 280 suites and 12 testkit brain tests), push with [skip ci], then run the arm64 memory job (intel-mac.yml crisis_screen_arm) and read CRISIS_SCREEN_MEMORY. Target: peak at most resident…
- [ ] T-181 [blocked] Do not push round 4 until the lead answers. Blocked on the lead's OK for the one-line edit in phone-turn's BrainOnIPhoneTests.swift.
- [ ] T-182 Check the amika-brain test `test_ollama.py::test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain`: it failed in the full run and passed alone (L3166); confirm it is a timing flake before reporting it as one.
- [ ] T-176 Confirm the lead has the gap: with the Mac away, PhoneHands.line asks only the Bridge for a crisis verdict, so a flagged reminder or message can still be booked. Not confirmed in the L2824 report; send it if it was left out.
- [ ] T-178 [blocked] Merge the lead's branch origin/claude/epic-brown-wgr4lg again after the lead's next push (blocked until the lead pushes; also T-172, T-173).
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
- `AmikaCore/Sources/AmikaCore/CrisisScreenModel.swift`: uncommitted (round 4 item 2). The loader reads the pinned file mapped in place (Data(contentsOf:options:.alwaysMapped) (unverified)) inside an autoreleasepool and converts each weight straight into its final buffer, so there is no whole-file copy.
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenParityTests.swift`: uncommitted. Reports the process footprint (`ledger_phys_footprint_peak` on Darwin, VmHWM on Linux) for the load peak, and keeps the model alive until the after-turns reading.
- `.github/workflows/intel-mac.yml`: uncommitted. The arm64 crisis-screen job runs the parity suite alone first (`swift test -c release -Xswiftc -enable-testing --filter CrisisScreenParityTests`), then the other CrisisScreen tests with `--skip CrisisScreenParityTests`. `-enable-testing` is needed because another test target uses @testable import in release.
- `.github/scripts/test_intel_mac_workflow.py`: uncommitted. Its asserts match the new arm64 job commands; 13 tests pass.
- `AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift` (phone-turn's file, not the agent's): the agent deleted line 179 (`model.cardEnabled = false`) locally, uncommitted. Not yet approved by the lead. (checked 2026-12-05: `AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift` exists on disk)
- local merge commit `cdfa28b` ("Merge lead fb088c1 [skip ci]"): merges the lead's fb088c1 into claude/v15-crisis-reach; the memory/ conflicts were resolved with `git checkout --theirs`. Not pushed.
- `AmikaCore/Sources/AmikaCore/CrisisScreen.swift`: commit 0162847 (pushed) makes `cardEnabled` a `let`; `screen(_:cardEnabled:)` ignores the flag.
- `AmikaPhone/Views/SettingsGroupViews.swift`: commit 69468d3 (pushed) shows the crisis screen status and polls until the launch load ends; the lead's merge brought in a small change, merged as cdfa28b.

## Done (recent)
- [x] Round 4 item 1 (lead's cross-session message, L2944): the card switch no longer switches the screen off for later turns. Pushed as 0162847; notes 4f54f13.
- [x] Round 4 item 3 (launch overlap) answered and sent to the lead (L3191). Normal turn order: at launch only the screen loads; her mind loads at a turn, and the crisis check waits for the screen's load. The gap is a second Watch Talk within the screen's ~0.4 s load, which could start her mind's load at once. The one-line fix is proposed for phone-pocket's PhonePocket.startTurn (not edited by the…
- [x] The check_all failures were diagnosed (L3134): the stale `.build/release/amika-phone-turn` caused the Swift-brain eval failure ("no gates (stub)"). Rebuilt with `swift build -c release --product amika-phone-turn`; all 12 testkit brain tests pass (L3184). The BrainOnIPhoneTests compile error is the open item above.
- [x] Linux measurement of the mapped-load change (this container, not the iPhone): resident 46.0 MB before, 161.2 MB loaded, 164.2 MB after the turns with the model held, peak 227.5 MB (+63.2 MB over held). Parity 366 lines, 0 decisions differ. Turn p50 69.8 ms, p95 111.3 ms.
- [x] Lead's review hardening on the crisis screen (L2856): the shared screen always screens; the card switch applies only in CrisisScreenChoice.care(verdict:cardEnabled:). Pushed as 0162847, notes 4f54f13. Reported to the lead at L2929.
- [x] Full AmikaCore `swift test` (run in the background from L2889): one run failed on `PocketTests.swift:578` (`theReloadPathThroughTheAdapter`, `ready.engine == .cpu && !ready.fellBack → false`), not crisis code. The rerun passed 1680 tests in 275 suites (L2918). Flagged to the lead as a timing-sensitive test for the Pocket owner.
- [x] T-174 check_all exit=0 on the round 3 tree (ALL PASSED, L2587); pushed 30c28a7 and notes b8280e0 (L2600).
- [x] T-173 merged claude/v15-phone-ship at 7dc8e33 into claude/v15-crisis-reach as 6480ae4 [skip ci] (L2611).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.

## Key context
- Crisis screen file: pinned, 66,605,760 bytes, SHA-256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef (same on Linux and the arm64 runner). The Linux test file used here is /tmp/claude-0/s/578307323653/scratchpad/cs_fp16.bin.
- Earlier arm64 run 47515334589 gave +294.4 MB at load. That reading is now thought unreliable: another test loaded the same real file in the same process. Its load 0.41 s and turn p50 20.8 / p95 33.6 ms are still the arm64 numbers.
- Release test builds need `-Xswiftc -enable-testing` when a test target uses @testable import of AmikaCore (error: module 'AmikaPhoneTurnKit' was not compiled for testing).
- Full check: `.github/scripts/check_all.sh` (the 2026-12-05 run wrote to /tmp/claude-0/s/578307323653/scratchpad/check_all.log). Last result: exit=1 on the line in BrainOnIPhoneTests.swift:179; the fixed tree passed 1701 tests in 280 suites.
- Lead branch: origin/claude/epic-brown-wgr4lg at fb088c1 ("Compile request: first probe, run 47514814572's iPhone failures"). Branch claude/v15-crisis-reach holds local commits not pushed: the crisis commit and cdfa28b.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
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
