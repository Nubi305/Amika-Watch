---
title: State
type: state
through: "2026-12-05T12:52:05.450Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I did the lead's review fix: the crisis screen the app shares now always checks the user's words. The card switch only decides whether the card is shown. I pushed it as `0162847` on `claude/v15-crisis-reach` and reported it to the lead. - **The fix:** a turn with the card switched off can no longer turn the screen off for later turns. Before, it could, and that would also have stopped flagged turns from blocking reminders, messages and notes. - **Compatibility:** the old call that passes the switch still compiles but now ignores it, so phone-turn's code on the lead's branch doesn't break. -…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-171 phone-turn (via the lead): wire the app's turn to PhoneCrisisScreen.shared, one verdict per turn before Hands, the Bridge's verdict first, then CrisisScreenChoice.care(verdict:cardEnabled:). The API is on claude/v15-crisis-reach at 0162847 (head 4f54f13); the lead has phone-turn round 3 merged locally as c644e1bd. PhoneModel.swift and PhoneHands.swift are not the crisis-reach agent's files…
- [ ] T-177 Lead: pick the launch measurement (screen memory and load are done at run 47515334589; simulator launch with and without the file is about 1 h of macOS build, or say skip). Launch time stays not measured until then (also T-172)
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-178 [blocked] Merge the lead's branch origin/claude/epic-brown-wgr4lg again after the lead's next push (the lead's message says to merge after the next push of crisis-reach). Blocked until the lead pushes (also T-172, T-173)
- [ ] T-176 Confirm the lead has the gap: with the Mac away, PhoneHands.line asks only the Bridge for a crisis verdict, so a flagged reminder or message can still be booked. Not confirmed in the L2824 report; send it if it was left out.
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
- `AmikaCore/Sources/AmikaCore/CrisisScreen.swift`: commit 0162847 (pushed). `cardEnabled` is now a `let` set once at init, so the shared screen always screens. `screen(_:cardEnabled:)` is kept as a forwarder that ignores the flag. The phrase fallback is BrainPhraseScreen(cardEnabled: true). Changed for the lead's review: a card-off choice no longer switches the holds off for later turns.
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenTests.swift`: the card-switch test was rewritten in the same commit 0162847 to check that a screen still flags a crisis text after a card-off turn and that a later turn still flags. 24 tests in 5 suites pass.
- `memory/` (STATE.md, decisions.md, findings/*.md): notes committed as 4f54f13 [skip ci] and pushed on claude/v15-crisis-reach.
- `docs/compile/REQUEST.md`: added the crisis-reach round 3 line; committed in the docs-only push that ran compile.yml run 47518887652 (passed on c64d606). The 0162847 change touched no app file, so no new compile run.
- `docs/CRISIS.md`: arm64 memory and timing from run 47515334589 (load peak +294.4 MB, ~122 MB held, 0.41 s load, turn p50 20.8 / p95 33.6 ms); committed in the docs-only push.
- `AmikaPhone/Views/SettingsGroupViews.swift`: CrisisSettingsSection shows the crisis screen's status line and polls PhoneCrisisScreen.shared.status until the launch load ends; commit 69468d3. Not checked by a UI test or simulator.
- `AmikaCore/Sources/AmikaCore/CrisisScreen.swift` and `AmikaCore/Tests/AmikaCoreTests/CrisisScreenParityTests.swift`: round 3 AmikaCore part (CrisisScreenChoice and care helper), commit 30c28a7.
- `AmikaCore/Tests/AmikaCoreTests/CrisisScreenTurnTests.swift`: settings-line and screen-choice tests; pass on Linux.
- .github/scripts/test_phone_crisis_warmup.py: static guard: launch calls PhoneCrisisScreen.warmUp(), the load runs only in a detached task, and nothing else calls load() on the shared screen. 2 tests pass.

## Done (recent)
- [x] Lead's review hardening on the crisis screen (L2856): the shared screen always screens; the card switch applies only in CrisisScreenChoice.care(verdict:cardEnabled:). Pushed as 0162847, notes 4f54f13. Reported to the lead at L2929.
- [x] Full AmikaCore `swift test` (run in the background from L2889): one run failed on `PocketTests.swift:578` (`theReloadPathThroughTheAdapter`, `ready.engine == .cpu && !ready.fellBack → false`), not crisis code. The rerun passed 1680 tests in 275 suites (L2918). Flagged to the lead as a timing-sensitive test for the Pocket owner.
- [x] T-174 check_all exit=0 on the round 3 tree (ALL PASSED, L2587); pushed 30c28a7 and notes b8280e0 (L2600).
- [x] T-173 merged claude/v15-phone-ship at 7dc8e33 into claude/v15-crisis-reach as 6480ae4 [skip ci] (L2611).
- [x] T-175 compile.yml run 47518887652 on c64d606: apple job success (L2818, L2821).
- [x] Round 3 reported to the lead at L2824: branch claude/v15-crisis-reach head c64d606, lead's b797eff and phone-ship merged in; check_all exit 0 on the final tree.
- [x] (memory part): arm64 run 47515334589 measured screen memory and load on the macOS arm64 runner: 12.2 MB before load, 306.6 MB right after load (+294.4 MB), 133.8 MB after 366 turns; load 0.41 s; turn p50 20.8 / p95 33.6 ms; 0 of 366 decisions differ (L2716, L2721) (also T-172)
- [x] T-172 (Settings edit part): the Settings crisis row was edited at L2618 and pushed in 69468d3 after the lead's forwarded message (L2480). The lead's explicit OK on the file edit is not shown in this transcript.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.

## Key context
- Branch claude/v15-crisis-reach: head 4f54f13 (pushed); code commit 0162847 (lead's hardening); earlier 30c28a7 (round 3 AmikaCore), 69468d3 (Settings status line and launch-load guard); lead merge b797eff as 7c4f30d; phone-ship merge as 6480ae4.
- Lead origin/claude/epic-brown-wgr4lg at b797eff on origin; the lead has phone-turn round 3 merged locally as c644e1bd (per the lead's message).
- Pinned screen file: 66,605,760 bytes, SHA-256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef; same on Linux and the arm64 runner; parity 366 lines, 0 decisions differ, largest P(card) difference 0.0009.
- Measurement runs: arm64 proxy run 47500222673 (p50 23.1 ms, p95 40.7 ms, earlier); memory run 47515334589. Neither is the iPhone.
- Swift on this Linux PC: `export PATH=/opt/swift/usr/bin:$PATH` before `swift test` in AmikaCore/. Run it in the background; a foreground run is killed at 115 s.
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
