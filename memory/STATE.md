---
title: State
type: state
through: "2026-12-05T11:52:33.118Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: phone-turn round 3 pushed at 3de40a7 after check_all ALL PASSED (AmikaCore 1699 tests in 280 suites, Bridge 3661 passed/21 skipped, amika-brain 1113 passed); compile request a320a2e started compile.yml run 47516591664; no pushes until it ends (R-010). Next steps: - Read compile.yml run 47516591664 (amika-ci skill); fix any Swift errors, else report round 3 to the lead

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-181 Read compile.yml run 47516591664 (amika-ci skill); fix any Swift errors, else report round 3 to the lead

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running (perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife). Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.…
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-148 Wait for the lead's reply on the phone-turn report; re-run amika-brain/tools/phone_turn_vectors.sh after each merge
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.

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
- `docs/compile/REQUEST.md`: appended the line for phone-turn round 3 (claude/v15-phone-turn 3de40a7) and committed it as a320a2e without `[skip ci]`, so only compile.yml started (run 47516591664) and ci.yml stayed idle.
- `AmikaPhone/Models/PhoneModel.swift`: answerOnIPhone now asks PhoneHerMind and BrainChoice's herMind reason; a per-turn turnVerdict feeds the card, the holds and the hands; PhoneBrainTurn.run gets holdWhole and repairing. Committed in 84b4c25, pushed in 3de40a7. Compiled only by compile.yml, which has not finished.
- `AmikaPhone/Services/PhoneHerMind.swift`: new. Makes her mind once her GGUF is downloaded and checked (PhoneMind, her MemoryStore, the pocket's attachMind, PhoneCrisisScreen.shared as her screen). Committed in 84b4c25; compiled only by macOS CI.
- `AmikaPhone/Services/PhoneHands.swift`, `AmikaPhone/Views/PhoneBrainViews.swift`: hands take the turn's verdict when the Bridge gave none; Settings' her-mind section reads herMind.
- `AmikaCore/Sources/AmikaCore/BrainOnIPhone.swift` and `AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift`: her mind on the phone (TurnAnswerer, reply stream, turn on MemoryStore). Linux targeted run: 76 tests in 21 suites passed; full check_all passed.
- `AmikaCore/Sources/AmikaCore/DeleteAll.swift`: Store.memory case for her memory on the phone; Delete All wipes PhoneHerMind and PhoneCrisisScreen.
- `memory/`: merged claude/v15-phone-eval's notes (9c51268) as 5500fea; conflicts in STATE.md, decisions.md, findings/phone.md resolved. Notes commit pushed in 3de40a7 with `[skip ci]`.

## Done (recent)
- [x] T-178 Round 3 of claude/v15-phone-turn: answerOnIPhone wiring finished; check_all ALL PASSED (AmikaCore 1699 tests in 280 suites, Bridge pytest 3661 passed/21 skipped, amika-brain pytest 1113 passed/1 skipped, Swift parity on the made-up model); pushed 3de40a7 with `[skip ci]`.
- [x] Lint: `.github/scripts/lint_core_access.py` clean on round 3 ("App code uses only public AmikaCore names").
- [x] Merged claude/v15-phone-eval's notes commit 9c51268 locally as 5500fea before the round 3 push.
- [x] Merged the lead's b797eff into claude/v15-phone-turn (ca29cea, notes conflicts resolved by union). Merged claude/v15-crisis-reach 0f89ffd and claude/v15-phone-eval 0badee0 locally, as the lead asked (L1661 to L1683). Not pushed.
- [x] Round 3 shared logic: BrainOnIPhone.swift with its tests: 45 tests in 12 suites pass (L1875), 13 tests in 4 suites after the made-for-the-app part (L1931), and 38 tests in 12 suites with DeleteAll (L2006).
- [x] Renamed BrainStoreRealTests to BrainMemoryStoreSessionTests and BrainStoreConformance to BrainMindConformance with git mv (L1729).
- [x] Added the `Store.memory` case to DeleteAll and wired the wipes in PhoneModel (L1957, L2045 area).
- [x] Crisis-reach's CrisisScreenChoice API (30c28a7) read and noted; the agent's note for it was saved and pushed on claude/v15-phone-turn (L1640, L1641).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- Lead: confirm D-288, Hugging Face as the one public host for the phone's model weights (E37: awaiting the lead's confirmation).

## Key context
- Working tree: /home/user/Amika-Watch, branch claude/v15-phone-turn, pushed head 3de40a7 (round 3). Round 3 code commit 84b4c25; notes merge 5500fea; compile request a320a2e.
- compile.yml run 47516591664 (Compile, on a320a2e) was queued at L2204; read it with `gh api repos/nubi305/amika-watch/actions/runs/47516591664 --jq '.status+" "+(.conclusion//"")'`.
- R-010: no pushes while a macOS run is in progress; compile.yml builds the apps on macOS, so hold pushes until run 47516591664 ends.
- check_all: `.github/scripts/check_all.sh` with output to /tmp/claude-0/s/382474846744/scratchpad/check_all.log; the last run printed `exit=0` and `ALL PASSED`. Push only at exit 0 (F-tools-16); grep -a on the output (F-build-13).
- Lead's crisis API (crisis-reach, 30c28a7): CrisisScreenChoice.screen(_:cardEnabled:) returns BrainCrisisScreen; CrisisScreenChoice.care(verdict:userText:cardEnabled:) returns StreamCare? (card only with the switch on; medical note either way).
- Memory parity: `amika-brain/tools/phone_turn_vectors.sh` regenerates the Swift vectors (`--check` reports stale ones); `tools/memory_vectors.py` records the memory vectors (F-memory-eval-07).
- F-build-78: an AmikaCore struct built by the app needs a public init; deciding run 47510274805 failed on PocketTurnStart's inaccessible initializer.
- D-354 (lead): one memory adapter, phone-eval's MemoryStoreBrainMemory in AmikaCore; start round 3 only when the lead says its branch is pushed. D-352 was the lead decision that set it.
- Pinned goal is held by the user; the librarian does not change it.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
