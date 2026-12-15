---
title: State
type: state
through: "2026-12-05T17:03:54.761Z"
newest: 2026-12-05
---
# State

> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session ca86516d, 2026-12-05 17:03): be unreasonably ambitious use as many agents as you need. Nothing is off limits let's make this an amazing companion nothing off Limits fable 5.2 is available it can review work or anything u might need it for → then: Yes to all
- **Last step**: I'm checking a test that failed in the full run. It passes 3 of 3 on its own, so I'm rerunning the whole Swift suite to see whether it's flaky. (then ran Bash)

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-210 The user approved the phone-memory edit to amika-brain/amika_brain/memory.py for the 'who's my boss' fix ('Yes to all', L31651). Its permission check still refused the edit (L31707), so the edit stays held until the user allows it in that session's permission settings or approves its prompt.
- [ ] T-211 The user approved phone-eval's junk-fact filter ('Yes to all', L31651; D-405). phone-eval was told to go ahead: it drops learned facts that only say 'not mentioned', 'not specified', 'not known' or 'unknown', with the scorer untouched.
- [ ] T-183 User: run the not-measured phone items on a real iPhone (iOS file access while locked, her mind's load time, first sound, memory, heat, learn-call cost); the phone-first bars that only the phone can show wait on it. (T-183)
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

## Next
- [ ] T-208 DynamicTypeUITests testKeyTextsAtAccessibilityXXXL still fails (-902 'Invalid target app' twice) on probe run 47531554516 (3da3dea), which includes phone-amika's round 5 (602e12b5). Next: probe DynamicTypeUITests testKeyTextsAtAccessibilityXXXL with MindDownloadUITests and SettingsGroupsUITests (neither finished in 47531554516), once the compile.yml watchdog is committed. Dispatch the deciding run only after every probed test is green.
- [ ] T-192 phone-mind: report first token (median of turns 2 to 13, reuse on vs off) and the learn-call effect on reuse; the bar is that her next turn's read tokens equal the no-learn-call case and peak RSS rises by no more than 5% (sent L30658). The phone is 'not measured'.
- [ ] T-184 Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-209 T-210b [blocked on the permission check, not on the user]: phone-memory round 2 fixes memory-long q20 'Who's my boss at the new job?', which answers Priya on every brain. The user approved the edit ('Yes to all', L31651); the permission check refused it again (L31707).
- [ ] T-185 If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine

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
- [ ] T-150 [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)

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
- [in progress] #30 her-warmth: 348fe79 not shipped (D-353: crisis worse, held-out/warmth missed); ablation round A (example order) / B (+anger) vs lead
- [in progress] #33 Phone-first wave: review and merge phone-mind, phone-turn, phone-memory, phone-eval, phone-bakeoff, phone-pocket, phone-hands, phone-ship; crisis-reach round 2
- [in progress] #38 Green the iPhone UI tests via probes (D-364), then the next deciding run
- [done] #36 Deciding run 47514814572 on b797eff0: RED, both iPhone shards (F-ci-93); main not moved
- [done] #37 Phone gap closed: her learn call on the iPhone (phone-turn round 5, BrainLearner, D-401) merged 1447e871, pushed 709aaa83
- [done] #39 D-381 passed: reuse ships on (D-403, 73a7e5b1); phone-mind flips the default
- … 23 done earlier

## Files
- `.github/workflows/compile.yml`: probe watchdog (SIGINT at 31 min) added locally, uncommitted; its test is failing and must be fixed before commit.
- `.github/scripts/test_compile_workflow.py`: guard for the probe watchdog; currently fails its 'xcodebuild test ' assertion.
- `docs/compile/REQUEST.md`: probe request lines added: Pocket (d047b645), DT/MindDownload/SettingsGroups/Crisis/Pairing (3da3deaa); the last probe timed out.
- `.github/workflows/amika-brain.yml`: committed e0197ea6; the tests job deselects test_context_vectors_are_current, which runs in the with-the-bridge job.
- `.github/scripts/test_amika_brain_workflow.py`: new guard test (written, committed in e0197ea6); checks the Bridge-dependent test runs in with-the-bridge and that its imports are covered by the Bridge's pins.
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`: reuse-switch comment updated to D-381's eval bars (merged in e359511e); reuse stays off by default.
- `.context-librarian/cli.mjs`: updated to 0.2.0+897a37282d, committed 3671d0bb; the new handoff rule is R-012 (85265ee2).
- `.github/scripts/check_all.sh` and `.github/scripts/test_check_all.py`: app files parse skips a file the tree lacks (b4a63919, pushed in the lead).
- `memory/decisions.md`, `memory/findings/*.md`: merged worker notes renumbered to the lead's free ids (D max D-401, F-build max F-build-100, F-ci max F-ci-105, F-mind max F-mind-31).

## Done (recent)
- [x] T-193 ipa.yml run 47540599085 built the unsigned app; measured 168.7 MB download, about 225 MB on the phone and Watch, and 2.49 GB of her mind downloaded on first use. (L31035)
- [x] T-212 The compile probe watchdog (stop at 31 min with SIGINT) is committed and pushed as 709aaa83; the push left the branch with no 'ahead' count. (L30790, L30822)
- [x] T-213 The phone-turn round 5 merge was pushed as 709aaa83 after the full local check passed (1739 tests); 0f691de3 (1741 tests) was pushed later at L30890. (L30820, L30830)
- [x] T-200 D-381 is judged as passed and reuse ships on as D-403 (pushed as 73a7e5b1). The phone-mind default flip is delegated to phone-mind and is not confirmed here. (L31324, L31334)
- [x] T-206 Lead pushed d047b645, 0e8ece4f, e0197ea6 and 3da3deaa to claude/epic-brown-wgr4lg with the held commits; the R-010 hold ended when the probe runs ended (also R-003)
- [x] Probe 47525851874 on d047b645: PocketUITests both passed (testPocketDayShowsAndExportsNumbersOnly 132 s, testTalkInTheBackgroundGetsItsReply 90 s).
- [x] Probe 47522393927 on fb088c10: PairingUITests.testSettingsPairBridgeOpensTheScanner passed; DT, MindDownload and SettingsGroups failed (F-ci-102).
- [x] Merged locally and pushed: phone-eval (8b2c4f15), phone-mind (e359511e, reuse off), phone-turn round 4 (d9c6d880), phone-amika round 5 (602e12b5), crisis-reach round 4 (5169bd76), phone-pocket ready step (0c29d3e0).
- [x] Probe 47531554516 on 3da3dea ended red: the Probe step timed out at 35 min. CrisisUITests 3 of 3 and PairingUITests 4 of 4 passed; DT XXXL failed with -902; MindDownload and SettingsGroups did not finish.
- [x] context-librarian updated and committed as 3671d0bb; doctor: notes OK, cost warning ($16.42 over the $15 weekly budget), 18 open tasks.
- [x] T-205 Deciding run 47514814572 on b797eff0 ended red: apple (dynamic) and apple (rest) failed on iPhone UI tests (F-ci-93); the other gate jobs and apple-watch passed; main not moved (also R-004)
- [x] Lead pushed 520a1625 to claude/epic-brown-wgr4lg [skip ci]: the D-364 probe, F-ci-93 notes, Pair Bridge first in Settings, and the Dynamic Type clip evidence. Probe run 47522393927 started from the probe request line.

## Open questions
- User chose the free Apple ID first (D-402), then the paid Apple Developer account ($99/yr) for TestFlight later. Free vs paid still decides whether increased-memory-limit and background permissions are available.
- User: is Apple's on-device model free under R-001? The goal asked for this; not answered yet.
- User: vision route V1 or V2 (D-06)? D-004 also records 'Try both'; confirm which is still open (T-003).
- User: should Amika admit she is an AI when asked sincerely? D-065 (D-033 in the notes) has her never deny it.
- User: allow the eval scorer change (D-243)?

## Key context
- Lead branch claude/epic-brown-wgr4lg: origin at 73a7e5b1 (pushed, D-403). The phone-turn merge 556fbc16 and later notes commits (9d29d133, b0d9229d, 3b64ed6f) are local, not pushed. main is still at 2ed4045e.
- Probe (D-364): the last line of docs/compile/REQUEST.md that starts 'probe: ' names tests; compile.yml limit 35 min; compile_probe.py refuses any other name. Probe cost: two Pocket tests about 17 min end to end; six names about 37 min.
- Run 47531554516 (3da3dea): the step 'Probe (the iPhone UI tests the request's last line names, if any)' timed out after 35 minutes.
- Worker sessions: phone-amika session_01E2FzvmZiweYKPidNxFf535; phone-turn session_01E2FzvmcdoyYya81pLgZKom; phone-mind session_01E2FzvkGMu3TTHLq54NUN8D; phone-eval session_01E2Fzvizg34ZbHA3ZdTfpz1; phone-memory session_01E2FzvjYjMQd3328LYKyHuN; crisis-reach session_01E2FzvkFbWcPMVeTej6HUA2; phone-pocket session_01E2FzvmiWY4qR2Pa9C57ydn.
- Reuse: MindLlamaConfig.reuseAcrossTurns = true turns reuse on. D-381 passed, so reuse ships on by default (D-403); phone-mind is flipping the default.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-05: "User: say whether phone-memory may edit `amika-brain/amika_brain/memory.py` for the 'who's my boss' fix (memory-long q20 answers Priya, the new boss is Marco). The worker's permission check refused the edit, so nothing changes until you an…" became "The user approved the phone-memory edit to amika-brain/amika_brain/memory.py for the 'who's my boss' fix ('Yes to all', L31651). Its permission check still refused the edit (L31707), so the edit stays held until the user allows it in that …" (self-check, L31651, L31707: "Yes to all")
- 2026-12-05: "User: say whether phone-eval may drop learned 'facts' that only say 'not mentioned', 'not specified', 'not known' or 'unknown' (about 15 per seed on the phone, 10 to 12 on the Mac). The filter waits on it." became "The user approved phone-eval's junk-fact filter ('Yes to all', L31651; D-405). phone-eval was told to go ahead: it drops learned facts that only say 'not mentioned', 'not specified', 'not known' or 'unknown', with the scorer untouched." (self-check, L31651, L31654: "Yes to all")
- 2026-12-05: "User: decide whether the lead runs `ipa.yml` to measure the iPhone app's download size against the 200 MB bar; the size stays 'not measured' until you answer." became "ipa.yml run 47540599085 built the unsigned app and measured its size: 168.7 MB download, about 225 MB on the phone and Watch, plus 2.49 GB of her mind downloaded on first use." (self-check, L30977, L31035: "The app built successfully (run 47540599085).")
- 2026-12-05: "[in progress] Finish the compile probe watchdog in `.github/workflows/compile.yml`: a probe that runs past 31 minutes gets SIGINT so the result bundle and screenshots still come out before the 35-minute limit. The edit is uncommitted; `.gi…" became "Done: the compile probe watchdog (a probe past 31 minutes gets SIGINT) is committed and pushed as 709aaa83; test_compile_workflow.py passes 3 of 3." (self-check, L30790, L30821, L30726: "compile.yml: stop a long probe with SIGINT at 31 min so xcodebuild ends its result bundle")
- 2026-12-05: "Push the lead's local merge 1447e871 (phone-turn round 5) after the full local check passes. The full check on e359511e (log in the scratchpad at check_wave17.log) was still at about 89% when last read, and its exit line was not read." became "The lead's phone-turn round 5 merge is pushed: 709aaa83 after the full local check passed with 1739 tests (L30820), and later 0f691de3 with 1741 tests (L30888-L30890)." (self-check, L30830, L30820: "I pushed the lead to 709aaa83 (`[skip ci]`) after the full local check passed with 1739 tests.")
- 2026-12-05: "phone-eval: run D-381 on claude/v15-phone-mind 94c25e17 with reuse off, then on, on the same seeds; bars are held-out within 0.04 of gemma3:4b plus week, follow-up, memory-long and crisis. Merge the lead's head before its next push. Item 1…" became "D-381 is done: phone-eval's reuse on/off runs on a54aedc3 passed every bar (first token 0.44x on turns 2+, peak RSS within +10%), and reuse ships on (D-403, 73a7e5b1). phone-mind flips the default." (self-check, L31326, L31323: "D-381 passed. phone-eval's runs on a54aedc3 met every bar with reuse on")
- 2026-12-05: "T-210b [blocked on T-210] phone-memory round 2: memory-long q20 'Who's my boss at the new job?' answers Priya on every brain, seed and learn setting; the fix may not start until the user answers." became "T-210b [blocked on the permission check, not on the user]: phone-memory round 2 fixes memory-long q20 'Who's my boss at the new job?', which answers Priya on every brain. The user approved the edit ('Yes to all', L31651); the permission ch…" (self-check, L31651, L31653: "Yes to all")
- 2026-12-05: "Report round 6 to the lead (@parent) with run ids" was dropped (self-check, L31426, L31469: "phone-turn's round 6: a learn call that is stopped now frees her turn within +24 ms, median of 10 trials, run 47537903977.")
- 2026-12-05: "User: buy the paid Apple Developer account ($99/yr) for TestFlight? Free vs paid decides whether increased-memory-limit and background permissions are available; without it the Watch app has no free install route found on iOS 27." became "User chose the free Apple ID first (D-402), then the paid Apple Developer account ($99/yr) for TestFlight later. Free vs paid still decides whether increased-memory-limit and background permissions are available." (self-check, L30895: "Let's get the free version first, then we will get the paid Apple developer account.")
- 2026-12-05: "Lead branch claude/epic-brown-wgr4lg: origin at e359511e (pushed); local merge 1447e871 (phone-turn round 5) not pushed. main is still at 2ed4045e." became "Lead branch claude/epic-brown-wgr4lg: origin at 73a7e5b1 (pushed, D-403). The phone-turn merge 556fbc16 and later notes commits (9d29d133, b0d9229d, 3b64ed6f) are local, not pushed. main is still at 2ed4045e." (self-check, L31327, L31451: "git push -q -u origin claude/epic-brown-wgr4lg")
- 2026-12-05: "Reuse: MindLlamaConfig.reuseAcrossTurns = true turns reuse on; the default stays off until D-381's eval passes." became "Reuse: MindLlamaConfig.reuseAcrossTurns = true turns reuse on. D-381 passed, so reuse ships on by default (D-403); phone-mind is flipping the default." (self-check, L31326, L31323: "D-381 passed. phone-eval's runs on a54aedc3 met every bar with reuse on")
- 2026-12-05: "[blocked on phone-amika's next commit] DynamicTypeUITests testKeyTextsAtAccessibilityXXXL still fails (-902 'Invalid target app' twice). Once phone-amika sends its commit, merge it, then probe DT XXXL plus MindDownloadUITests, then Setting…" became "DynamicTypeUITests testKeyTextsAtAccessibilityXXXL still fails (-902 'Invalid target app' twice) on probe run 47531554516 (3da3dea), which includes phone-amika's round 5 (602e12b5). Next: probe DynamicTypeUITests testKeyTextsAtAccessibilit…" (self-check, L30254, L30612: "round 5 merged (602e12b5)")
- 2026-12-05: "[blocked] Push the local notes commits 271bbcf1 (D-352) and dd3b36d3 (D-353) on claude/epic-brown-wgr4lg; they wait for deciding run 47514814572 to end (R-010)." became "[blocked] Push the local notes commit dd3b36d3 (D-353) on claude/epic-brown-wgr4lg; it waits for deciding run 47514814572 to end (R-010). D-352's commit 271bbcf1 already went out with the lead's push at 831f580b." (self-check, L28296, L28303: "0578bd73..831f580b claude/epic-brown-wgr4lg -> claude/epic-brown-wgr4lg")
- 2026-12-05: "Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; cla…" became "Lead branch claude/epic-brown-wgr4lg: origin at 0cc07275 (pushed, [skip ci]); later local commits through c75be710 are held under R-010 until deciding run 47485494026 ends. main was last fast-forwarded to 2ed4045e (E153). Other branches: c…" (self-check, L24446, L24804: "0cc07275 CI: run the iPhone UI suite in two shards and flush its log lines [skip ci]")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
