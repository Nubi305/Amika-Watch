---
title: State
type: state
through: "2026-12-07T07:12:40.338Z"
newest: 2026-12-15
---
# State

> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session ca86516d, 2026-12-06 20:29): @"/root/.claude/uploads/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/44328d59-Amika_x5f_Watch_x5f_Gap_x5f_Check.md" be unreasonably ambitious use as many agents as you need. Nothing is off limits let's make this an amazing companion nothing off limits build steal anything we need and see what we might need to take from Hermes agent and this has to be production grade a real project a real product don't hold back be creative unreasonably ambitious ask me anything do do you know the goal
- **Last step**: Several fixes arrived at once, including the final Delete All fix (now building on the Mac). Sending it to review and scoring the new "stop" phrases on my held-back test set. (then ran mcp__claude-code-remote__send_message, Bash, TaskUpdate)

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-183 [as of 2026-12-07] user: install the newest checked build (IPA 47736813509 on d1d0f8ab, 177.6 MB, or the older IPA 47690350070 on 1302cd52) and run Lab > On this phone > Device day > Run the 10 scripted turns > Copy report, then paste it here. Phone-only bars, first sound and battery numbers wait on it.
- [ ] T-243 [as of 2026-12-07] user: answer the open questions below. Wave 2 (needs-you inbox, call-style ring, bigger-brain, call-her) waits on the answers.
- [ ] T-227 [as of 2026-12-07] user: say yes or no to two more macOS CI runs for phone-mind's learn-call memory (peak RSS 1.0504x against the 1.05x bar).
- [ ] T-210 [as of 2026-12-07] user: allow edits to amika-brain/amika_brain/memory.py; phone-memory's remaining fixes wait on it.
- [ ] T-211 [as of 2026-12-06] user: type yes in the 'Amika v1.5 (Opus): her-warmth' session so its push goes through; her character fixes wait on this (also D-405).
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.

## Next
- [ ] T-244 [as of 2026-12-07] [in progress] Lead: pushed 787b986f (ecdd9b8c + notes; gate full58 exit 0: Swift 2785 in 503, amika-brain 2051, Bridge 3702, scripts 575; Compile 47764085693 on ecdd9b8c GREEN). Local lead is 787b986f. Hand-over IPA waits only on phone-turn's round 48 fix sha 63db1f8b.
- [ ] T-245 [as of 2026-12-07] phone-turn: 63db1f8b (round 48 fixes: 48-1 and 48-2 MUST, Delete All notice, gone guard after the stop-phrase await) is with fable-review-app for a read; its Compile 47768029354 is running. Merge on green Compile and clear read, then gate, push, ONE Compile + hand-over IPA.
- [ ] T-226 [as of 2026-12-07] parity-guard: a0a5daf0 (round 21 + title fix f46fadca + 38f04454) is ruled to merge as an exception to the lead's bar; Compile 47767070468 running. Merge on green Compile, then the 3-count table (learn call then rule) for the next round.
- [ ] T-217 [as of 2026-12-07] easy-setup: 89b49d0f is RED (Compile 47766809809 apple job; EasySetupUITests.swift:110:48 'sending names risks causing data races'). Sent back to fix the test; then gate, ONE Compile, sha + run id to the lead. Not merged until green.
- [ ] T-184 [as of 2026-12-05] Read learn-cost run 47537903977's `stoplat` lines (gh api jobs logs)
- [ ] T-241 [as of 2026-12-07] talk-flow: 85a5282c (round 3 stop lists) on the lead; release test build running in scratch worktree (tf3_build.log, ends with build_exit=); Compile 47768074788. Lead scores its blind set; merge on blind result + green Compile (also D-429)
- [ ] T-185 [as of 2026-12-05] If today_later_ms > 300: propose BrainLearnMind.stop() -> governor.stop() (abort callback), plus a targeted stop in phone-mind's governor to avoid the stale abort flag race; ask the lead before touching MindGovernor/MindLlamaEngine
- [ ] T-237 [as of 2026-12-07] true-word: sha cb249b52 (2h-1 and 2h-3) awaits fable-review-core whole-turn re-run and phone-eval replay, plus its own Compile. Then merge.
- [ ] T-240 [as of 2026-12-07] watch-real: c28ae11e (Watch half of 38-9) is with fable-review-app; lead asked why it did not dispatch its own Compile (if its session refused, the lead does not dispatch for it). Merge after read and Compile (also T-236)

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-233 Phone-ship: TestFlight readiness check without an account (Apple upload rules offline on the unsigned .ipa, privacy manifest, purpose strings, a no-secrets archive job, entitlements, the QUICKSTART checklist, whether a free install's data carries over). Report one line per rule: passed, fixed (commit), or not checkable without an account.
- [ ] T-218 [in progress] phone-amika b20ed0ca: probe 47637934285 had one red, CrisisUITests.swift:29 on 'Crisis Text Line' at 6.83:1 (D-416 class; stays red until the user decides). Batch 5 takes it with easy-setup 09379da (probe 47639774196 green) and phone-ship's export-compliance commit (ITSAppUsesNonExemptEncryption, sha pending) (also T-223, T-227, D-364)
- [ ] T-150 [as of 2026-12-07] [in progress] Phone-turn round 4 on claude/v15-phone-turn: commit a619b31 is local and not pushed. `check_all.sh` runs in background task bn6yehew5 (output /tmp/claude-0/-home-user-Amika-Watch/722d2df1-1fb0-5b2c-9325-9a9db24d9e93/tasks/bn6yehew5.output; log /tmp/claude-0/s/382474846744/scratchpad/check_all.log ends with an exit= line). Do not start a second copy. When exit=0: push the code, push a compile-only change to `docs/compile/REQUEST.md` to start compile.yml, read its run id, then report the commits, run ids and the unmeasured items to the lead (lead's round 4 asks: off-main…
- [ ] T-147 [as of 2026-12-07] Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-232 [as of 2026-12-07] his-life: merge lead b64a34ed into 6f08b780 (conflicts in amika-brain/amika_brain/brain.py, AmikaCore/Sources/AmikaCore/BrainTurn.swift, AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json: keep both rules, true-word's `taken` list as on the lead, vectors re-recorded by the recorders, never hand-edited). Gate, one sha; fable-review-app runs a short confirm (counts on the 296 and the…
- [ ] T-246 [as of 2026-12-07] watch-real: 1e9001d9 merged (card on a reply still arriving, Round 40). Its Compile 47742045645 is queued; wait for green, then wire `.heardNothing` after talk-flow is on the lead.
- [ ] T-229 [as of 2026-12-07] crisis-reach: round 8 (17b3fed8) merged into lead as d06f1c87 and passed my blind run (F-crisis-31). Round 9 may start under D-448 (missed crisis after a short clear turn first; 9-12 word band; at most three writers; phone file at or under +1 MiB); plan first, no training until the lead says go.
- [ ] T-239 [as of 2026-12-06] easy-setup (session_01E2FzvkqaQo4uBidjunqWEh, head a5002081): Compile 47668832631 on a5002081 is running. Its earlier Compile 47664631463 on edf07d2a failed. Merge only on green; the largest-size audit and the Dark mode 'OK' 6.18:1 result are read from it.

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-07._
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
- [in progress] #44 Lead: PUSHED at 787b986f (ecdd9b8c + notes): talk-flow, his-life, seam fix e4c27094, phone-turn 1e2eabf8; gate full58 exit 0 (Swift 2785 in 503); lead Compile 47764085693 GREEN (builds, core-mac, probe WaysIn / GivenNames / EasySetup). Next batch for the hand-over build: phone-turn 63db1f8b (round 48 fixes; Compile 47768029354; reviewer reading), parity-guard a0a5daf0 (round 21 + title fix; Compile 47767070468), talk-flow 85a5282c (round 3 lists; my blind run; Compile 47768074788), ways-in 61e9d73a (reviewer), watch-real c28ae11e (reviewer; Compile open), easy-setup 89b49d0f (Compile RED on its UI test, sent back) → gate full59 → push → ONE Compile + ipa.yml
- [in progress] #46 Installable build: NEWEST GREEN = IPA 47736813509 on d1d0f8ab: 177.6 MB of 200 (artifact 16025012464, kept to 2027-01-06); iPhone 205.9 MB installed, Watch 33.3 MB; notices + Watch licence inside. Has the Watch audio-session fix, routed crisis screen, deed rule, ways in (Siri/Shortcuts), stop phrases, Licenses. NOT the hand-over build: missing 36-1 (Delete All during the screen), 37-1/40-1 (crisis card while a Watch reply arrives), 38-1 (backstop before the queue), 39-1 (queued words across Delete All), phone-hands 30b. Waiting on the user's install + Device day report
- [in progress] #47 Easy install: free line + QUICKSTART ready; build 47632461100 has the guided setup (8 taps to her first reply, 10 to Home). Recommended TestFlight to the user (asked: buy the account now?); phone-ship writes docs/TESTFLIGHT_DAY.md (every click, no Mac) and the new-bundle-prefix rule
- [in progress] #50 his-life: b5d56b6 MERGED locally (02ab15a3; conflict with true-word resolved: recall trim/cut first, then her own sentences kept, then deed care; amika-brain 2051 passed). Round 47 passed (323 rows). No own Compile (its session may not dispatch): covered by the lead's Compile. Next sha, one for all: (1) closed claim shapes on unheld turns, traps first; (2a) held-turn trim only on the answer sentence and claims about him; (2b) folded in: the gate opens where it should (14 of 40 natural rows are asks about his life), the cost is the trim on honest or chatty replies
- [in progress] #51 TestFlight readiness: on the lead at e7bc8d97: docs/TESTFLIGHT_DAY.md (12 steps, iPhone alone, key text from Files marked not measured), asc_check before the archive, new bundle prefix rule, export compliance as Apple states it, Keep her memory paragraph ready and off. Needs the account: signing, app record, upload (not measured). User's answer on buying the account still open
- [in progress] #52 Crisis: round 8 ON THE PUSHED LEAD 4872b66b (F-crisis-31: 255 lines + 360 closer lines Swift = Python 0 differ, no count worse; stops carded alone 19 → 5 of 40). With it in front, spoken stop phrases end her talk 32 of 40 (was 20; bar 36), ordinary 0 of 60, crisis 0 of 20 taken (F-talk-04). Round 9 running under D-448 (missed crisis after a short clear turn first; 9 to 12 word band; 3 writers; file ≤ 78,315,264 B)
- [in progress] #53 Keep her memory + memory rounds: parity-guard round 21 fix 4d019cb8 (Compile 47757516792 green): fresh set 5: real likes 40 of 40, another's like onto them 0 of 13 (lead 3), traps 3 of 10 (lead 9), but own likes outside the simple frame vetoed 9 of 22 (lead 0; bar 3) → not merged. The rule is a veto on the learn call's own answer, so parity-guard now measures the real loss with the shipped model (learn call then rule, lead against 4d019cb8, 30 likes + 15 traps of its own); that table decides. Title fix (47-1) f46fadca owed
- [in progress] #54 true-word / deed rule: cb249b52 (2h-1 + 2h-3) ON THE PUSHED LEAD 6ee0de4f. Next for true-word, in order: salary tail form; deed claims on asked, canon and story turns + the reviewer's unknown deed class (F-deed-09); the told-price class (DeedTurn given:). It starts on the next pushed lead sha
- [in progress] #55 Scheduled CI reds: (1) bridge tiny.json → fixed (6ac450d4); (2) phone-memory recall p95 on a slow runner → best-of-three at phone-memory; (3) apple dynamic: two Pair-screen tests → easy-setup (-56 contrast audit gets a measured-contrast replacement if it never completes); (4) macOS swift test stall → FIXED and proven: Compile 47688476720 core-mac on 3332b4a0 ran 2341 tests in 430 suites in 159 s, SWIFT-TEST-END exit 0 (F-ci-123; OffPool rule + lint). phone-mind still restates sixteen 0.05 s bounds
- [in progress] #57 Companion-next wave 1: MERGED on the lead: watch-real, ways-in, easy-setup, talk-flow, phone-turn 1e2eabf8 (local). phone-turn: round 48 fix sha owed (48-1 card kept through the wipe; 48-2 no Watch line met with silence; 48-3 stale notice). speaks-first: ab7ee56f FAILED rerun (made-up 8 of 30; left-alone rings; nothing-fair 6 of 15) → round 3 plan approved: code picks the opener, fixed tone-neutral forms, no model text. memory-see: 9767df02 FAILED fresh stores (Forget leaves the value 15 of 30; Fix 13 of 20) → round 3 plan approved: canonical forms + two-heading sheet (says it / might say it), lexical near score, no model. ways-in next: 42-3 + 43-3 + 43-4 on the pushed lead
- [done] #49 Lead pushed f8990618 (phone-memory, phone-hands, 600 s test waits; check_all 0, 1971); Swift coverage 47603709304 and amika-brain 47603711189 green
- [done] #56 Gap check done: docs/COMPANION_NEXT.md (15 agents; take / skip list; ten real problems; gateway docs and field report not verified, hosts unreachable); D-439, F-watch-01
- [done] #58 phone-hands round 30b MERGED and pushed at 0b2b93a6 (a675cfca; Compile 47734033552 green; all merge bars met on 227 lines; "12 on friday night" asks back; "night" is a time word on both sides)
- … 32 done earlier

## Files
- docs/KNOWN_ISSUES.md: merge conflict resolved (both sides kept) during the ways-in merge.
- docs/compile/REQUEST.md: probe line now names WaysIn, GivenNames and EasySetup default path tests (lead Compile 47764085693 on ecdd9b8c).
- AmikaCore/Tests/AmikaCoreTests/WatchRealLinkTests.swift and WatchRealSourceTests.swift: fixed call sites for talk-flow's StopEnding.watchMessage(_:id:sessionId:timestamp:) signature; the whole-text copy now carries stopPhrase (commit e4c27094).
- memory/findings/*.md and memory/.records.jsonl: saved round notes (F-watch-07 seam compile error, F-door-07 round 46, F-his-life-04) and notes commit 787b986f.

## Done (recent)
- [x] T-247 [as of 2026-12-07] His-life sha b5d56b6 (deed care on tier 2 turns, on lead 6b557e28) passed the reviewer's short pass (L50025) and was merged into the lead as 02ab15a3 (L50100); the 'reviewer short pass, then merge' step is done. (L50100, L49901, L50026)
- [x] [as of 2026-12-07] Lead pushed 787b986f (ecdd9b8c + notes); gate full58 exit 0.
- [x] [as of 2026-12-07] Merged into lead: true-word cb249b52 (3f413252), easy-setup 3a20670c (6ee0de4f), talk-flow bfbd0556 (d0489d73), his-life b5d56b6 (02ab15a3), phone-turn 1e2eabf8 (ecdd9b8c).
- [x] [as of 2026-12-07] Seam compile error fixed (e4c27094) after gate full56 failed on WatchRealLinkTests.swift:341 'missing argument for parameter #1'.
- [x] [as of 2026-12-07] Lead Compile 47764085693 on ecdd9b8c: core-mac and apple green (builds, probe WaysIn, GivenNames, EasySetup).
- [x] [as of 2026-12-07] phone-turn 1e2eabf8 read round 48 (fable-review-app): 46-1, 46-2, 46-3 fixed; 48-1 and 48-2 MUST remain for 63db1f8b.
- [x] [as of 2026-12-07] Lead pushed at 6b557e28 (parity-guard 96e26cbd merged; gate exit 0: Swift 2664, amika-brain 1554, Bridge 3697, scripts 575).
- [x] [as of 2026-12-07] Lead pushed at 4872b66b with crisis round 8 (d06f1c87, 17b3fed8) and stop-phrase notes; gate full53 exit 0 (Swift 2669 in 484).
- [x] [as of 2026-12-07] Phone-hands round 30b merged at 0b2b93a6 (a675cfca).

## Open questions
- [as of 2026-12-07] User: buy the Apple Developer account ($99/year)? Recommended yes for TestFlight.
- [as of 2026-12-07] User: words from a crisis-flagged message are kept by the code while Settings says nothing is saved; recommend not keeping them after the conversation.
- [as of 2026-12-07] User: may a temporary audio file exist for one turn if the real Watch mic proves silent?
- [as of 2026-12-07] User: who is this for (only you, friends by TestFlight, or the App Store)? Wave 2 depends on it.
- [as of 2026-12-07] User: keep the crisis card's region default (device region when listed, else international helplines plus local emergency number, D-441) or go back to United States? D-443 first-word-after-flag default can be overruled.
- [as of 2026-12-07] User: may two more macOS CI runs re-measure phone-mind's learn-call memory (1.0504x against 1.05x)?

## Key context
- [as of 2026-12-07] Lead branch claude/epic-brown-wgr4lg, pushed at 787b986f. Gate: `bash .github/scripts/check_all.sh` output to the scratchpad log; read the `exit=` line from the file, not through a pipe (F-tools-16).
- [as of 2026-12-07] Compile dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/compile.yml/dispatches -f ref=<branch>. One Compile on the sha that gets merged.
- [as of 2026-12-07] Merge rule: a branch merges only when no worse than the lead on every count and its Compile is green. Trial-merge with git merge-tree first. A worker does not get the lead's dispatch if its session refused the dispatch; that approval is the user's to give in its own session (also F-ci-124)
- [as of 2026-12-07] Intermediate pushes carry [skip ci] (R-011). Do not push while a macOS run is in progress (R-010); check with gh api runs before pushing.
- [as of 2026-12-07] Hand-over IPA 47736813509 on d1d0f8ab (177.6 MB of 200; iPhone 205.9 MB installed; Watch 33.3 MB) is the newest green build; it is not the hand-over build, which needs phone-turn 63db1f8b merged.
- [as of 2026-12-07] Scratchpad: /tmp/claude-0/-home-user/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/scratchpad (gate logs full55/full56/full58.log; worktrees wt-pt, wt-crisis6).
- [as of 2026-12-07] Crisis round 8 is on the pushed lead; round 9 under D-448 (missed crisis after a short clear turn first; 9 to 12 word band; at most 3 writers; phone file at or under +1 MiB); plan first, no training until the lead says go.
- [as of 2026-12-07] The user's uploaded file 44328d59-Amika_x5f_Watch_x5f_Gap_x5f_Check.md (under /root/.claude/uploads/ca86516d-.../) was referenced in the latest message; the librarian has no Read tool and did not read it.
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
