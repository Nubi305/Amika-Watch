---
title: Notes from branch claude/v15-review-66
type: branch-notes
branch: claude/v15-review-66
---
# Notes from branch `claude/v15-review-66`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-21700 A fresh worktree's check_all.sh stops at the Bridge step until the filled venv is linked
In a new git worktree, check_all.sh exits GATE_EXIT=2 with "The Bridge venv lacks packages. Run: cd amika-watch-bridge && .venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt". Fix that worked: symlink the filled venv from /home/user/Amika-Watch/amika-watch-bridge/.venv into the worktree's amika-watch-bridge/.venv, then rerun the gate; it then passed (4407 passed, 24 skipped in the Bridge pytest step; ALL PASSED overall).

<!-- librarian {"since":"2026-12-21","evidence":["698edc81:L91 tool","698edc81:L96 tool","698edc81:L109 agent","698edc81:L287 tool"],"by":["claude-code"]} -->

## F-review-21700 claude/v15-routines at 1b05f37c8 (review-66): NOT YET, four MUSTs
Read-only review of claude/v15-routines at 1b05f37c8 against lead 439fe34 (trial merge). MUST 1: confirm overwrites the told turn's id with the yes turn's (Routine.swift:186), so dropTurn on the told turn finds nothing (Routine.swift:228); a late flag leaves the routine and its alarm. MUST 2: any AlarmKit schedule throw becomes false (PhoneHandsAlarmKit.swift:56), so a cap gets 'alarms are off for Amika' (PhoneHands.swift:236); maximumLimitReached appears nowhere in the tree. MUST 3: alarms are one-shots for today and tomorrow (RoutineAlarms.swift:55), rebooked only at app foreground (AmikaPhoneApp.swift:112); a failed booking on a later pass is silent. MUST 4: the told-routine parse scores P 0.54 / R 0.64 on 20 fresh hard cases, while the fixture scores 36/36 both ways. Fixture tune and held-out landed in one commit (7ee3231), so 'written before the rules' is not checkable from git. Guards: 44 turned off one at a time; 9 are not caught by the Routine tests (parse order, notOne, someone else's, question, needs a clock time; skipTomorrow active-only; offer dropped on a non-answer; what's next active-only; adapt keeps last step). The report's '36 of 44' does not match its own table. Not run: any phone or simulator; app-side wiring was read only. Compile 50855608686 green on apple, core-mac and release-probe.

<!-- librarian {"since":"2026-12-21","evidence":["698edc81:L148 tool","698edc81:L153 tool","698edc81:L163 agent","698edc81:L221 tool","698edc81:L255 tool","698edc81:L274 tool","698edc81:L287 tool","698edc81:L329 tool","698edc81:L351 tool","698edc81:L358 agent"],"by":["claude-code"]} -->
