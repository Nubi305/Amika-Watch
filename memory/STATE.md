---
title: State
type: state
through: "2026-12-05T11:31:12.882Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The shared tests pass, including Delete All's. Now rewriting `answerOnIPhone` so her mind answers when it's ready. (then ran Bash)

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
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-178 [in progress] Round 3 of claude/v15-phone-turn: finish the wiring in AmikaPhone/Models/PhoneModel.swift `answerOnIPhone` (around L1355 to L1420). The last edit (L2045) passes `holdWhole` and `repairing` to `PhoneBrainTurn.run`; the turn's one verdict comes from `turnVerdict(id, text)`. Nothing is compiled yet: read the whole function for leftovers, then compile on the Linux side.
- [ ] T-179 Confirm the lead's addendum (L1640 message): the first turn's crisis screening must not run on the main actor when warmUp has not finished. Add a test or assertion for it, in AmikaCore if it can be checked there, otherwise in the app.
- [ ] T-180 Round 3 cleanup: confirm `AmikaCore/Sources/AmikaCore/BrainStoreMemory.swift` is gone (the grep at L1734 found no references in Sources, Tests, AmikaPhone or docs, but the file itself was not shown deleted). Port any case from BrainStoreMemoryTests not already covered by BrainMemoryStoreTests, then delete BrainMemoryBackend, BrainRecallShape and BrainStoredTurnShape (D-352, D-354).
- [ ] T-181 [blocked until the Linux check passes] Run `.github/scripts/lint_core_access.py`, then run `.github/scripts/check_all.sh` in the background to a log in the scratchpad, read its `exit=` line, and push only on exit 0 (R-003, F-tools-16). Then dispatch compile.yml, as the lead asked, before reporting round 3.
- [ ] T-182 Push the local merges (ca29cea lead b797eff, 0f89ffd crisis-reach, 0badee0 phone-eval) with the round 3 work once check_all exits 0. Then report to the lead.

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
- `AmikaPhone/Models/PhoneModel.swift`: `answerOnIPhone` now asks PhoneHerMind and BrainChoice's new `herMind` reason; a per-turn `turnVerdict` feeds the card, the holds and the hands; the producer passes `holdWhole` and `repairing` to PhoneBrainTurn.run (L2045). Not compiled.
- `AmikaPhone/Services/PhoneHerMind.swift`: new (L1937, changed L2031). Makes her mind once when her GGUF is downloaded and checked: PhoneMind, her MemoryStore, phone-pocket's attachMind, and PhoneCrisisScreen.shared as her screen. Written on Linux; only macOS CI compiles it.
- `AmikaPhone/Services/PhoneHands.swift`: line(for:choice:macAway:bridge:screened:) (unverified) takes the turn's verdict when the Bridge gave none (L1966).
- `AmikaPhone/Views/PhoneBrainViews.swift`: Settings' her-mind section reads `herMind`; the memory line now says her memory is also filed on the Mac.
- `AmikaCore/Sources/AmikaCore/BrainOnIPhone.swift`: new (L1852, L1925, L1999). Who answers, her reply stream, BrainOnIPhone.turn(persona:store:model:screen:) (unverified), and BrainTalkContext(_ talk: TalkContext) (unverified).
- `AmikaCore/Tests/AmikaCoreTests/BrainOnIPhoneTests.swift`: new (L1868, L1930, L2000). 13 tests in 4 suites passed.
- `AmikaCore/Sources/AmikaCore/BrainChoice.swift`: `BrainChoice` reason `herMind` (L1854): her own mind on the iPhone is the reason the iPhone answers.
- `AmikaCore/Sources/AmikaCore/DeleteAll.swift`: new `Store.memory` case for her memory on the phone (L1957); Delete All calls PhoneHerMind.shared.wipe() and PhoneCrisisScreen.shared.forget() in PhoneModel.
- AmikaCore/Sources/AmikaCore/BrainMindConformance.swift (unverified): renamed from BrainStoreConformance.swift (L1729): the MindGovernor conformance.
- AmikaCore/Tests/AmikaCoreTests/BrainMemoryStoreSessionTests.swift (unverified): renamed from BrainStoreRealTests.swift (L1729): her whole turn over MemoryStoreBrainMemory.
- `memory/` (merges 5838b47, ca29cea, 0f89ffd, 0badee0): notes conflicts from the lead b797eff, crisis-reach and phone-eval resolved by union; local only, not pushed.
- `AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift` (phone-eval's MemoryStoreBrainMemory, the one adapter, D-352): read only this session, not changed.
- `Sources/AmikaCore/BrainStoreConformance.swift`: written (L1729)

## Done (recent)
- [x] Merged the lead's b797eff into claude/v15-phone-turn (ca29cea, notes conflicts resolved by union). Merged claude/v15-crisis-reach 0f89ffd and claude/v15-phone-eval 0badee0 locally, as the lead asked (L1661 to L1683). Not pushed.
- [x] Round 3 shared logic: BrainOnIPhone.swift with its tests: 45 tests in 12 suites pass (L1875), 13 tests in 4 suites after the made-for-the-app part (L1931), and 38 tests in 12 suites with DeleteAll (L2006).
- [x] Renamed BrainStoreRealTests to BrainMemoryStoreSessionTests and BrainStoreConformance to BrainMindConformance with git mv (L1729).
- [x] Added the `Store.memory` case to DeleteAll and wired the wipes in PhoneModel (L1957, L2045 area).
- [x] Crisis-reach's CrisisScreenChoice API (30c28a7) read and noted; the agent's note for it was saved and pushed on claude/v15-phone-turn (L1640, L1641).
- [x] Round 2 of claude/v15-phone-turn pushed as 57a1ac6 (epic-brown merged to a5ca805); check_all ALL PASSED (AmikaCore 1639 tests in 268 suites, Bridge pytest 3653 passed/20 skipped, amika-brain pytest 1113 passed/1 skipped, Swift turn equal to Python on 280/280 recorded turns).
- [x] The lead accepted round 2 and merged it locally as 297a4527 (its notes renumbered D-348..D-351 and F-build-79..86).
- [x] Round 3 received from the lead (cross-session message) and saved as D-335 and D-336; reported to the lead that it waits for the lead's 'pushed'.
- [x] T-159 Hand-read of the Swift replies that scored lower in run 47508063289 finished (F-phone-22). The judge drives most drops; her own drops are listed in that note. Reported to the lead (L2244).
- [x] Lead's 0578bd73 merged into claude/v15-phone-eval as 9ff88838 (L2063 to L2112). F-phone-20 retired as covered by F-build-73.
- [x] T-158 check_all #9 exit 0 (1638 tests in 266 suites, L2027); fa2a4930 and the F-phone-21 notes pushed to claude/v15-phone-eval with [skip ci] (L2031) (also R-011)
- [x] check_all #10 on 9ff88838: exit 0 (L2261); notes commit with F-phone-22 pushed to claude/v15-phone-eval with [skip ci] (L2266).
- [x] Lead's items 1 to 3 answered to the parent session (L2244): hand-read, stop-h4 checked (no gate gap, nothing sent to phone-turn), F-phone-20 covered and merged.
- [x] T-154 check_all #8 exit 0 (1637 tests in 266 suites, L1886). Committed and pushed 30c96e21 to claude/v15-phone-eval with `[skip ci]`: MemoryStoreBrainMemory in AmikaCore, plus the phone-eval job in mind.yml.
- [x] T-156 Held-out run 47508063289 (on adf03c7f) read and reported to the lead (L2010). Shipped brain, judge qwen2.5:7b x2, 84 replies per seed. Seed 1: python 0.692, swift 0.687, gap -0.005. Seed 2: python 0.685, swift 0.696, gap +0.011. Rules ok seed 1 0.833 to 0.869 (python to swift), seed 2 0.810 to 0.833.
- [x] T-155 phone-mind (session_01E2FzvkGMu3TTHLq54NUN8D) and the lead were messaged: mind.yml has a phone-eval job; the lead's D-335 steps 1 and 2 are done (L2010, L2011).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- Lead: confirm D-288, Hugging Face as the one public host for the phone's model weights (E41: awaiting the lead's confirmation).

## Key context
- Working tree: /home/user/Amika-Watch, branch claude/v15-phone-turn. Lead pushed b797eff ('Compile request'), which is the round 3 base; crisis-reach API at 30c28a7; phone-eval MemoryStoreBrainMemory at AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift.
- Swift on this Linux PC: `cd AmikaCore && PATH=/opt/swift/usr/bin:$PATH swift test --filter "TurnAnswerer|BrainOnIPhone|DeleteAll"` (F-build-65).
- Lint before compile.yml: `.github/scripts/lint_core_access.py`; F-build-78: an AmikaCore struct built by the app needs a public init.
- check_all: `.github/scripts/check_all.sh` in the background with output to a log; take `exit=` from check_all itself; push only at exit 0 (F-tools-16). grep -a on its output (F-build-13).
- Lead's crisis API (crisis-reach, 30c28a7): CrisisScreenChoice.screen(_:cardEnabled:) returns BrainCrisisScreen (the model when status .on or .notLoaded; BrainPhraseScreen otherwise), and CrisisScreenChoice.care(verdict:userText:cardEnabled:) returns StreamCare? (card only with the switch on; medical note either way).
- The crisis-reach API note was saved as F-phone-20 (L1641). The notes also list F-phone-20 for the MindGovernor flake: check the id and renumber if they collide.
- Pinned goal (2026-12-05) is held by the user; the librarian does not change it.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Swift on this Linux PC: run from AmikaCore/ with `PATH=/opt/swift/usr/bin:$PATH`; foreground runs over 120 s move to the background, so read the output file.
- Targeted Swift run: `swift test --filter "BrainMindReal|BrainStoreReal|BrainParity|BrainMindModel|BrainStoreMemory|BrainPhoneTurn|MindGovernor|MemoryStore"` gave 38 tests in 8 suites passed (before round 2).
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
