---
title: State
type: state
through: "2026-12-06T09:20:38.556Z"
newest: 2026-12-06
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session ca86516d, 2026-12-06 09:20): See what's the best way to do this (answering: "Public download of the build?")
- **Last step**: Pushed the batch (lead is now a2b3035b) and started the new phone build and compile check. Telling the workers the new base. (then ran Bash, mcp__claude-code-remote__send_message, TaskUpdate)

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-183 user: install the newest build, IPA run 47624692769 (on 672cb778, 170.4 MB, bundle com.amika26698, artifact 15977825884; the lead's IPA 47632461100 on a2b3035b is building now), trust it, download her mind, then run Lab > On this phone > Device day > Run the 10 scripted turns > Copy report and paste it here. The phone-only bars wait on it (also T-183)
- [ ] T-211 user: type yes in the 'Amika v1.5 (Opus): her-warmth' session so its push goes through; her character fixes wait on this (also D-405).
- [ ] T-210 user: allow phone-memory's edit to amika-brain/amika_brain/memory.py (irregular-verb recall table, the grow/grew recall fix, the 'who's my boss' fix). Its permission check still refused the edit after the user's 'Yes to all' (L31651); the 'Bend' answer for q22 waits on it.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

## Next
- [ ] T-224 [in progress] Lead Compile 47632459320 and IPA 47632461100 are queued or running on the lead at a2b3035b (probe names testHomesSetupCardIsShortAtTheLargestSize, the easy-setup path tests, Onboarding fresh install and Device day; the Lab audit is left out). When done, read the probe lines and send easy-setup and phone-pocket their results. Easy-setup still owes: F1, the Show all item and the whole-file item, one probe naming single tests, then the reviewer reads the head again.
- [ ] T-217 phone-turn: its 13-1/13-2, C (recordScreenTiming before the send), item 3 and ec512da were cherry-picked into the local lead (1f5294e4). Still owed from phone-turn: Compile on its branch, its part 2 (the can't-do note, with the own-history sentence as a switch, built only after approval), the B2 first-token before/after numbers, and the MacNeed slot-clearing call the hands asked for (also…
- [ ] T-229 crisis-reach: K1 plus a tail read for long turns with no sentence end, frozen before scoring. Bars from the lead: END and END40w at least 30 of 40 as written; longOrd false at most 2 of 40; longBefore at most 1 of 10; multi-sentence ordinary set false cards no more than today's + 2 of 40. The lead runs its 59-line set and the new 60-line set (scratchpad/blind/crisis_blind_long.json, never…
- [ ] T-226 parity-guard: merged 8d311b82 (a2b3035b). Next: its remaining round-14 items (names taken from talk first; the _HOME class), each with a test in both ports, Swift = Python, memory vectors re-recorded, check_all 0; send the sha before the lead merges. The reviewer's lines are in docs/reviews/tests-on-parity-guard/round14-lines.txt on its branch at 6cd9dfb9 (also F-parity-03)
- [ ] T-218 phone-amika: merged 14d0111d (no-Mac row uses SetupStatus.macRow) into the lead. Next: one probe round, then the finished audit table (new screens as rows) and its three best next screens for her on the phone. Its Lab header (Report, 18.81:1) waits on the user's decision (D-416) (also T-223, T-227, D-364)
- [ ] T-184 [as of 2026-12-05] Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-185 [as of 2026-12-05] If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine
- [ ] T-232 [in progress] his-life worker (session_01E2Fzvk8BkyLnWCJFoiXy2B, branch claude/v15-his-life, brief docs/briefs/his-life.md, D-426): building the closed class for questions about his life with nothing held. After its freeze, fable-review-app writes a blind set (30 unheld questions, 30 talk, 20 held); phone-eval scores memory-long, backstory, backstory-2 and held-out; merge when bars hold (life at…
- [ ] T-225 phone-eval: re-probe the missed set on c3ed22e2's rules and send build A (can't-do note) vs control; the verdict decides B2. phone-hands round 5 is owed (a time said before the order; turning off a named alarm), built only where the iPhone can really do it (also D-407)
- [ ] T-233 Phone-ship: TestFlight readiness check without an account (Apple upload rules offline on the unsigned .ipa, privacy manifest, purpose strings, a no-secrets archive job, entitlements, the QUICKSTART checklist, whether a free install's data carries over). Report one line per rule: passed, fixed (commit), or not checkable without an account.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-150 [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-227 phone-mind: merged on the lead at 0629893f. Peak RSS job run 47581414656 bar 2 at 1.0504x is not met; report all three ratios. Any macOS samples wait for the user's go.
- [ ] T-113 [as of 2026-12-05] [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [as of 2026-12-05] [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 [as of 2026-12-05] Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-140 [as of 2026-12-05] Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 [as of 2026-12-05] Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [as of 2026-12-05] [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [as of 2026-12-05] [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [as of 2026-12-05] [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-06._
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #18 iPhone 17 Pro Max on iOS 27: phone-brain and device-day workers (review and merge)
- [in progress] #19 Wave 3: memory-life, trust-care, look-her, own-voice (review and merge each)
- [in progress] #20 Wave 4: install-week, mail-truth, intel-waits, wrist (review and merge each)
- [in progress] #22 Wave 6: device-truth, watch-reply open; first-word, mouth-everywhere, phone-amika, her-tone (b23d9384, early deep_done not shipped) merged
- [in progress] #27 listen-ahead merged locally 06e607f3 (ears 1.84→0.54 s; Intel first sound 1.96–2.97 s sooner); round 2: dropped-turn read cost; check_all running; push after run 47474147288
- [in progress] #30 her-warmth: 348fe79 not shipped (D-353: crisis worse, held-out/warmth missed); ablation round A (example order) / B (+anger) vs lead
- [in progress] #33 Phone-first wave: review and merge phone-mind, phone-turn, phone-memory, phone-eval, phone-bakeoff, phone-pocket, phone-hands, phone-ship; crisis-reach round 2
- [in progress] #38 Green the iPhone UI tests via probes (D-364), then the next deciding run
- [in progress] #44 Lead pushed at a2b3035b (phone-memory, parity-guard r14, easy-setup S1-S4 + short card, macRow; check_all 0, 2204 Swift). Compile 47632459320 + IPA 47632461100 running. Next batch: phone-turn turnBegins + 13-a/b/c + punctuation count, hands round 5, phone-pocket MEASURE line, parity-guard names-from-talk, easy-setup F1. Part 2 (B2 + note) waits on phone-eval's build A verdict
- [in progress] #46 Newest installable build: IPA 47624692769 on 672cb778 (easy setup in; com.amika26698, 170.4 MB of 200, check_ipa ok, artifact 15977825884, kept to 2027-01-05). Waiting on the user's install + Device day report (learn-context A/B: off, then on)
- [in progress] #47 Easy install: free line + QUICKSTART ready; build 47624692769 has the guided setup (8 taps to her first reply, 10 to Home). Recommended TestFlight to the user (asked: buy the account now?). phone-ship: TestFlight readiness without an account (upload rules offline, privacy manifest, no-secrets archive job)
- [in progress] #50 his-life worker (session_01E2Fzvk8BkyLnWCJFoiXy2B) building the closed class; then blind set from fable-review-app, phone-eval scores, merge when bars hold
- [in progress] #51 TestFlight readiness without an account (phone-ship) + the user's answer on buying the developer account
- [in progress] #52 Crisis screen on long turns: crisis-reach builds K1 + tail reading; lead's blind long-turn set (60 lines) scored before and after
- [done] #45 Lead pushed 532b5408; Swift coverage 47570105027 and amika-brain 47570107126 green
- [done] #48 Clock leak fixed and pushed at d52299f0 (F-ci-112); every worker told to merge; phone-eval re-baselines held-out; parity-guard builds the moved-clock check
- [done] #49 Lead pushed f8990618 (phone-memory, phone-hands, 600 s test waits; check_all 0, 1971); Swift coverage 47603709304 and amika-brain 47603711189 green
- … 30 done earlier

## Files
- docs/briefs/his-life.md: his-life brief for the closed class of questions about his life (17e9b5a7); pushed on branch claude/v15-his-life.
- docs/compile/REQUEST.md: lead's probe line for the 672cb778 batch; Lab audit left out of the probe (D-416).
- .github/workflows/compile.yml: probe log filter now also passes MEASURE lines (257d16a9), so phone-pocket's screen timing reaches the log.
- tools/memory_vectors.py: phone-memory's recorder with a fixed clock and --check; check_all runs it, and after any memory.py change it must be re-run and committed (51e4a260 merged).
- AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/brain.json: memory vectors re-recorded after parity-guard's memory.py changes (225 scenarios).
- AmikaCore/Sources/AmikaCore/SetupStatus.swift: macRow made public (phone-amika 14d0111d, cherry-picked to the lead as a2b3035b); one source for the Setup card and the Settings no-Mac row.
- AmikaPhone/Services/LiteAmika.swift: phone-turn to set addsPunctuation on the fallback request after its check; not yet changed.
- memory/decisions.md: D-1500 tap count corrected to 8 and 10 (easy-setup); D-426 own-history sentence does not ship.
- docs/KNOWN_ISSUES.md: parity-guard's one-line note for the 14-3 case (errs toward forgetting).
- docs/QUICKSTART.md: phone-ship's 11-step rewrite (59b6d3b6); phone-ship now checking TestFlight readiness.
- scratchpad/blind/crisis_blind_long.json and scratchpad/bin/score_blind_long.py: lead's 60-line blind long-turn crisis set and its scorer; never committed; counts only shown to workers.
- `/tmp/claude-0/-home-user/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/scratchpad/bin/score_blind_long.py`: written (L40313)
- `/tmp/claude-0/-home-user/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/scratchpad/blind/make_long.py`: written (L40311)

## Done (recent)
- [x] Lead pushed a2b3035b (phone-memory 51e4a260, parity-guard 8d311b82, easy-setup 453d68d, phone-amika 14d0111d): check_all exit 0, 2204 Swift tests in 398 suites, Bridge 3686 passed.
- [x] Lead pushed 384638da, 257d16a9 (MEASURE filter), c3ed22e2 (hands spelled-out numbers, parity-guard wait lint, crisis-reach tests, phone-eval judge) and 672cb778 (easy-setup 1035cf2, phone-turn Delete All fixes, hands round 4, phone-pocket): each gate exit 0.
- [x] Newest installable build: IPA 47624692769 on 672cb778, 170.4 MB of 200, check_ipa ok, kept to 2027-01-05.
- [x] Lead probe 47624691203 on 672cb778: both DeviceDayUITests pass; only testLabPassesTheAccessibilityAudit fails, on one header at 18.81:1 (F-ci-114).
- [x] Hands blind round 14 on c3ed22e2: talk taken 0 of 30, bar met; 8 of 20 requests not taken (F-hands-02).
- [x] Crisis screen, Swift release run on the blind set of 59: 29 of 30 caught, 3 of 29 false cards, 0 decisions differ.
- [x] Blind long-turn crisis baseline on 384638da: today's screen carded 24 of 30; the 6 missed are all carded when read alone (saved to memory/findings/crisis.md).
- [x] Memory vectors: phone-memory's recorder merged with --check in check_all; vectors re-recorded after parity-guard's change.

## Open questions
- User: buy the Apple Developer account now ($99/yr, D-402) for the TestFlight route? Recommended yes. Without it the install is the free WatchBridge line, a trial that needs the Mac for 11 hand steps and a weekly re-sign.
- User: Accessibility audits that measure far above the contrast bar (the Lab header 'Report' at 18.81:1, and element-less 'Text clipped' issues; D-416, T-223): log them without failing the build (Option A, recommended) or keep them failing (Option B)? The phone-amika table, the Pair/Settings XXXL decision and easy-setup's Lab test wait on it.
- User: publish the unsigned .ipa as a public download (D-418: ipa.yml's public step is built but off until AMIKA_PUBLISH_IPA=1)? Recommended yes; without it the Mac line needs a GitHub login.
- User: is the app icon candidate (pink heart with her voice inside, on the dark ground) yes, or what should change? The phone-ship placeholder is teal until then.
- User: OK to run two more model test runs on GitHub's Mac runners (the phone-mind speed-up after her learn call)? Without them the speed-up ships off behind a Lab switch.
- [as of 2026-12-05] User: vision route V1 or V2 (D-06)?

## Key context
- Lead branch claude/epic-brown-wgr4lg: pushed at a2b3035b, local HEAD the same. Lead session session_01E2Fzvjg9MPV57DYBrUApSA. Gate: bash .github/scripts/check_all.sh with the log in the scratchpad; read the exit= line from the log file, not through a pipe. A passing log ends ALL PASSED, then exit=0.
- Lead runs now: Compile 47632459320 and IPA 47632461100 on a2b3035b. Earlier: Compile 47624691203 on 672cb778 (all three builds green, probe failed only on the Lab header); Compile 47629769364 on 453d68d failed the largest dark audit.
- Install line (for the user): bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh). Guide: docs/QUICKSTART.md.
- Memory vectors: tools/memory_vectors.py records; python3 tools/memory_vectors.py --check (unverified) is a check_all step and in the amika-brain job. After any memory.py or eval-script change: run the recorder and commit the vectors, or check_all fails at 'memory vectors'.
- Lab audit failure: header 'Report', frame (16, 186, 370, 44), measured 18.81:1, unchanged between evidence and audit (the D-416 class). Do not hide it without the user's decision.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-06: "[in progress] Lead Compile 47632459320 and IPA 47632461100 are running on the lead at a2b3035b (probe names testHomesSetupCardIsShortAtTheLargestSize, the easy-setup path tests, Onboarding fresh install and Device day; the Lab audit is lef…" became "[in progress] Lead Compile 47632459320 and IPA 47632461100 are queued or running on the lead at a2b3035b (probe names testHomesSetupCardIsShortAtTheLargestSize, the easy-setup path tests, Onboarding fresh install and Device day; the Lab au…" (self-check, L40464, L40549: "Easy-setup still owes: F1, the Show all item, the Watch's 'Ready' line (S4)")
- 2026-12-06: "[in progress] phone-turn: merged into the lead as db97d329 (round 9 widening backed out in 68a50949 per D-422; the lead pushed 051e78f7). Still to do: its round 12-1 fix (an epoch in forget(), a screen begun before Delete All keeps nothing…" became "state, next step: [in progress] phone-turn: merged into the lead as db97d329 (round 9 widening backed out in 68a50949 per D-422; the lead pushed 051e78f7). Its round 12-1 fix (an epoch in forget(), a screen begun before Delete All keeps no…" (self-check, L38312, L38529, L38530: "Lead pushed 051e78f7 with phone-turn in")
- 2026-12-06: "parity-guard: do the moved-clock and time-zone check (static list of real-clock reads; run_zones.sh over UTC, +14, -12 and America/Los_Angeles; LookTurnTests.swift:47 and :82-84 fail under Los Angeles). Run the backstop vectors after crisi…" became "state, next step: parity-guard: do the moved-clock and time-zone check (static list of real-clock reads; run_zones.sh over UTC, +14, -12 and America/Los_Angeles, to confirm 0 failures on the lead after the UTC fix to LookTurnTests). The ba…" (self-check, L37492, L37631, L37737, L38529: "Lead pushed 051e78f7 with phone-turn in")
- 2026-12-06: "user: the notes librarian has filed nothing since 14:26 UTC because weekly spend ($17.79) passed its $15 budget (L32066); raise the budget or run `context-librarian doctor`. Not changed from here (R-005)." was dropped (self-check, L36767, L37319: "Saved F-ci-112")
- 2026-12-05: "phone-eval: run C 47579050144 and the control run finish first, then held-out on the lead head (python and swift, seeds 1 and 2, phone gguf, D-407 scorer). Bar: within seed spread of the last lead numbers (swift 0.685/0.682). Phone-eval he…" became "phone-eval: run C 47579050144 has completed (success); its verdict is not yet read, and the control run finishes first, then held-out on the lead head (python and swift, seeds 1 and 2, phone gguf, D-407 scorer). Bar: within seed spread of …" (self-check, L36394: "completed success")
- 2026-12-05: "Review and merge the workers' next commits as they pass: fable-review-core round 3 (C-1, C-2, C-3 still open; FableRound3CrisisTests) and fable-review-app round 4; parity-guard (claude/v15-parity-guard, bcae90ae, session_01E2FzvjVJEdkiULW5…" became "Review and merge the workers' next commits as they pass: fable-review-core round 3 (C-2, C-4 and the learner half of C-3 closed; C-1 still waits on crisis-reach's commit; the C-3 note on Bridge verdicts slower than 2 s is not being asked f…" (self-check, L32713, L32720, L32627: "fable-review-core round 3 (C-1, C-2, C-3 still open; FableRound3CrisisTests)")
- 2026-12-05: "User: say whether phone-memory may edit `amika-brain/amika_brain/memory.py` for the 'who's my boss' fix (memory-long q20 answers Priya, the new boss is Marco). The worker's permission check refused the edit, so nothing changes until you an…" became "The user approved the phone-memory edit to amika-brain/amika_brain/memory.py for the 'who's my boss' fix ('Yes to all', L31651). Its permission check still refused the edit (L31707), so the edit stays held until the user allows it in that …" (self-check, L31651, L31707: "Yes to all")
