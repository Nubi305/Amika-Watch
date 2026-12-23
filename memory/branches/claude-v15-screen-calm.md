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
