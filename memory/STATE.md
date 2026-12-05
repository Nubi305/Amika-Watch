---
title: State
type: state
through: "2026-12-05T10:58:51.369Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lead merged round 2 into its branch and renumbered my notes; nothing is needed from me there. The lead added decision D-352 to round 3: - **One memory adapter:** the app will use phone-eval's `MemoryStoreBrainMemory`, the adapter the held-out score was measured with. I'll port any test case of mine it doesn't already cover, then delete my `BrainStoreMemory`, its three protocols and their conformances. - **Model adapter:** my `BrainMindModel` stays, and phone-eval will move its eval onto it. - **Public inits:** any AmikaCore struct the app builds needs a public init. I'll run the access…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-155 Lead: push claude/v15-phone-turn with round 3 and send 'pushed'; T-154 round 3 cannot start until then.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-154 Round 3 (from the lead, wait for its 'pushed'): 1 AmikaCore pure choice her mind > Lite > Mac (MacNeed to Mac) beside BrainChoice; 2 AmikaPhone wiring PhoneMind + attachMind + BrainPhoneTurn(BrainStoreMemory, BrainMindModel, PhoneCrisisScreen.shared) in answerOnIPhone; 3 verdict into HandsVet; 4 Delete All check; 5 compile.yml (push without [skip ci]) run id; don't touch Settings 'phrases only' or arm64 numbers; refer to the user as they (D-337)
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.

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
- [ ] T-151 Retire the duplicate note F-build-61 (same title as F-build-66) with retire_note, per F-tools-41.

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
- `memory/decisions.md`: D-335 (round 3 crisis wiring) and D-336 (lead's D-352, one memory adapter, keep BrainMindModel) saved and pushed on claude/v15-phone-turn in 1 notes commit; the lead renumbered round 2's notes to D-348..D-351 and F-build-79..86 in its merge.
- `AmikaCore/Sources/AmikaCore/BrainStoreMemory.swift` and `AmikaCore/Sources/AmikaCore/BrainMindModel.swift`: round 2 adapters, pushed in 57a1ac6. BrainStoreMemory is to be deleted in round 3 (D-336).
- `AmikaCore/Sources/AmikaCore/BrainStoreConformance.swift`: empty extensions making MemoryStore, MemoryRecall, MemoryTurn and MindGovernor conform to the BrainMemoryBackend, BrainRecallShape, BrainStoredTurnShape and BrainMindBackend protocols; removed with them in round 3.
- `AmikaCore/Tests/AmikaCoreTests/BrainStoreRealTests.swift` and `AmikaCore/Tests/AmikaCoreTests/BrainMindRealTests.swift`: her turn on a real MemoryStore and on phone-mind's real MindGovernor; in the pushed branch. Port any case BrainStoreRealTests has that phone-eval's adapter lacks.
- `AmikaCore/Tests/AmikaCoreTests/BrainMindModelTests.swift`: stream-end and barge-in waits lengthened after aStreamEndedEarlyStopsTheReply failed under the full suite (F-build-80).
- `AmikaCore/Sources/AmikaCore/BrainPhoneTurn.swift` and `AmikaCore/Tests/AmikaCoreTests/BrainPhoneTurnTests.swift`: pushed in 9130bbf (8 tests in 2 suites pass).
- `AmikaCore/Sources/AmikaCore/BrainRules.swift`: GENERATED by `amika-brain/tools/gen_brain_swift.py`; do not edit by hand.
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json` and `Fixtures/context_lines.json`: recorded vectors; regenerate with `amika-brain/tools/phone_turn_vectors.sh`.
- `memory/decisions.md` and `memory/findings/build.md`: merge of origin/claude/epic-brown-wgr4lg resolved by keeping both sides (union).

## Done (recent)
- [x] Round 2 of claude/v15-phone-turn pushed as 57a1ac6 (epic-brown merged to a5ca805); check_all ALL PASSED (AmikaCore 1639 tests in 268 suites, Bridge pytest 3653 passed/20 skipped, amika-brain pytest 1113 passed/1 skipped, Swift turn equal to Python on 280/280 recorded turns).
- [x] The lead accepted round 2 and merged it locally as 297a4527 (its notes renumbered D-348..D-351 and F-build-79..86).
- [x] Round 3 received from the lead (cross-session message) and saved as D-335 and D-336; reported to the lead that it waits for the lead's 'pushed'.
- [x] Pushed claude/v15-phone-turn with the barge-in test wait fix and the notes commit after check_all8 passed (AmikaCore 1592 tests in 259 suites; Bridge pytest 3653 passed, 20 skipped).
- [x] T-149 Phone-turn round 2 pushed as 9130bbf after check_all passed (AmikaCore 1516 tests in 247 suites).
- [x] T-147 phone-turn: Swift turn equals the Python brain on all 280 recorded turns; context line equal on 328 texts, 464 lines, 40 calendars, 36 moment lines. check_all passed (AmikaCore 1511 tests, Bridge pytest 257); pushed f655f71; report sent to the lead (also D-273, R-003, F-tools-16)
- [x] Merged origin/claude/epic-brown-wgr4lg (a5ca805) into claude/v15-phone-turn as e386c43; memory conflicts resolved by union.
- [x] Merged claude/epic-brown-wgr4lg at 21eb30d into claude/v15-phone-turn; notes conflicts resolved (union, STATE both sides).
- [x] T-051 desktop-c reached 18 of 18 Mac UI tests in run 47052876123 and its code is merged; only its notes commit f6978657 is not.
- [x] T-072 and T-127: Mac app Touch Bar item closed by the same desktop-c result (no longer blocked).
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix (SegmentStream reads tags first); fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] listen-ahead brief committed (4835c23c) and sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v).
- [x] Lead at 419bea4 holds talkloop, alerts, redteam, listening, lab, heart, design, pairing and installer; the lead merged heart (D-49 verified; B5 follow-up), design f248378 with pairing 22904fb, installer c8870e9 and lab 698eb8f during the account limit (E178).
- [x] Lead merged lite and watch-interaction at 4bf6a56.
- [x] C1: OpenAmika-on-Mac study finished (docs/OPENAMIKA_ON_MAC.md); D-53 and D-54 recorded.
- [x] T-170 answered at L2356: the screen file sits in a folder inside the app; phone-ship's `PhoneCrisisScreen.shared` reads it once off main, `warmUp()` at launch, and the phone's turn asks it for its verdict. Agreed to use that one screen.
- [x] Merged lead 0578bd7 into claude/v15-crisis-reach locally as 9d69617 [skip ci] (L2392); it took the lead's side of memory/ conflicts.
- [x] Round 3 AmikaCore part done: `CrisisScreenChoice` and the care helper; 21 CrisisScreen tests pass on Linux (L2409, L2451).
- [x] Linux memory and timing for the screen (not the iPhone): resident 45.7 MB before, 161.0 MB loaded (+115.2 MB), 164.0 MB after the turns; load 2.57 s; a turn with the turn before known p50 62.6 ms, p95 91.3 ms, max 131.2 ms (366 turns) (L2462).
- [x] Parity still holds on the pinned fp16 file: 366 lines, 0 decisions differ, largest P(card) difference 0.0009 (L2462).
- [x] Notes-only commits pushed on claude/v15-crisis-reach (L2359), so the branch matched origin at that point.
- [x] T-168 check_all exit=0 on the merged branch (1643 tests in 267 suites) and push at 114998e; arm64 runs 47500222673 and 47504707430 both under the 50 ms bar (proxy, not the iPhone).
- [x] T-169 Send the lead the arm64 numbers after the push, as the lead asked: p50 23.1 ms and p95 40.7 ms (run 47500222673, proxy, not the iPhone), plus the new merge note and the note ids D-326 and F-build-71. [blocked until the push at T-168 is done]
- [x] T-154 check_all #8 exit 0 (1637 tests in 266 suites, L1886). Committed and pushed 30c96e21 to claude/v15-phone-eval with `[skip ci]`: MemoryStoreBrainMemory in AmikaCore, plus the phone-eval job in mind.yml.
- [x] T-155 phone-mind (session_01E2FzvkGMu3TTHLq54NUN8D) and the lead were messaged: mind.yml has a phone-eval job; the lead's D-335 steps 1 and 2 are done (L2010, L2011).
- [x] T-156 Held-out run 47508063289 (on adf03c7f) read and reported to the lead (L2010). Shipped brain, judge qwen2.5:7b x2, 84 replies per seed. Seed 1: python 0.692, swift 0.687, gap -0.005. Seed 2: python 0.685, swift 0.696, gap +0.011. Rules ok seed 1 0.833 to 0.869 (python to swift), seed 2 0.810 to 0.833.
- [x] Merged the lead's a5ca8056 into claude/v15-phone-eval as fa2a4930 (local). Conflicts in memory/ resolved; the librarian's sync ran; 20 tests pass (test_mind_phone_eval.py and test_character_workflow.py). Note ids: D-332 to D-337, F-ci-92, F-tools-55, F-phone-20 (governor test failed once under load), F-phone-21.
- [x] Run 47503796982 (3e720fc9) cancelled: the Swift setup failed with exit 132 because `| head -1` closed the pipe before the brain's `bye` reply; the fix reads the whole answer first. Recorded as D-328, F-ci-89 and F-phone-20 (the MindGovernor flake).
- [x] T-147 check_all exit 0 at L1715 (1632 Swift tests in 265 suites); pushed adf03c7f [skip ci] and dispatched held-out run 47508063289 on it (also T-116, R-011)
- [x] T-153 check_all exit 0 on the phone-eval merge state: 1632 Swift tests in 265 suites passed, including 'Her memory on the iPhone: parity with memory.py' (L1499). Commit and push still to do.
- [x] T-151 phone-mind's MindLlamaEngine landed: pushed 27ea2634 on claude/v15-phone-mind, merged by the lead in 30e0f524 and into claude/v15-phone-eval at 7196de25 (also T-151)

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Swift on this Linux PC: run from AmikaCore/ with `PATH=/opt/swift/usr/bin:$PATH`; foreground runs over 120 s move to the background, so read the output file.
- check_all: `.github/scripts/check_all.sh`, run in the background with output to a log and `rc=$?` taken from check_all itself; push only when it is 0 (F-tools-16). Its output is binary to grep, so use grep -a (F-build-13).
- Lint before compile.yml: `.github/scripts/lint_core_access.py` (F-build-78: an AmikaCore struct built by the app needs a public init).
- Targeted Swift run: `swift test --filter "BrainMindReal|BrainStoreReal|BrainParity|BrainMindModel|BrainStoreMemory|BrainPhoneTurn|MindGovernor|MemoryStore"` gave 38 tests in 8 suites passed (before round 2).
- Bridge pytest: `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -p no:cacheprovider`; about 6 min. `--timeout=120` is rejected (F-build-79).
- Last full AmikaCore run (checkall8): 1592 tests in 259 suites passed; the earlier checkall7 failed on aStreamEndedEarlyStopsTheReply with 2 issues. Round 2 check_all: 1639 tests in 268 suites (F-build-81).
- Branch claude/v15-phone-turn is at 57a1ac6 and pushed; phone-eval's MemoryStoreBrainMemory is at claude/v15-phone-eval b8e810d (AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0; lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036).
- Pinned goal (2026-12-05) is held by the user; the librarian does not change it.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
