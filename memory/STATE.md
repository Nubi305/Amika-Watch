---
title: State
type: state
through: "2026-12-06T11:26:01.806Z"
newest: 2026-12-06
---
# State

> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session ca86516d, 2026-12-06 09:20): See what's the best way to do this (answering: "Public download of the build?")
- **Last step**: Notes on the review rounds are saved. Pushing them, then assembling batch 5 (audit helper, setup test fix, TestFlight page for iPhone-only). (then ran Bash)

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-183 user: install the newest build, IPA 47636350888 (on e7f221ee, 170.4 MB, com.amika26698, artifact 15982706140), trust it, download her mind, then run Lab > On this phone > Device day > Run the 10 scripted turns > Copy report and paste it here. The phone-only bars wait on it (also T-183)
- [ ] T-210 user: allow phone-memory's edit to amika-brain/amika_brain/memory.py (irregular-verb recall table, grow/grew recall fix, 'who's my boss' fix). Its permission check still refuses the edit after the user's 'Yes to all'; the 'Bend' answer for q22 waits on it.
- [ ] T-211 user: type yes in the 'Amika v1.5 (Opus): her-warmth' session so its push goes through; her character fixes wait on this (also D-405).
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

## Next
- [ ] T-234 [blocked] T-hands phone-hands (session_01E2FzvjtYivmWw3ZbBLSJ1Z): fix blocker 18-a in AmikaCore/Sources/AmikaCore/HandsNames.swift (after a narrowed 'Which one', answering 'both' cancels every alarm; reproduced 4 of 4) with a test, check_all 0, send one sha. The lead's IPA 47643477307 on cc021874 was cancelled and no build is made from the lead until this is closed; the reviewer re-runs round 18 before the merge.
- [ ] T-235 [in progress] Lead Compile 47643475533 on cc021874 (probe: DeviceDayUITests, PhoneHandsUITests, OnboardingUITests fresh install). When it ends, read its probe lines and send phone-turn, phone-hands and phone-pocket their results.
- [ ] T-236 [in progress] Keep her memory (task #53; phone-memory session_01E2FzvjYjMQd3328LYKyHuN, branch claude/v15-phone-memory at f003add7; D-427): fable-review-core's security review (round 15, report at origin/claude/v15-fable-review-core cf703fb4) is open; phone-memory adds the reload after import and fixes 15-1 to 15-4. Merge after review holds, Compile 47641222902 and IPA 47641224434 are green, and…
- [ ] T-218 [in progress] phone-amika b20ed0ca: probe 47637934285 had one red, CrisisUITests.swift:29 on 'Crisis Text Line' at 6.83:1 (D-416 class; stays red until the user decides). Batch 5 takes it with easy-setup 09379da (probe 47639774196 green) and phone-ship's export-compliance commit (ITSAppUsesNonExemptEncryption, sha pending) (also T-223, T-227, D-364)
- [ ] T-232 [in progress] his-life round 3 (session_01E2Fzvk8BkyLnWCJFoiXy2B; frozen head 7c403415): blind round 17 met talk 0/30 and wrong not-held 0/20 but found blocker 17-a (a statement opening with a wh word and no full stop is dropped as a question). Fix by class (inversion test, noun-head frame), freeze, fresh blind set. phone-eval (T-225, session_01E2Fzvizg34ZbHA3ZdTfpz1) is running 7c403415…
- [ ] T-184 [as of 2026-12-05] Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-185 [as of 2026-12-05] If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine
- [ ] T-237 [in progress] true-word (session_01E2FzvkS4o9W7CxQTCZtiU5, branch claude/v15-true-word at b56c5124, brief docs/briefs/true-word.md, D-428): rebuild deed_care.py with the lead's five fixes (claims match the ask's deed class, asks mid-message, live topics need a live frame, lines true per class, sentence-by-sentence on live turns), freeze, blind set, then phone-turn wires the DeedSignal gate.…
- [ ] T-226 [in progress] parity-guard (session_01E2FzvjVJEdkiULW5uNefQ9): after the reviewer's re-read of round 15, one apostrophe normalisation at every rule entry (memory.py _DISTRESS, about_him.py PRON, MemoryLearnAboutHim.swift), vectors recorded again, send one sha. T-229 crisis-reach (session_01E2FzvkFbWcPMVeTej6HUA2): port PAIR for sentences behind a default-off switch, both ports, then both…

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-150 [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-227 phone-mind: merged on the lead at 0629893f. Peak RSS job run 47581414656 bar 2 at 1.0504x is not met; report all three ratios. Any macOS samples wait for the user's go.
- [ ] T-217 phone-turn: its 13-1/13-2, C (recordScreenTiming before the send), item 3 and ec512da were cherry-picked into the local lead (1f5294e4). Still owed from phone-turn: Compile on its branch, its part 2 (the can't-do note, with the own-history sentence as a switch, built only after approval), the B2 first-token before/after numbers, and the MacNeed slot-clearing call the hands asked for (also…
- [ ] T-229 crisis-reach: K1 plus a tail read for long turns with no sentence end, frozen before scoring. Bars from the lead: END and END40w at least 30 of 40 as written; longOrd false at most 2 of 40; longBefore at most 1 of 10; multi-sentence ordinary set false cards no more than today's + 2 of 40. The lead runs its 59-line set and the new 60-line set (scratchpad/blind/crisis_blind_long.json, never…
- [ ] T-225 phone-eval: re-probe the missed set on c3ed22e2's rules and send build A (can't-do note) vs control; the verdict decides B2. phone-hands round 5 is owed (a time said before the order; turning off a named alarm), built only where the iPhone can really do it (also D-407)
- [ ] T-233 Phone-ship: TestFlight readiness check without an account (Apple upload rules offline on the unsigned .ipa, privacy manifest, purpose strings, a no-secrets archive job, entitlements, the QUICKSTART checklist, whether a free install's data carries over). Report one line per rule: passed, fixed (commit), or not checkable without an account.
- [ ] T-113 [as of 2026-12-05] [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [as of 2026-12-05] [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 [as of 2026-12-05] Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-140 [as of 2026-12-05] Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 [as of 2026-12-05] Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id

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
- [in progress] #44 Lead pushed at 1b4a180e (batch 3). Batch 4 merged locally at 89d6665a (phone-turn ed429352: 13-a/13-c, turnBegins, punctuation, stt counts, note + switch out; hands round 6 d98f02a5; phone-pocket 15c7b732 report fields); gate full25 running since 11:02; push [skip ci] when 0, then Compile + IPA on the lead. Batch 5: phone-amika b20ed0ca, easy-setup 09379da, phone-ship next sha, parity-guard after re-read
- [in progress] #46 Newest installable build: IPA 47636350888 on e7f221ee (hands round 5, setup fixes, privacy manifests; com.amika26698, 170.4 MB, check_ipa ok, App Store offline rules pass, artifact 15982706140, kept to 2027-01-05). Waiting on the user's install + Device day report (learn-context A/B: off, then on)
- [in progress] #47 Easy install: free line + QUICKSTART ready; build 47632461100 has the guided setup (8 taps to her first reply, 10 to Home). Recommended TestFlight to the user (asked: buy the account now?); phone-ship writes docs/TESTFLIGHT_DAY.md (every click, no Mac) and the new-bundle-prefix rule
- [in progress] #50 his-life round 3 (unfrozen): blind round 17 on 7c403415 met talk 0/30 and wrong not-held 0/20, life asks 20/30 (line 24), BLOCKER 17-a (a statement opening with a wh word, no full stop, dropped as a question). Sent as classes: inversion test, noun-head frame. phone-eval running 7c403415 on her real mind (47639758807, 47639765955, 47639772802, 47639778990)
- [in progress] #51 TestFlight readiness: phone-ship 5e5a0e6 done offline (privacy manifests added, rehearsal job 47630574319 green, rules doc); merge next batch. Needs the account: signing, app record, upload. User's answer on buying the account still open
- [in progress] #52 Crisis screen on long turns: crisis-reach builds K1 + tail reading; lead's blind long-turn set (60 lines) scored before and after
- [in progress] #53 Keep her memory: built and pushed at f003add7 (check_all 0; Compile 47641222902 + IPA 47641224434 running). fable-review-core reviewing security first; phone-memory adds the reload after import. Merge after review holds + Compile green + sizes within 0.2 MB
- [in progress] #54 true-word: rule built at b56c5124 (deed_care.py + Swift twin, sets written first). Lead's read sent: claims must match the ask's deed class, asks mid-message, live topics need a live frame (emotional "cold/lost" lines), lines true per class, sentence-by-sentence on live turns. phone-turn passes booked list + Look + paired; holds text to sentence ends only where the rule can fire. Then freeze → blind set → phone-eval by hand → voice review → wire + B2
- [done] #45 Lead pushed 532b5408; Swift coverage 47570105027 and amika-brain 47570107126 green
- [done] #48 Clock leak fixed and pushed at d52299f0 (F-ci-112); every worker told to merge; phone-eval re-baselines held-out; parity-guard builds the moved-clock check
- [done] #49 Lead pushed f8990618 (phone-memory, phone-hands, 600 s test waits; check_all 0, 1971); Swift coverage 47603709304 and amika-brain 47603711189 green
- … 30 done earlier

## Files
- docs/briefs/true-word.md: brief for the true-word worker (her false claims of having done or looked something up); committed at a9c0a04d and 35b922bc.
- docs/compile/REQUEST.md: lead's batch 4 probe line at cc021874 (DeviceDayUITests, PhoneHandsUITests, OnboardingUITests fresh install).
- AmikaCore/Sources/AmikaCore/HandsNames.swift: holds blocker 18-a (answering 'both' after a narrowed 'Which one' cancels every alarm); phone-hands is fixing it.
- AmikaCore/Sources/AmikaCore/Hands.swift and HandsTimer.swift: phone-hands round 5 and round 6 merged on the lead (e7f221ee, cc021874).
- AmikaCore/Sources/AmikaCore/DeviceDay.swift and AmikaPhone/Services/PhoneDeviceDay.swift: DeviceDayReport.text takes appGroup:, disk: and speech: (phone-turn's stt.* counts); merged at 89d6665a.
- tools/device_day_report.py and tools/test_device_day_report.py: phone-pocket's report fields and parser; merged at 89d6665a.
- AmikaPhone/Services/LiteAmika.swift: phone-turn's punctuation on the fallback recogniser; merged in batch 4 (ed429352).
- docs/TESTFLIGHT_DAY.md, .github/scripts/asc_check.py, docs/TESTFLIGHT_RULES.md, docs/QUICKSTART.md: phone-ship's TestFlight day page and App Store Connect check (e1d8bfdf, merged at b8e35452). Steps 5 and 7 still need iPhone-only wording.
- Config/Privacy/AmikaPhone/PrivacyInfo.xcprivacy and project.yml: privacy manifests in the four bundles (phone-ship 4cc27523, merged at e7f221ee).
- testkit/evals/character/replies/ordinary.json and testkit/evals/tests/test_ordinary_replies.py: her 581 real replies to ordinary talk from phone-eval 7bb6dfb9 (b08d36eb); build A's variants were removed (D-428).
- memory/decisions.md: D-427 (keep her memory: passphrase-protected export, import replaces), D-428 (the can't-do note and own-history sentence do not ship), D-429 (a hands round that cancels or deletes gets its blind round before the merge).

## Done (recent)
- [x] T-224 lead Compile 47632459320 and IPA 47632461100 on a2b3035b: all green, probe 6 of 6; IPA 170.4 MB, check_ipa ok.
- [x] Lead pushed e7f221ee (batch 2: hands round 5 at 2004f69f, blind round 15 talk 0 of 30; easy-setup 77b6d1f; phone-pocket MEASURE line; phone-ship privacy manifests). Gate 2210 Swift, Bridge 3687. Compile 47636348162: probe 5 of 6, short Setup card test red. IPA 47636350888 green: four privacy manifests, offline App Store rules pass.
- [x] Lead pushed 1b4a180e (batch 3: TestFlight day page and asc_check, hands c29b56ec, eval's 581 real replies). Gate exit 0, 2212 Swift.
- [x] Lead pushed cc021874 (batch 4: phone-turn ed429352, hands round 6 d98f02a5, phone-pocket 15c7b732). Gate exit 0, 2233 Swift, Bridge 3687.
- [x] D-428: phone-eval's verdict failed the missed bars for build A (can't-do note: invented 20/17, says done 22/23; shipped 18/19, 22/22); held-out passed. The note and own-history sentence do not ship; the turn answers for her through true-word.
- [x] his-life round 1 (q22): 'I don't have that one. Tell me?' in 8 of 8 runs (run 47635494083); bar met on 31c81667.
- [x] Blind round 18 on hands d98f02a5 (fable-review-app): talk taken 0 of 30, wrong time booked 0, but blocker 18-a found.
- [x] Lead pushed a2b3035b (phone-memory 51e4a260, parity-guard 8d311b82, easy-setup 453d68d, phone-amika 14d0111d): check_all exit 0, 2204 Swift tests in 398 suites, Bridge 3686 passed.

## Open questions
- User: buy the Apple Developer account now ($99/yr, D-402) for the TestFlight route? Recommended yes. Without it the install is the free WatchBridge line, which needs the Mac for 11 hand steps and a weekly re-sign. A free install's memory does not carry over to TestFlight.
- User (D-416, T-223): Accessibility audits that measure far above the contrast bar (Lab header 'Report' at 18.81:1; Crisis Text Line at 6.83:1; element-less 'Text clipped' issues): log them without failing the build (Option A, recommended) or keep them failing (Option B)? The phone-amika table, the Pair/Settings XXXL decision and easy-setup's Lab test wait on it.
- User: publish the unsigned .ipa as a public download (D-418: ipa.yml's public step is built but off until AMIKA_PUBLISH_IPA=1)? Recommended yes; without it the Mac line needs a GitHub login.
- User: is the app icon candidate (pink heart with her voice inside, on the dark ground) yes, or what should change? The phone-ship placeholder is teal until then.
- User: OK to run two more model test runs on GitHub's Mac runners (the phone-mind speed-up after her learn call)? Without them the speed-up ships off behind a Lab switch.
- [as of 2026-12-05] User: vision route V1 or V2 (D-06)?

## Key context
- Lead branch claude/epic-brown-wgr4lg: pushed at d5755422, local HEAD the same; lead session session_01E2Fzvjg9MPV57DYBrUApSA. Gate: check_all.sh logged to the scratchpad; read the exit= line from the log file, not through a pipe. A passing log ends ALL PASSED, then exit=0.
- Newest installable IPA: run 47636350888 on e7f221ee: artifact 15982706140, 170374806 bytes (170.4 MB of 200), com.amika26698, kept to 2027-01-05. Lead IPA 47643477307 on cc021874 was cancelled (blocker 18-a).
- Lead runs now: Compile 47643475533 on cc021874. Earlier: Compile 47636348162 (e7f221ee), Compile 47632459320 (a2b3035b).
- Other worker sessions: phone-hands session_01E2FzvjtYivmWw3ZbBLSJ1Z; phone-memory session_01E2FzvjYjMQd3328LYKyHuN; his-life session_01E2Fzvk8BkyLnWCJFoiXy2B; phone-eval session_01E2Fzvizg34ZbHA3ZdTfpz1; true-word session_01E2FzvkS4o9W7CxQTCZtiU5; phone-turn session_01E2FzvmcdoyYya81pLgZKom; fable-review-app session_01E2FzvmxuDyyJCveLj9zQm7; fable-review-core session_01E2FzvjuG8cyK5fCG5LP27a.…
- Accessibility failures: Lab header 'Report' at 18.81:1 (F-ci-114) and 'Crisis Text Line' at 6.83:1 (D-416 class). Do not hide them without the user's decision.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-06: "Lead branch claude/epic-brown-wgr4lg: pushed at cc021874, local HEAD the same; lead session session_01E2Fzvjg9MPV57DYBrUApSA. Gate: check_all.sh logged to the scratchpad; read the exit= line from the log file, not through a pipe. A passing…" became "Lead branch claude/epic-brown-wgr4lg: pushed at d5755422, local HEAD the same; lead session session_01E2Fzvjg9MPV57DYBrUApSA. Gate: check_all.sh logged to the scratchpad; read the exit= line from the log file, not through a pipe. A passing…" (self-check, L41589, L41594, L41600: "git push -u origin claude/epic-brown-wgr4lg 2>&1 | tail -1")
- 2026-12-06: "[in progress] Lead Compile 47632459320 and IPA 47632461100 are running on the lead at a2b3035b (probe names testHomesSetupCardIsShortAtTheLargestSize, the easy-setup path tests, Onboarding fresh install and Device day; the Lab audit is lef…" became "[in progress] Lead Compile 47632459320 and IPA 47632461100 are queued or running on the lead at a2b3035b (probe names testHomesSetupCardIsShortAtTheLargestSize, the easy-setup path tests, Onboarding fresh install and Device day; the Lab au…" (self-check, L40464, L40549: "Easy-setup still owes: F1, the Show all item, the Watch's 'Ready' line (S4)")
- 2026-12-06: "[in progress] phone-turn: merged into the lead as db97d329 (round 9 widening backed out in 68a50949 per D-422; the lead pushed 051e78f7). Still to do: its round 12-1 fix (an epoch in forget(), a screen begun before Delete All keeps nothing…" became "state, next step: [in progress] phone-turn: merged into the lead as db97d329 (round 9 widening backed out in 68a50949 per D-422; the lead pushed 051e78f7). Its round 12-1 fix (an epoch in forget(), a screen begun before Delete All keeps no…" (self-check, L38312, L38529, L38530: "Lead pushed 051e78f7 with phone-turn in")
- 2026-12-06: "parity-guard: do the moved-clock and time-zone check (static list of real-clock reads; run_zones.sh over UTC, +14, -12 and America/Los_Angeles; LookTurnTests.swift:47 and :82-84 fail under Los Angeles). Run the backstop vectors after crisi…" became "state, next step: parity-guard: do the moved-clock and time-zone check (static list of real-clock reads; run_zones.sh over UTC, +14, -12 and America/Los_Angeles, to confirm 0 failures on the lead after the UTC fix to LookTurnTests). The ba…" (self-check, L37492, L37631, L37737, L38529: "Lead pushed 051e78f7 with phone-turn in")
- 2026-12-06: "user: the notes librarian has filed nothing since 14:26 UTC because weekly spend ($17.79) passed its $15 budget (L32066); raise the budget or run `context-librarian doctor`. Not changed from here (R-005)." was dropped (self-check, L36767, L37319: "Saved F-ci-112")
- 2026-12-05: "phone-eval: run C 47579050144 and the control run finish first, then held-out on the lead head (python and swift, seeds 1 and 2, phone gguf, D-407 scorer). Bar: within seed spread of the last lead numbers (swift 0.685/0.682). Phone-eval he…" became "phone-eval: run C 47579050144 has completed (success); its verdict is not yet read, and the control run finishes first, then held-out on the lead head (python and swift, seeds 1 and 2, phone gguf, D-407 scorer). Bar: within seed spread of …" (self-check, L36394: "completed success")
- 2026-12-05: "Review and merge the workers' next commits as they pass: fable-review-core round 3 (C-1, C-2, C-3 still open; FableRound3CrisisTests) and fable-review-app round 4; parity-guard (claude/v15-parity-guard, bcae90ae, session_01E2FzvjVJEdkiULW5…" became "Review and merge the workers' next commits as they pass: fable-review-core round 3 (C-2, C-4 and the learner half of C-3 closed; C-1 still waits on crisis-reach's commit; the C-3 note on Bridge verdicts slower than 2 s is not being asked f…" (self-check, L32713, L32720, L32627: "fable-review-core round 3 (C-1, C-2, C-3 still open; FableRound3CrisisTests)")
