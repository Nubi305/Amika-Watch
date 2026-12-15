---
title: State
type: state
through: "2026-12-12T23:57:12.383Z"
newest: 2026-12-15
---
# State

> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session ca86516d, 2026-12-12 20:50): Ok we are back
- **Last step**: The honesty worker reported in: on its own fresh set, 6 of 25 correct recall answers are replaced today on the shipped rules. I approved its fix plan and moved that fix into its current change, with pass bars set on a set written after the build. Nothing else changed. Batch 19's compile is still running, and I read it at 00:32 UTC.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-183 [as of 2026-12-12] user: install the hand-over IPA 49039414259 (on ccedc0ad, 183.5 MB of 200, artifact 16644129644, kept to 2027-01-11), then run Lab > On this phone > Device day > Run the 10 scripted turns > Copy report and paste it here; phone-only bars, first sound and battery numbers wait on it.
- [ ] T-243 [as of 2026-12-12] user: answer the open questions (developer account, flagged words, temporary audio, who it is for, crisis card region); Wave 2 (needs-you inbox, call-style ring, bigger-brain, call-her) waits on the answers.
- [ ] T-256 [as of 2026-12-12] user: yes or no to the narrow ignore rule for the unnamed 'Text clipped' report on the Pair screen (D-416). Until then nightly CI 49032989540's apple (dynamic) Pair test stays red and `main` stays 2,413 commits behind the lead (last moved 2026-12-04).
- [ ] T-255 [as of 2026-12-12] user: approve the llama.cpp runtime build in the true-word session, or say to move the measurement to phone-eval; the 'AI in an unread wording' number stays not measured until then.
- [ ] T-210 [as of 2026-12-07] user: allow edits to amika-brain/amika_brain/memory.py; phone-memory's remaining fixes wait on it (the auto-mode classifier refuses those edits until approved).
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-227 [as of 2026-12-12] user: yes or no to two more macOS CI runs to re-measure phone-mind's learn-call peak RSS (1.0504x against the 1.05x bar).

## Next
- [ ] T-244 [as of 2026-12-12] [in progress] Lead: Compile 49042390688 on 941d9720 (batch 19: crisis-flagged turn storage fixes, code 53dc38c9) is running. At the 2026-12-13 00:32 UTC check-in (trigger trig_018Tq4rNcTLCsSCLG1494xQA) read it with python3 .github/scripts/ci_summary.py --run 49042390688; if green and no lead IPA run is in progress, dispatch ipa.yml for a new hand-over build (corrected Settings sentence) and tell the user. Until it ends: [skip ci] pushes only.
- [ ] T-251 [as of 2026-12-12] memory-see (claude/v15-memory-see, cecaad6a): the lead approved ONE Compile on cecaad6a (REQUEST.md alone, no [skip ci], probe = the 5 MemoryUITests; Compile 49031857745 was red on testLearnedCardAccessibilityAudit). Also rerun the 20,000-fact property run on cecaad6a (the 3,000-fact run is the claim until then), then the blind round at fable-review-app (D-429).
- [ ] T-248 [as of 2026-12-12] phone-meaning: crisis-reach merges a3b46b60 into its own branch and adds the hook commit; phone-meaning cherry-picks that one commit. Owed: round 2 items 1-3, the nudge table at 95% / 98%, and the second writer's five-class set.
- [ ] T-253 [as of 2026-12-12] speaks-first: round 5 = 0cc09875 (lead gate green, Swift 2941 in 542) waits in phone-eval's queue for its four-column rerun (lead 53dc38c9 | round 4 d5b5e666 | round 5 0cc09875, and the same on 18 new states). No new patterns or code until it is back (also F-speaks-first-05)
- [ ] T-184 [as of 2026-12-05] Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-254 [as of 2026-12-12] parity-guard (session_01E2FzvjVJEdkiULW5uNefQ9, 42140b19): the veto end-to-end run on 80 + 20 blind indirect tells at phone-eval comes first; then H day-care fresh judge (ordinary cut 65 of 960 down to 3; check 'You're making tea.' comes back), then F-1 / F-3 / F-4 / F-2, D-455, B. Veto A is not merged.
- [ ] T-185 [as of 2026-12-05] If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine
- [ ] T-249 [as of 2026-12-12] true-word (session_01E2FzvkS4o9W7CxQTCZtiU5): class #20 (a value told and asked back; 1 of 20 true answers lost to deed care's 'can't see prices' line) under a plan the lead approved (the held flag from recall_care's gate; values stand only by values_given; owner first, deed care after as mark). Class d (weather advice, cut 7 of 18) needs three kinds from the worker first; class c is trace…
- [ ] T-250 [as of 2026-12-12] his-life (session_01E2Fzvk8BkyLnWCJFoiXy2B): round 54 in this order: derived right values first (9 of 20 cut today), D-438's 'why' exclusion out, then claim parts. Bars: honest ≤ 1 of 30, true ≤ 1 of 30, right values ≤ 2 of 20, musings and rhetorical ≤ 1 of 30 each, ordinary no more than today. One sha, then its blind round at the reviewer.
- [ ] T-252 [as of 2026-12-12] / T-057 ways-in (session_01E2FzvmDw5K7yWZJGbUd396) and phone-turn (session_01E2FzvmcdoyYya81pLgZKom): ways-in 54c (779ffad1) = gate, [skip ci] head, ONE Compile; link tests go through XCUIApplication.open with the pid asserted changed. phone-turn: b5bc7485 + 58ae4209 + its sha 2 (two interleaving fixes) = one reviewer read, then one Compile (Delete All wait), then merge (also T-257)

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-233 Phone-ship: TestFlight readiness check without an account (Apple upload rules offline on the unsigned .ipa, privacy manifest, purpose strings, a no-secrets archive job, entitlements, the QUICKSTART checklist, whether a free install's data carries over). Report one line per rule: passed, fixed (commit), or not checkable without an account.
- [ ] T-218 [in progress] phone-amika b20ed0ca: probe 47637934285 had one red, CrisisUITests.swift:29 on 'Crisis Text Line' at 6.83:1 (D-416 class; stays red until the user decides). Batch 5 takes it with easy-setup 09379da (probe 47639774196 green) and phone-ship's export-compliance commit (ITSAppUsesNonExemptEncryption, sha pending) (also T-223, T-227, D-364)
- [ ] T-150 [as of 2026-12-12] [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 [as of 2026-12-12] Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-257 [as of 2026-12-12] needs-you (session_01EFzvjmamfAuNMEkTB8sGx is wrong; use session_01E2FzvjmamfAuNMEkTB8sGx, d847b49f): round 1 read (pure part; didNotKnow lists 37 of 40 right, wrong 1 of 60, crisis 0 of 10). Round 2 approved: an item clears only when held AND a value of the asked slot (4 of 10 cleared, 9 to 10 near ones kept); the 4 of 10 goes in docs/NEEDS_YOU.md as a known limit; reviewer reads before merge;…
- [ ] T-232 [as of 2026-12-07] his-life: merge lead b64a34ed into 6f08b780 (conflicts in amika-brain/amika_brain/brain.py, AmikaCore/Sources/AmikaCore/BrainTurn.swift, AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json: keep both rules, true-word's `taken` list as on the lead, vectors re-recorded by the recorders, never hand-edited). Gate, one sha; fable-review-app runs a short confirm (counts on the 296 and the…
- [ ] T-246 [as of 2026-12-07] watch-real: 1e9001d9 merged (card on a reply still arriving, Round 40). Its Compile 47742045645 is queued; wait for green, then wire `.heardNothing` after talk-flow is on the lead.
- [ ] T-217 [as of 2026-12-07] easy-setup: 89b49d0f is RED (Compile 47766809809 apple job; EasySetupUITests.swift:110:48 'sending names risks causing data races'). Sent back to fix the test; then gate, ONE Compile, sha + run id to the lead. Not merged until green.
- [ ] T-237 [as of 2026-12-07] true-word: sha cb249b52 (2h-1 and 2h-3) awaits fable-review-core whole-turn re-run and phone-eval replay, plus its own Compile. Then merge.
- [ ] T-239 [as of 2026-12-06] easy-setup (session_01E2FzvkqaQo4uBidjunqWEh, head a5002081): Compile 47668832631 on a5002081 is running. Its earlier Compile 47664631463 on edf07d2a failed. Merge only on green; the largest-size audit and the Dark mode 'OK' 6.18:1 result are read from it.
- [ ] T-211 [as of 2026-12-06] user: type yes in the 'Amika v1.5 (Opus): her-warmth' session so its push goes through; her character fixes wait on this (also D-405).

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-12._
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
- [in progress] #44 Lead: pushed at c3a919f7 (batch 19 = 53dc38c9, gate green); Compile 49042390688 running → then a new IPA; main blocked on D-416 (user)
- [in progress] #46 Installable build: hand-over = IPA 49039414259 (batch 18): 183.5 MB of 200, artifact 16644129644; next build after batch 19's Compile; waiting on the user's install + Watch check
- [in progress] #47 Easy install: free line + QUICKSTART ready; build 47632461100 has the guided setup (8 taps to her first reply, 10 to Home). Recommended TestFlight to the user (asked: buy the account now?); phone-ship writes docs/TESTFLIGHT_DAY.md (every click, no Mac) and the new-bundle-prefix rule
- [in progress] #50 his-life: round 53 MERGED (53dc38c9; merged tree true kept 17 of 20, no count worse). Round 54: derived right values first (9 of 20 cut today), "why" exclusion out, then claim parts; fifth stranger's set reports
- [in progress] #51 TestFlight readiness: on the lead at e7bc8d97: docs/TESTFLIGHT_DAY.md (12 steps, iPhone alone, key text from Files marked not measured), asc_check before the archive, new bundle prefix rule, export compliance as Apple states it, Keep her memory paragraph ready and off. Needs the account: signing, app record, upload (not measured). User's answer on buying the account still open
- [in progress] #52 Crisis: round 8 (r8-dual) is the shipped screen. Round 9 CLOSED: g9a/g9b lost crisis closers after a short clear turn (95 → 93 of 100); g9c/g9d kept every catch but ordinary false cards on T4 went 8 → 7 of 60 (bar 6) and the short reading gained a card → not shipped. crisis-reach idle; it reads phone-meaning's hook into the crisis screen before that merges. Blind today: stop phrases flagged 5 of 40, crisis flagged 20 of 20
- [in progress] #53 Memory rounds (parity-guard 42140b19): BLIND ROUND BACK, not merged. A veto: not-theirs filed 31 → 11 of 45 (made-up 13 → 1, guesses 9 → 1, someone else's 9 | 9 of 10) but right proposals lost 3 → 25 of 60 on WRITTEN proposals (paraphrase 11 of 14); parity-guard's real-model run lost 2 of 366 → deciding judge = phone-eval end to end on 80 + 20 blind indirect tells (bars: not-theirs filed halved, gold lost to the veto ≤ 5% of proposed). B: 0 of 40 rows change; take-backs still filed 10 of 20, lookalike likes dropped 6 of 20 on both trees → from parts. F: settled told 6 → 19 of 30 (bar 24), not told 2 → 3 of 30 (someone else's same-named thing settles theirs 3 of 3 = MUST F-1); moved thing = two threads (F-3); bare "My X is on D" opens no thread 7 of 60 on both trees (F-4, lead bug). Swift = Python 0 of 205. Queue at parity-guard: H day-care fresh judge (ordinary cut 65 → 3 of 960; projections 522 → 458 of 640, tuned) → F-1/F-3/F-4/F-2 → D-455 → B
- [in progress] #54 true-word: fef0cb93 NOT merged (D-457: two-kind backstop instead); #20 value told and asked back (gate 29 of 30 on a stranger's set; reviewer saw the class on the lead, 1 of 20) + round 54 → blind round at fable-review-core; model-on-fresh-asks run blocked (user)
- [in progress] #55 Scheduled CI reds: Intel setup-mac fixed and proven (49034374314); remaining red = Pair screen at XXXL (D-416, waits for the user)
- [in progress] #57 Companion-next: phone-turn sha 2 (two interleaving fixes) → one reviewer read → one Compile; ways-in 54c (links through the system, pid check); speaks-first round 5 at phone-eval; memory-see cecaad6a Compile → blind round; needs-you round 2
- [in progress] #59 Recall by meaning on the phone (phone-meaning worker)
- [in progress] #60 Batch 19: what a crisis-flagged message leaves behind (fix the false texts, the Mac's learning, the journal quote) + his-life c9ca7f18
- [done] #49 Lead pushed f8990618 (phone-memory, phone-hands, 600 s test waits; check_all 0, 1971); Swift coverage 47603709304 and amika-brain 47603711189 green
- [done] #56 Gap check done: docs/COMPANION_NEXT.md (15 agents; take / skip list; ten real problems; gateway docs and field report not verified, hosts unreachable); D-439, F-watch-01
- [done] #58 phone-hands round 30b MERGED and pushed at 0b2b93a6 (a675cfca; Compile 47734033552 green; all merge bars met on 227 lines; "12 on friday night" asks back; "night" is a time word on both sides)
- … 32 done earlier

## Files
- `memory/findings/his-life.md`: F-his-life-10 line updated to 'true kept on the merged tree: 17 of 20' (reviewer rerun on 53dc38c9); committed c3a919f7.
- `memory/findings/crisis.md`: F-crisis-34 saved (what a crisis-flagged message leaves behind, read from the code, nothing run on a device); committed 1a527144.
- `memory/findings/ci.md` and `memory/findings/memory.md`: F-ci-132 and F-memory-18 saved; committed 1a527144.
- `docs/compile/REQUEST.md`: batch 19 Compile request line appended and pushed alone in 941d9720 to start Compile 49042390688.
- `amika-brain/amika_brain/brain.py` and `amika-brain/tests/test_brain_protocol.py`: `_archive` no longer learns from a crisis-flagged turn (0d0b77dc); new test test_a_flagged_turn_is_kept_and_teaches_her_nothing.
- `bridge/journal.py` and `tests/test_journal.py`: nightly Our Story counts a flagged line and never quotes it (`_quotable`); test added, suite 203 passed.
- `AmikaPhone/Views/SettingsGroupViews.swift`: Crisis support footer now 'She learns nothing from that message.' (old 'Nothing about it is saved.' was false).
- `PRIVACY.md` and `docs/CRISIS.md`: crisis paragraph and Privacy section corrected (the card is built; the iPhone's kept-reply file is the one place a card is on disk until the Watch confirms).
- `docs/STORY.md` and `docs/KNOWN_ISSUES.md`: a flagged line is counted and never quoted; flagged-message storage and the phrase-flag limit recorded.
- `docs/drafts/PRIVACY_phone_first.md`: draft note on the Settings sentence updated (draft, not in force).

## Done (recent)
- [x] [as of 2026-12-12] Batch 19 pushed at 53dc38c9 (crisis-flagged storage fixes 0d0b77dc + his-life c9ca7f18); gate full65 ALL PASSED, Swift 2857 in 518.
- [x] [as of 2026-12-12] Batch 19 Compile requested at 941d9720 (L54353); running as 49042390688.
- [x] [as of 2026-12-12] Lead notes pushed at 1a527144 and c3a919f7 ([skip ci]).
- [x] [as of 2026-12-12] Rulings sent to nine workers: phone-turn, ways-in, memory-see, crisis-reach, speaks-first, phone-eval, his-life, fable-review-app, true-word (L54384-L54412, L54531, L54573).
- [x] [as of 2026-12-12] Status message to the user sent (L54512): new IPA 49039414259 ready, batch 19 pushed, four decisions asked.
- [x] [as of 2026-12-12] Check-in scheduled for 2026-12-13 00:32 UTC (trig_018Tq4rNcTLCsSCLG1494xQA).
- [x] [as of 2026-12-12] batch 18: Compile 49034358153 GREEN on 9ca1e979 (apple incl. the three Easy setup UI tests, Watch device build, core-mac); setup-mac on Intel run 49034374314 GREEN, first.log 'Bridge ok answers on this Mac, port 8000' (wait fix proven, F-ci-131).
- [x] [as of 2026-12-12] IPA 49039414259 on ccedc0ad finished: 183.4 MB (183430169 bytes), artifact 16644129644 kept to 2027-01-11; App Store offline checks as before; upload not measured.

## Open questions
- [as of 2026-12-12] User: buy the Apple Developer account ($99/year) for TestFlight? Recommended yes (asked 2026-12-12).
- [as of 2026-12-12] User: a crisis-flagged message's words are kept like any message (chat, memory export, recall); remove them when the conversation ends, or keep them? Recommended: remove at conversation end.
- [as of 2026-12-12] User: may a temporary audio file exist for one turn if the real Watch mic proves silent? (2026-12-07)
- [as of 2026-12-12] User: who is this for (only you, friends by TestFlight, or the App Store)? Wave 2 depends on it. (2026-12-07)
- [as of 2026-12-12] User: keep the crisis card's region default (device region when listed, else international helplines plus local emergency number, D-441) or go back to United States? (2026-12-07)

## Key context
- [as of 2026-12-12] Lead branch claude/epic-brown-wgr4lg: head c3a919f7 (notes), batch 19 code 53dc38c9, Compile request 941d9720. Nightly CI 49032989540 on 177c8231 was in progress at 22:29 UTC; its apple (dynamic) job failed on the Pair screen at XXXL ('Text clipped', D-416 class).
- [as of 2026-12-12] Hand-over IPA 49039414259 on ccedc0ad: 183.5 MB of 200; artifact 16644129644, kept to 2027-01-11. Its Settings footer still says 'Nothing about it is saved.'; the next build carries 'She learns nothing from that message.' App Store upload not measured.
- [as of 2026-12-12] Push rule (R-010, D-412): do not push while a macOS run is in progress; a push carrying code and no [skip ci] starts the full CI (about 1 h per Apple job, F-ci-129). Push code with [skip ci] first, then docs/compile/REQUEST.md alone to start the Compile.
- [as of 2026-12-12] Crisis facts: the Mac brain.py `_archive` learned from flagged turns (brain.py:221-224) before 0d0b77dc; reply-kept.json persists `care` until the Watch confirms (ReplyParts.swift:272-274).
- [as of 2026-12-12] Crisis link UI tests: the earlier 'card closes the sheet' failures came from the test tool relaunching the app, not a crash. Decision: one test through XCUIApplication.open with pid asserted changed (D-429: blind read before merge).
- [as of 2026-12-12] Still open, not repeated above (keep until finished or called off): T-211 user types yes in the 'Amika v1.5 (Opus): her-warmth' session (also D-405); T-030 Lead: whether an Intel Mac sets TALK_TIMEOUT_S=20; T-063 Lead: merge claude/v15-mac-brain and renumber amika-brain's decision saved as D-023; T-032 Lead: review claude/v15-phone-brain at 3d74b75; T-026 user: run `python -m amika_brain…
- [as of 2026-12-12] Session ids: lead session_01E2Fzvjg9MPV57DYBrUApSA; phone-meaning session_01E2Fzvnx6se22P9Wc8nALbn; crisis-reach session_01E2FzvkFbWcPMVeTej6HUA2; memory-see session_01E2FzvjnDiT5iHmFhwqyzLV; speaks-first session_01E2FzvnKTyjc2yd1yFYu33z; phone-eval session_01E2Fzvizg34ZbHA3ZdTfpz1; his-life session_01E2Fzvk8BkyLnWCJFoiXy2B; fable-review-app session_01E2FzvmxuDyyJCveLj9zQm7; phone-ship…
- [as of 2026-12-12] Lead branch claude/epic-brown-wgr4lg, head 53dc38c9 pushed 2026-12-12 at 23:47 UTC (batch 19 = 0d0b77dc crisis-storage fixes + his-life merge + notes). Batch 18 code 129402db. Gate: `bash .github/scripts/check_all.sh` to a scratchpad log; read the exit= line from the file, not through a pipe (F-tools-16).
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)

## Changed by the checks
- 2026-12-07: "companion-next wave 1: watch-real's Round 34 review came back on b5d31518 with three MUSTs; its Compile 47717584130 ended red only at the KeepMemory probe (cold simulator, not its code). Its fix 235bc5e8 is merged on the lead (b64a34ed); t…" was dropped (self-check, L49130: "watch-real's round 37 sha is 793cd494")
- 2026-12-07: "phone-hands round 30b: 2a136b5f reviewer Round 37-C met every bar on the same 227 lines, but its Compile 47726355181 failed on its own glue error (`brain` out of scope in undoHands). Fix, merge the lead b64a34ed, ONE sha and one Compile; t…" was dropped (self-check, L49300: "phone-hands round 30b MERGED and pushed at 0b2b93a6 (a675cfca; Compile 47734033552 green; all merge bars met on 227 lines")
- 2026-12-07: "Compile dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/compile.yml/dispatches -f ref=<branch> (unverified). Compile 47723152077 on 886ddee8 green on both jobs; a Compile on f2bd43ef was dispatched and is not yet read." became "state, key context: Compile dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/compile.yml/dispatches -f ref=<branch> (unverified). Compile 47723152077 on 886ddee8 green on both jobs; Compile 47730095332 on f2bd43ef green…" (self-check, L49000: "Lead Compile 47730095332 on f2bd43ef = SUCCESS (core-mac + apple)")
- 2026-12-07: "state, next step: companion-next wave 1: watch-real frozen at b5d31518 (own gate ALL PASSED, Swift 2470 tests in 449 suites); Compile 47717584130 running; fable-review-app is reviewing its 44 scripted drops; merge after the lead is green a…" became "companion-next wave 1: watch-real's Round 34 review came back on b5d31518 with three MUSTs; its Compile 47717584130 ended red only at the KeepMemory probe (cold simulator, not its code). Its fix 235bc5e8 is merged on the lead (b64a34ed); t…" (self-check, L47966, L48314, L48751: "Round 34 is back from fable-review-app on b5d31518")
- 2026-12-06: "watch-real: frozen at b5d31518 (own gate ALL PASSED, Swift 2470 tests in 449 suites). Compile 47717584130 queued; fable-review-app is reviewing its 44 scripted drops. Merge after the lead is green and the review is in." became "state, next step: watch-real: frozen at b5d31518 (own gate ALL PASSED, Swift 2470 tests in 449 suites). Compile 47717584130 running; fable-review-app is reviewing its 44 scripted drops. Merge after the lead is green and the review is in." (self-check, L47868: "Compile 47717584130 running")
- 2026-12-06: "companion-next wave 1: watch-real frozen at b5d31518 (own gate ALL PASSED, Swift 2470 tests in 449 suites; Compile 47717584130 queued); fable-review-app is reviewing its 44 scripted drops; merge after the lead is green and the review is in." became "state, next step: companion-next wave 1: watch-real frozen at b5d31518 (own gate ALL PASSED, Swift 2470 tests in 449 suites); Compile 47717584130 running; fable-review-app is reviewing its 44 scripted drops; merge after the lead is green a…" (self-check, L47868: "Compile 47717584130 running")
