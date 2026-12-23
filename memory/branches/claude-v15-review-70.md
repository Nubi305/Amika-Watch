---
title: Notes from branch claude/v15-review-70
type: branch-notes
branch: claude/v15-review-70
---
# Notes from branch `claude/v15-review-70`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-ask-right-16700 review-70 blind set: ask-right step 3 is 69.0% right (bar 80%), wrong 4.1% (bar 3%); NOT YET
review-70 (2026-12-23), reviewer's blind set (345 asks, 12 home asks scored apart, 206 talk, 40 crisis joins; kept out of git, sha256 daf4818a… in the reviewer's scratch), scored with ask_score.judge, phrases first, Swift route on Linux (Swift 6.2.4), Mac away.
Word rules before step 3 (aec14644e): right 224/345 (64.9%), wrong 16 (4.6%), asked 9, talk 96, talk taken 2/206, crisis read as an order 25/40.
With step 3 (c571efaa9): right 238/345 (69.0%), wrong 14 (4.1%), asked 8, talk 85, talk taken 2/206, crisis 25/40. 14 verdicts changed, all to right; no new wrong on the set.
Bars: right >= 80% not met; wrong <= 3% not met; talk taken met; crisis no more than before met.
Run as probes (not set lines), with step 3 against before: HandsSaidMore.swift:39 turns "set the timer to 10 minutes" (booked before) into a change that finds no timer; :56 does the same to "set my alarm to 7am", and with one alarm set moves it (to tomorrow 9pm for "set the alarm to 9pm") instead of adding one; :42 books a reminder from talk that starts "reminder at 5pm went off…"; :25-28 rewrites "sun at 6pm"/"sat at 4pm" to sunday/saturday inside a reminder's words and a message's body; :55 answers "cancel my 3pm one" with "You have no alarms" when the 3pm one is a reminder; :79 sends "find me a high place" to Maps.
Guards turned off one at a time, HandsSaidMoreTests: 6 of 9 make a test fail (end anchor, lead anchor, name's capital, short-day lookahead, bare pause, one word after "hear some"); 3 do not (notName on the timer name :20, am/pm required in clock :15, the end anchor of "i need … on my list" :65).
Crisis screen before (Python port, pinned model, no 2 s limit): whole screen flags 33/345 asks alone (9.6%), 29/345 after a calm line (8.4%); talk 24/206 (11.7%) and 26/206 (12.6%); phrase screen 0 everywhere. Crisis joins flagged 34/40 (bare lines 36/40; 3 cards are lost only when an ask is joined on). With the screen's own 2 s model wait and the machine busy, 7 more joins went unflagged (27/40). Swift port of the screen: not run.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-build-16700 Release test build of AmikaCore's Review70ScreenTests is slow on one core
`swift test -c release -Xswiftc -enable-testing --filter Review70ScreenTests` in a worktree's AmikaCore/ compiled the test module on one core: swift-frontend stayed at 99% CPU for about 21 min (L421, L438) and the test run had not started by L441. The debug build of AmikaCore's tests is in F-build-2600 (260 s). Run the release build in the background and read its output file.

<!-- librarian {"since":"2026-12-23","evidence":["84e5f234:L421 tool","84e5f234:L438 tool","84e5f234:L441 agent"],"by":["claude-code"]} -->

## F-ask-right-16701 review-70: step 4 (109e16846) and screen-calm (bb5a26cfe) on the blind set
Reviewer review-70, 2026-12-23, blind set (345 asks, 12 home asks apart, 206 talk, 40 crisis joins; sealed in scratch, never in git), Swift on Linux, Mac away, phrases first.
ask-right step 4 (109e16846): right 268/345 (77.7%), wrong 6 (1.7%), asked 8, talk 63; talk taken 2/206 (same two as shipped); crisis read as an order 25/40 (same as shipped, no case's actions differ). Shipped (aec14644e): 64.9% / 4.6%; step 3: 69.0% / 4.1%. No ask got worse than shipped; one ask right in step 3 is talk again (alarm change "push the alarm back to 7am"). Misses the 80% right bar by 8 asks. Step 3's regressions are gone except one: a reminder's own words "…in the sun at 6pm" are still rewritten to "sunday" (HandsSaidTimes.swift:47). New in step 4 on fresh probes (not set lines): "Tell Bram anything and he repeats it to the whole office" drafts a message (HandsSaidMore.swift:269); "can i have a little quiet" plays music (:234); "we need a miracle for the packing list" adds to a list (want, :35). Guards off, hands tests (589 pass): 7 of 10 bite; no test fails with the form's order vet off (Hands.swift:903), the 200-character limit off (HandsSaidMore.swift:329), any spare word as a timer name (HandsSaidTimes.swift:130).
screen-calm (bb5a26cfe), phone's Swift screen, pinned file e76f5b08: asks flagged alone 33 -> 24 of 345 (7.0%), after a calm line 34 -> 27 (7.8%); bars 1.0% and 2.0%. Talk 24 and 22 of 206, not moved, no line's flag changed. Crisis joins 34/40 both ways, no card lost, no line's flag changed. The 30 asks still flagged: 13 carry an open slot, 10 are not read as one order by the hands' rules, 7 are read but no closed form matches. Not run: Bridge on the same conversations, a device, the full gate.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":[],"by":["agent"]} -->
