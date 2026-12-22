---
title: Notes from branch claude/v15-her-sense
type: branch-notes
branch: claude/v15-her-sense
---
# Notes from branch `claude/v15-her-sense`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tools-28700 Bash output over about 30 KB is saved to a file, not shown inline
Large Bash output is not shown inline: the tool returns Output too large (30.8KB). Full output saved to: /root/.claude/projects/-home-user-Amika-Watch/<session>/tool-results/<id>.txt (unverified) with only a preview. Worked: read the saved file in slices (`sed -n` with `head -c`, or `git show` of a single file) or narrow the grep and cut -c (unverified) the lines first.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L71 tool","d044ffb1:L108 tool","d044ffb1:L190 tool"],"by":["claude-code"]} -->

## F-tools-28701 week-sim harness on origin/claude/v15-week-sim: extract it and change its scratch path
The made-up-week harness lives at docs/briefs/week-sim/ on origin/claude/v15-week-sim (harness/run.py, week.py, drive.py, fakemind.py, score.py, cmp.py, show.py, weeksim/main.swift.txt). Extract with git archive origin/claude/v15-week-sim docs/briefs/week-sim | tar x -C <scratch>/ws --strip-components=3 (unverified). Its README says run.py `TREE swift|python plain|bad|notes OUT.json [PORT]`, and the scratch folder in run.py is the path of the session that wrote it: change it before running. Nothing in it is built or run by CI.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L47 tool","d044ffb1:L83 agent","d044ffb1:L84 agent","d044ffb1:L86 tool"],"by":["claude-code"]} -->

## F-memory-28700 Week-sim baseline on the her-sense base: the calendar and news misses and how to rerun the harness
The week-sim harness (scratchpad ws/harness, python run.py TREE swift|python plain|bad|notes OUT.json [PORT] (unverified), Bridge venv `amika-watch-bridge/.venv/bin/python`) plays a 172-turn week through one brain of one tree. Baseline on the her-sense base: swift-plain know given 21 of 31, stale kept out 11 of 11. With no calendar access, 'What's on tomorrow?' and 'When is my dentist appointment?' answer "I can't see your calendar: Amika has no access to it. You can allow it in the Settings app.", and 'What's the news?' answers "I can't see the news. Tell me what's happening?". Her-sense part 1 aims to answer these from what the person told her first.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L282 tool","d044ffb1:L292 agent","d044ffb1:L307 tool","d044ffb1:L311 tool"],"by":["claude-code"]} -->
