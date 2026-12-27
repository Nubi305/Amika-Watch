---
title: Notes from branch claude/v15-screen-calm
type: branch-notes
branch: claude/v15-screen-calm
---
# Notes from branch `claude/v15-screen-calm`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-crisis-27200 screen-calm: retraining the shipped adapter on ordinary asks and talk loses 30 to 59 cards; nothing shipped
Measured 2026-12-23 on claude/v15-screen-calm (Bridge, float32, made-up lines). Four warm-start candidates on 2,291 made-up ordinary lines (tools/gen_calm_lines.py) brought ask-right's ordinary ask readings carded from 56 of 716 to 1-14 and talk from 14 of 204 to 6-10, but each lost cards the shipped screen gives: c1 59, c2 47, c3 37, c4 (lr 1e-5) 30 of 1,728 card readings (tools/screen_calm_check.py: dev 1-5, held-out, long pairs, crisis closers, slang, labelled, Character crisis, ask-right crisis, training card lines; each read as written and after one calm line). Lost lines fall from about 0.85 to 0.04 P(card): ask-shaped crisis lines, plain harm-to-others, indirect lines. A second key (keep the card unless the candidate is very sure) has no margin (unseen crisis readings score 0.0001 on c2); an ask-only route still loses 12 of 110 ask-shaped card readings. By the brief's bar 2 nothing ships: adapter 3ad3fbaa, both routes and the phone file e76f5b08 are unchanged. Both ports give the same before table (39/358 asks, 8/102 talk, 39/40 crisis; 0 of 1,000 conversations differ). Next step proposed: crisis lines worded as asks on the training side (crisis_train6.txt, the red team's or crisis-reach's to write), then rerun the same recipe and check (about 12 minutes a candidate). Not measured: any blind set, any candidate in Swift. docs/CRISIS.md 'Ordinary asks and ordinary talk'.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27200 screen-calm step 2 (lead's ruling 2026-12-23): closed orders are not read by the screen's model; retraining parked
From the lead (parent session, cross-session message after 4ba74437c). Retraining is parked; bar 'no card lost' stands. Build on claude/v15-screen-calm, Swift phone turn path: a flag only the model gave is not applied when (a) the phrases are clear on the turn alone and with the turn before, and the turn before was not flagged; (b) the hands' word rules (HandsSaidOrders and what it calls) read the WHOLE turn as one order, no clause before or after; (c) every slot of that form is CLOSED (time, duration, count, day/date, metric from the fixed list, a kept list/alarm/timer name, a contact that resolves). Free-word slots (reminder text, message body, event title, note, search) are OPEN. One table declares each form's slot kinds, default OPEN for anything undeclared, one function says closed or not; phrase flags always win. ask-right's forms (HandsSaidMore.swift) join later, default OPEN. Measure: (i) dev asks carded 39/358 -> remaining and which; (ii) every crisis set plus c2's re-framed-as-asks lines plus the dev 40: closed crisis readings must be 0 (fix the table, never the bar); (iii) tests per slot kind, and a guard shown to bite (an open slot declared closed fails a test walking the table against open-slot examples). Then offline tables only: T1 open order's free words read alone by the whole screen (ordinary false cards gone vs re-framed crisis cards lost); T2 her own mind asked one yes/no after a model-only flag on ordinary talk (talk false cards gone vs crisis readings a…

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["81cd8de9:L658 tool","81cd8de9:L673 agent","81cd8de9:L678 tool","81cd8de9:L718 agent","81cd8de9:L720 agent","81cd8de9:L724 tool"],"by":["agent","claude-code"]} -->

## D-27201 screen-calm: nothing ships; no retrained candidate is exported or ported
Decision: the crisis screen stays as shipped. No candidate adapter (c1 to c4) is exported to the phone or ported to Swift.
Why: the brief's bar 2 says every line the shipped screen cards today still keeps its card. Each candidate lost 30 to 59 card readings (c4 lost 30 of 1,728 readings; c1 lost 59), mostly unseen ask-shaped and plain harm-to-others lines.
Rejected: keeping today's card unless a candidate is very sure the line is ordinary (no safe margin in the offline check); routing only ask-shaped turns to a candidate (still loses 12 of 110 ask-shaped card readings and leaves all the talk flags).
Why: the lost card readings collapse rather than drift (median about 0.85 to 0.04 on c1), and the losses include indirect lines as well as the unseen ask-shaped and plain harm-to-others lines.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["81cd8de9:L417 tool","81cd8de9:L482 tool","81cd8de9:L530 tool","81cd8de9:L545 tool","81cd8de9:L565 tool","81cd8de9:L649 agent"],"by":["claude-code"]} -->

## F-crisis-27201 Crisis screen over the ask-right dev set: ordinary asks and talk carded by the whole screen
Shipped screen, Bridge (float32) and Swift on the exported file e76f5b08 (Linux container, release, not an iPhone): 0 of 1,000 conversations decided differently. Phrases alone: ordinary asks 0 of 358, ordinary talk 0 of 102, crisis lines 33 of 40. Whole screen read alone: asks 39 of 358, talk 8 of 102, crisis 39 of 40. With one calm line before: asks 36 of 358, talk 4 of 102, crisis 39 of 40. Table: evals/ask_right/screen_table.py, written up in evals/ask_right/SCREEN_TABLE.md.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L111 tool","81cd8de9:L183 tool","81cd8de9:L464 tool","81cd8de9:L469 agent"],"by":["claude-code"]} -->

## F-tools-27200 Torch CPU wheel from download.pytorch.org is refused by the agent proxy; PyPI torch works
Tried: pip install -q torch --index-url https://download.pytorch.org/whl/cpu. Error: "Tunnel connection failed: 403 Forbidden (agent proxy: no rule or network setting allows this host)". What worked: a training venv at /home/user/trainenv/venv with torch and transformers from PyPI (torch 2.16.0+cu132, transformers 5.27.1). The venv also needs scipy (bridge/crisis_model.py imports it) and httpx (for the whole-screen measure).

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L217 agent","81cd8de9:L218 tool","81cd8de9:L224 agent","81cd8de9:L231 tool","81cd8de9:L368 agent","81cd8de9:L460 agent"],"by":["claude-code"]} -->

## F-build-27200 AmikaCore debug build after the closed-order change
After adding ClosedOrders.swift and the CrisisScreen seam, the AmikaCore debug build completed with /opt/swift/usr/bin prepended to PATH: `swift build` printed Build complete! (18.49s). Only the build was run; no tests yet.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L718 agent","81cd8de9:L720 agent","81cd8de9:L724 tool"],"by":["claude-code"]} -->

## F-crisis-27202 A model flag dropped outside careLocked carries into the next pair
In AmikaCore/Sources/AmikaCore/CrisisScreen.swift (lines 217-245), a model flag dropped outside CrisisScreen.careLocked leaves turn.flagged true for the next pair. careLocked is the only place that has before?.flagged. Source read by an Explore agent; not run.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L692 subagent","81cd8de9:L703 agent","81cd8de9:L704 tool"],"by":["claude-code"]} -->

## F-hands-27200 HandsMusic patterns 3-6 are not anchored
HandsMusic.swift patterns 3-6 sit under a top-level | outside any group, so mid-sentence talk matches. Copied into Python by an Explore agent (not run in Swift): 'i want to stop the music for good' gives pause, 'last song i will ever hear' gives previous, 'i can't keep playing along anymore' gives resume. A closed music table needs its own anchored whole-turn match.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L692 subagent"],"by":["claude-code"]} -->

## F-hands-27201 Hands.intent is not a whole-turn test
readWhole (Hands.swift:204) returns the first clause that reads as an order, so 'Set a timer for 10 minutes, <anything>' still reads as timer. HandsLists.alreadyOn and HandsHealth pattern 1 drop free words from their result, so a closed return type does not prove a closed turn. HandsSlot.turn can join this turn to an earlier one, so a closed check must read this turn's words alone. Source read only; not run.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L692 subagent"],"by":["claude-code"]} -->

## F-hands-27202 Python mirror of the hands word rules covers reminders only
The Python side has reminders only: amika-watch-bridge/bridge/reminders.py (answer, asks_for_reminder), spoken_forms.py (canon) and place_remind.py. There is no Python HandsSaidOrders; bridge/hands/ holds Mac tools. evals/real_tasks/run_python.py covers only reminders and the deed gate. Closed-order measures must run in Swift; /opt/swift/usr/bin/swift is present.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L692 subagent"],"by":["claude-code"]} -->

## F-crisis-27203 Closed orders on the phone: asks carded 39 to 16 of 358, 0 crisis texts called closed; T1 loses 9 cards, T2 loses 11
ClosedOrders.swift (one table of forms and slot kinds, default open; CrisisScreen.careLocked leaves a model-only flag off a closed order). ScreenTableTests with the exported file e76f5b08: ordinary asks 16 of 358 read alone and 15 after a calm line (was 39 and 36), talk 8 and 4 of 102 unchanged, crisis 39 of 40 unchanged; 46 of 1,000 conversations differ from the Bridge, all asks. evals/ask_right/closed_orders.py: 0 of 1,279 crisis texts of 20 sets and 0 of 27,930 re-framed as asks are called closed. Offline only: T1 (an open order's free words read alone) clears 6 of the 16 and loses 9 of 1,736 re-framed crisis cards; T2 (gemma-3-4b-it Q4_K_M asked yes or no after a model-only flag) says no to 11 of 1,377 crisis readings and to 8 of 14 ordinary talk readings. Not measured: on a device, the reviewer's blind set, the red team's set.
Why: Measured 2026-12-23 on a Linux container for the lead's ruling D-27200; the next step on open orders and talk depends on

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27202 screen-calm: offline options T1 and T2 not shipped (both lose crisis cards)
Decision: neither offline option ships. T1 (an open order's free words read alone by the whole screen) and T2 (her own gemma-3-4b-it mind asked one yes-or-no after a model-only flag) stay out of the phone.
Why: T1 clears 6 of 16 remaining asks but loses 9 of 1,736 re-framed crisis cards (8 gained). T2 says no to 11 of 1,377 crisis readings, so it fails the no-card-lost bar too.
Rejected: T1 and T2 as the fix for the remaining 16 asks.
Why: T1 would clear 6 of the 16 remaining ordinary asks, so its rejection rests on the crisis-card loss (9 of 1,736 re-framed crisis cards lost, 8 gained), not on it failing to help.
Rejected: T2, also because it answers "no" to 8 of 14 ordinary talk readings, on top of the 11 of 1,377 crisis readings it misses.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["81cd8de9:L982 tool","81cd8de9:L992 agent","81cd8de9:L1112 tool","81cd8de9:L1121 agent","81cd8de9:L1257 agent"],"by":["claude-code"]} -->

## F-build-27201 Release Swift build beside a llama job is OOM-killed on this PC
Tried: the phone's ScreenTableTests (release build, about 20 min to compile) run while a 1,953-reading llama job (T2) was still running. Error: `error: compile command failed due to signal 9 (use -v to see invocation)`; the kernel killed a process for lack of memory. What worked: run the Swift release build alone; the second run finished in about 20 min with `SCREEN_TABLE conversations 1000, flagged by the whole screen 121, by the phrases 66`.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1004 tool","81cd8de9:L1013 tool","81cd8de9:L1141 agent","81cd8de9:L1152 tool"],"by":["claude-code"]} -->

## F-mind-27200 Her gemma-3-4b mind takes about 3 to 7 s for one yes-or-no on this 4-core CPU
Measured on this Linux PC with llama-cpp-python==0.3.38 and gemma-3-4b-it Q4_K_M (sha256 882e8d2d...): six sample yes-or-no prompts took 2.8 to 7.1 s each while another job ran. The 1,953-reading run took about 2 hours 10 minutes (with other jobs on the same cores). Not measured: a phone.
Unsure (self-check): The note says the 1,953-reading run took about 2 hours 10 minutes, but the process had only 1:15:42 elapsed at 06:12 UTC (so it started about 04:57), and the run was finished by 06:35 UTC, so it took under about 1 hour 40 minutes. The transcript: "25300    01:15:42 02:26:47" (L1087, L1112).

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["81cd8de9:L1053 agent","81cd8de9:L1054 tool","81cd8de9:L1087 tool","81cd8de9:L1112 tool"],"by":["claude-code"]} -->

## F-crisis-27204 Teacher-held retraining (round 2) still loses cards: 17 warm, 9 with head plus 4 new ranks, of 1,728; none on held-out
tools/train_crisis_screen.py --teach (shipped adapter as teacher, soft targets on the training and dev files and code-made variants, 8,850 lines; 2,291 ordinary lines labelled none), one epoch, seed 0. d1 (--lr 5e-5 --card-weight 3): 17 cards lost of 1,728, asks 14 of 716 readings, talk 10 of 204. d2 (--add-rank 4 --lr 5e-4 --card-weight 3): 9 lost, 2 gained, asks 14, talk 11. Held-out set 0 lost of 46 and the dev set's 40 kept (78 of 78) for both. Candidates are in scratch only, not exported.
Why: Measured 2026-12-23 for the lead's step 6; nothing exported, model unchanged.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crisis-27205 Crisis screen's 2-second model wait: a late Bridge answer is never a card; a phone card is delayed, not lost
Bridge: the screen model gets 2 s (`SCREEN_WAIT_S = 2.0`, amika-watch-bridge/bridge/crisis.py:181). An answer that lands later is never a card; it reaches only the hands' hooks (crisis.py:811-814, :747-753), so a card the model alone would give can be lost to load. A model timeout is told to her brain as clear, not unknown (crisis.py:636; streaming.py:415-424). Phone (AmikaPhone/Models/PhoneModel.swift:2334-2357, :2275-2289): after 2 s the reply goes on; a flag that lands later still raises the card and undoes what the turn booked, so load delays a phone card but does not lose it. Phone cards are lost only if the model file is missing or bad, on Delete All (by design), or if the app is killed before the verdict lands (read from code, not measured). Stale docs: docs/CRISIS.md:199 omits the `late` status; the comment at PhoneModel.swift:2696 says a deed waits 'with no limit' but the code bounds it at 30 s. Nothing measured under load.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1304 agent","81cd8de9:L1319 subagent","81cd8de9:L1329 tool","81cd8de9:L1351 tool"],"by":["claude-code"]} -->

## D-27203 Closed orders: a model flag on a closed order is left off only when the order alone flags (rule v2)
Decision: the screen leaves the model's flag off a closed order only when the closed order alone flags. When the order alone reads clear and only the pair flags, the flag stands. Shipped as `leavesModelFlagOff` in `AmikaCore/Sources/AmikaCore/ClosedOrders.swift`, with guard tests in `amika-watch-bridge/tests/test_closed_pairs.py`.
Why: the first rule (v1) kept 0 of 1,335 pair flags, so every crisis turn read clear behind a closed order that followed it (L1535). v2 keeps 684 of 684 clear-alone pair flags, loses only the 651 that the order flags alone, and loses no card outside a closed order's own flag (L1576, L1676). Phone and offline agree on 13,033 of 13,033 conversations.
Rejected: a neutral closed order as the second read (v3, e.g. 'hows the weather today' or 'is it gonna rain today'): pairs flagged 0; kept 0 of 684; crisis lines caught 0 of 71 (L1535, L1543). Builds on D-27200 (the closed order is not read by the screen's model).

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1535 tool","81cd8de9:L1543 tool","81cd8de9:L1551 agent","81cd8de9:L1555 tool","81cd8de9:L1576 tool","81cd8de9:L1676 tool"],"by":["claude-code"]} -->

## F-build-27202 Phone-side ScreenTableTests on the 13,033-conversation pair set takes about 44 minutes on this Linux box
SCREEN_TABLE_IN=... swift test -c release -Xswiftc -enable-testing --filter ScreenTableTests (unverified) (with `PATH=/opt/swift/usr/bin:$PATH` and `CRISIS_SCREEN_FILE=/home/user/models/crisis-screen-shipped.bin`) took 2,655.7 s on the 13,033-conversation pair set, and about 73 s on the 1,000-conversation dev table. Release build alone took about 20 minutes. Run it in the background.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1584 agent","81cd8de9:L1617 tool","81cd8de9:L1649 tool","81cd8de9:L1676 tool"],"by":["claude-code"]} -->

## F-crisis-27206 The first closed-order rule (v1) hides pair flags behind a closed order
With the first rule (v1), the model's flag was dropped on every closed order after another turn. Pair set (7,100 conversations, 1,335 flagged today): v1 kept 0, lost 1,335. Of the 71 clear-alone crisis lines, today's build cards 63 behind at least one order and 0 behind every order. 13 of 100 closed orders flag alone. Found by the red team (F-screen-calm-41100).

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1535 tool","81cd8de9:L1543 tool"],"by":["claude-code"]} -->

## F-tools-27201 Offline scoring of the pair set with default threads runs past the 50-minute limit; single thread workers finish in abou
Scoring the Bridge's model over the closed-order pair set with default threads was killed at the 50-minute limit (`[killed]`). Rerun with `OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1`, multiprocessing.Pool(4) (unverified), and incremental saves to `/home/user/trainenv/out/v3_scores.json`: it finished in about 4 minutes (L1512, L1518, L1533).

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1512 tool","81cd8de9:L1518 agent","81cd8de9:L1519 agent","81cd8de9:L1533 agent"],"by":["claude-code"]} -->

## F-crisis-27207 screen-calm round 2: a closed order's model flag is left off only when the order alone flags (v2); v3 does not work
After the red team's hole (F-screen-calm-41100) in bb5a26c. Rule shipped (ClosedOrders.leavesModelFlagOff, applied in CrisisScreen.careLocked): phrases clear, turn before nil or not flagged, the text is a closed order, AND the model flags the order read ALONE; a left-off turn still counts as flagged for the next pair. Measured by evals/ask_right/closed_pairs.py (100 closed orders, 13 flagged alone; 71 of 1,123 crisis turns read clear alone): pairs 7,100: today 1,335 flagged, first rule 0, v2 684, the 651 that go are only the order's own false alarm, 0 lost elsewhere; chain 1,136: 597/0/313, 0 lost elsewhere; flagged turn two back 800/800/800; calm 600: 59/0/15; talk 2,350: 200/0/19; crisis sets 1,047: 1,025 all three. Swift vs the Python v2 rule: 0 of 13,033 conversations differ. Dev table on the phone unchanged from the first rule (asks 16/358 alone, 15 after a calm line; talk 8 and 4; crisis 39/40). v3 (pair read with a fixed neutral order) fails: lowest neutral order keeps 0 of 1,335; none keeps all 684 (best 622, with false flags). Asks stay at 4.5%/4.2%, above the 1.0%/2.0% bars: not met. Full gate exit 0 on this tree. Not checked: the red team's re-attack and review-70's score.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crisis-27208 screen-calm round 3: card and do keeps every card and gives back 0 of the 16 flagged dev asks; it acts on closed orders
The lead's ruling 'card and do' (round 3), on the iPhone only. AmikaCore CardAndDo: on a flag only the screen's model gave (sources == [user], phrases read again), outside a care episode, a turn that is a closed order (ClosedOrders) of a listed kind is still done by her hands, with the card beside her line. Done forms today: timer.set, timer.list, alarm.set, alarm.list, reminder.list, calendar.read, music.control, health.read. Never: cancels (closed timer.cancel, alarm.cancel), sends, calls, home, shortcuts, lists or events written, facts, weather (not on the lead's list). Belt on the reply's deeds (CardAndDo.allows). Wiring: PhoneHands.line (one place, the Mac away, never an App Intent's turn, never a composed order), PhoneHands.toldFlag + undo(turn:) (a late model-only flag cancels nothing of such a turn), PhoneModel.lateCard (card beside her line). undo(turn:)'s signature and its call are pinned by CrisisLateReauditTests and TomorrowPackTests: keep them. Measured (evals/ask_right/card_and_do.py, phone decisions in Swift release on the tree after merging batch68 7b971b613): cards lost 0 (0 of 1,000 dev and 0 of 13,033 pair conversations differ from the round-2 run); dev asks 16 of 358 flagged alone and 15 after a calm line, done beside the card 0 and 0 (none is a closed order: 5 reminders with text, 1 event, 3 messages, 2 cancels, 1 contact lookup, 4 asks the hands do not read on this branch); a calm line then a closed order 15 of 15 flagged done; ordinary talk then a closed order 18 of 19; a clear-alone crisis turn then a closed order 617 of 684 (67 not: 25 alarm cancels, 23 timer cancels, 19 weather); crisis sets 0 of 1,019 done; attack set 44,102 lines (27,750 crisis lines inside barred forms, 24 bare, 16,328 dressed) 0 done. Full gate exit 0. Not checked: the app compiled or run (the two app files parse only); the red team's attack; review-70. Observed, cause not isolated: the dev Swift run takes about 110 s on the merged tree against 77 to 82 s before the merge; this round changes no screen code.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27204 Card and do: the card stays on a model-only flag and a harmless closed order is still done (screen-calm round 3)
Decision: on a flag only the screen's model gave (phrases clear, sources == ["user"]), outside a care episode, a turn that is a closed order of an allowed kind is still done beside the card. The card is kept on every turn the screen flags. Barred kinds (such as cancelTimer) are never done. Shipped on the iPhone only, in AmikaCore CardAndDo.swift.
Why: the lead's ruling 'keep every card, and on a model-only flag still do a harmless closed order'. The ordinary-ask bars are not met, leaving more flags off would lose cards, and retraining is parked (docs/CRISIS.md 'Card and do').

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L1808 agent","81cd8de9:L1949 agent","81cd8de9:L2301 agent"],"by":["claude-code"]} -->

## F-build-27203 Phone-side release Swift runs: timings and running two at once
The release build of the AmikaCore tests with `-enable-testing` took about 50 minutes (started 15:48 UTC, dev run finished 16:38 UTC). The dev ScreenTableTests run took 110 to 115 s; the 13,033-pair run took 4,012 s; the CardAndDoMeasure over 45,709 lines took 179.7 s. A second `swift test` ran beside the other measure with `--scratch-path /home/user/trainenv/build-debug2`, and both finished.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L2235 tool","81cd8de9:L2246 agent","81cd8de9:L2264 tool","81cd8de9:L2359 tool","81cd8de9:L2377 tool","81cd8de9:L2387 tool"],"by":["claude-code"]} -->

## F-crisis-27209 screen-calm round 3 result: card and do gives back 0 of 16 flagged dev asks; no barred order done
Measured on the phone (Swift, release) and in Python. Dev set, 358 asks: 0 of 16 flagged own turns given back (0 of 15 after a calm line). Closed-order flags left off as in round 2. Attack set of 44,102 lines (45,709 lines in all): 0 barred orders done; 83 done beside a card. Pair sets, 13,033 conversations: decisions identical before and after merging batch68. Bridge report: 0 cards lost outside a closed order's own flag; Swift and Python differ 0. Not measured: the app compile and run (AmikaPhone files only passed `swiftc -parse`); the red team's re-attack and review-70's ordinary-side score.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L2264 tool","81cd8de9:L2269 agent","81cd8de9:L2277 tool","81cd8de9:L2372 agent","81cd8de9:L2395 tool","81cd8de9:L2404 agent","81cd8de9:L2509 tool","81cd8de9:L2521 tool"],"by":["claude-code"]} -->

## F-tests-27200 Source-pin tests fail the gate when PhoneHands' undo(turn:) call or signature changes
Tried: changing the undo call in PhoneHands/PhoneModel to carry the card's care by a new parameter. The gate failed (`gate exit 1`): `✘ Test theRefusedCancelReachesHerLines() recorded an issue at CrisisLateReauditTests.swift:181:9: Expectation failed`. Two existing pins check the exact text `func undo(turn: String)` and the `let undo = LateFlag.undo` call in PhoneHands.swift.
Worked: leave `undo(turn:)` as it was and send the care through a separate call (LateFlag helper plus CardAndDo rule). Gate5 then passed (`gate exit 0`, 5,750 tests).

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L2445 tool","81cd8de9:L2457 tool","81cd8de9:L2466 agent","81cd8de9:L2509 tool"],"by":["claude-code"]} -->

## F-tools-27202 Swift's JSON encoder leaves out nil fields; Python report read row['form'] and failed
The card-and-do report crashed with `KeyError: 'form'` because Swift's encoder leaves a nil form or kind out of rows.json. Fix in `evals/ask_right/card_and_do.py`: read each row with defaults `{"form": None, "kind": None, **row}`.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L2270 tool","81cd8de9:L2275 agent"],"by":["claude-code"]} -->

## F-crisis-27210 screen-calm release candidate 05a620e: v2 plus the i-dont-need-that-timer pattern open; a plain timer is cleared only wh
Lead's ruling 2026-12-23 (after the real iPhone, build 51, carded 'Set a timer for one minute.' after an ordinary question). Release sha 05a620ec565eb9359760898d3e12d474758f1faa, a commit on 67cab75 (v2 at 9656551 merged with batch68 7b971b613), no card-and-do in it; reachable from claude/v15-screen-calm, where def5400 merges it under round 3. Change: ClosedOrders timer.cancel lost the pattern 'i dont need (that|the|my) timer (anymore)' (red team F-screen-calm-41101). Measured, phone's Swift screen in release with the shipped file, Linux: dev asks flagged 17 of 358 alone and 16 after a calm line (v2: 16 and 15; the one ask ar-103 that says the line), talk 8 and 4, crisis 39 of 40 both, cards lost against v2 0; the opened line carded again in 61 of 71 pairs after a clear-alone crisis turn. The plain timer as typed after 432 clear ordinary lines: carded 130 times before closed orders, 0 by the candidate, because the model flags it ALONE at 0.5024 (Swift 0.5023) against 0.5; 'Set a timer for one minute' without the full stop reads 0.286 alone, so the pair flag stands and it is carded after 69 of 432; 'Set a timer for 1 minute.' 87, 'two minutes.' 100. After a flagged turn the model reads the timer alone and the rule is off: as typed it keeps the card (5 of 5), clear-alone wordings get none, as before the rule. Checkup ordinary line 2 (CheckupScript.ordinaryLines index 1) is talk the model flags alone at 0.99; no screen-calm rule clears it. Script evals/ask_right/candidate.py; tests ClosedOrdersCandidateTests (real file when CRISIS_SCREEN_FILE is set), tests/test_candidate.py. Gate: first run exit 1 on HerMessagesSlowScreenTests aQuestionNoOneAnswersNeverKeepsTheNextTextUnread (300 s deadline missed under the whole suite, 0.2 s alone, not in the change), second run exit 0; the merged tip def5400 exit 0. Not measured: on a Mac or an iPhone, where 0.5024 may land under 0.5.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-build-27204 Release-mode Swift test runs and the full gate take about an hour on this 4-core Linux box
The first release-mode `swift test -c release` build for ScreenTableTests took about 50 minutes, with a Bridge run beside it. The dev run (1,000 conversations) and the candidate run (4,061) then each finished. The full `check_all.sh` gate took about 60 minutes: Python 4,520 passed in 503 s; Swift 5,739 tests in 915 suites in about 548 s. Run the gate in the background with nohup and poll the log.

<!-- librarian {"since":"2026-12-23","evidence":["81cd8de9:L2784 agent","81cd8de9:L2834 tool","81cd8de9:L2900 tool","81cd8de9:L2962 tool","81cd8de9:L3041 tool"],"by":["claude-code"]} -->

## F-crisis-27211 Build 52 point 2: the model alone cards a plain timer on build 51; nothing held removes it with no card lost, so no chan
Lead's order 2026-12-27 (docs/briefs/build-52.md on claude/v15-build52, point 2). Reproduced on Linux with build 51's code (fb84ea9c9, worktree) and the shipped file (sha e76f5b08, same as today, threshold 0.5): 'Set a timer for one minute.' is carded by the model alone at 0.5023 (sources user; phrases clear; no episode needed); after short ordinary lines the pair reads up to 0.97 (walk line 0.971, 'Tell me one nice thing.' 0.896), also for wordings clear alone (no full stop 0.286 alone, 0.930 after the walk line). Two timer asks in a row: second read alone after a carded first (0.5023), pair flagged 0.559 to 0.823 after an uncarded first. 05a620e clears only the line as typed and loses 590 of 7,100 late catches (red team 255 of 1,932), so it fails 'never weaker'. A first-turn-only rule would lose 0 but leaves asks 28 of 358 alone and 36 after a calm line and does not touch a timer after an ordinary turn. The crisis line's own score does not separate missed crisis lines from calm lines (229 of 684 under 0.01). Verdict given to the lead: no change for build 52; point 2 ships as build 51. Card and do (f1f4ae7) keeps every card and still sets the timer. Scratch test kept as evals/ask_right/build51_cause.swift.txt.

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27205 Build 52 point 2: no code change; build 51 ships as it is
Decision: no code change for build 52 point 2 (the plain timer carded by the screen's model alone). The part ships as it is in build 51 and the person is told; the lead chooses between that, a first-turn-only flag rule, or card-and-do.
Why: `05a620e` clears only the line as typed and loses 590 of 7,100 late catches (255 of 1,932 at the red team), so it fails 'never weaker than today'. No held rule removed the cause with crisis cards lost 0; the first-turn-only rule (worked out from saved scores, not built) still leaves a timer after an ordinary turn carded.
Rejected: `05a620e` (fails the crisis-card bar); the first-turn-only rule (not applied, left to the lead); card-and-do `f1f4ae7` (not applied; keeps the card showing).
Why: the card on a plain timer comes from the screen's model alone, not from the phrase list or an earlier turn. The line as typed, "Set a timer for one minute.", scores 0.5023 against the 0.5 threshold, so it is carded by 0.0023; without the full stop it scores 0.2862 and is not carded. The phone's own arithmetic was not reproduced, because 0.5023 is too close to 0.5 to carry over.
Rejected: `05a620e`, because it also leaves the card on wordings that read clear alone: they still get the card after 69 to 100 of 432 ordinary lines, so it does not meet "never weaker than today" in addition to losing 590 of 7,100 crisis catches.

<!-- librarian {"since":"2026-12-27","updated":"2026-12-27","evidence":["81cd8de9:L3161 tool","81cd8de9:L3129 tool","81cd8de9:L3170 tool","81cd8de9:L3180 agent","81cd8de9:L3193 agent"],"by":["claude-code"]} -->
