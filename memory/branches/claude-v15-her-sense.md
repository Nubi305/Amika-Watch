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

## D-28700 Hands answer calendar and who-is questions from her own memory first
Decision: when a person asks about their calendar or who someone is, the hands answer from their own words in her memory first (quoted whole, with the day and clock time), and only then say she can't see the calendar.
Why: her-sense brief part 1 (`docs/briefs/her-sense.md`): before a hand says she can't see it, she says what they told her. The week replay then showed "You told me Friday at 10am. I can't see your calendar to check."

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L451 tool","d044ffb1:L627 tool"],"by":["claude-code"]} -->

## D-28701 A spoken Forget that names a thing takes only what they said of that thing
Decision: "Forget what I said about wanting to bake bread" removes the sentences about that thing from her facts, threads, history and transcript, and nothing else. A Forget with no named thing keeps the old rule.
Why: her-sense brief part 1. The old rule took the thread spoken of last, whatever it was, and left the sentence they named (comment in ForgetTopic.swift, L561).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L561 agent","d044ffb1:L572 agent"],"by":["claude-code"]} -->

## D-28702 "What happened with the poster?" about their own news is theirs, not the news
Decision: in deed_care.py, a question about what happened with something they told her (the poster, their dentist) is answered from their words, not treated as a news question.
Why: her-sense brief part 1; the week replay showed her answering "Okay." to it (L627). The HAPPENED rule in deed_care.py (L599) carries the comment.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L599 agent","d044ffb1:L627 tool"],"by":["claude-code"]} -->

## F-build-28700 AmikaCore: a ForgetRow text is optional; comparing it to a String fails
Tried: `where !going.contains(row.text)` in AmikaCore/Sources/AmikaCore/ForgetTopic.swift failed `swift build` with: `value of optional type 'String?' must be unwrapped to a value of type 'String'`. Worked: `where !going.contains(row.text ?? "")`. The text is nil for a crisis-flagged turn.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L565 tool","d044ffb1:L572 agent"],"by":["claude-code"]} -->

## F-build-28701 HandsMemory.swift: a second `people` binding redeclares the name
Tried: `let people = try? store.people()` next to an existing `people` in AmikaCore/Sources/AmikaCore/HandsMemory.swift failed with `invalid redeclaration of 'people'` (HandsMemory.swift:56). Worked: bind the store's list as `let known = try? store.people()` and use `known` in the map.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L636 tool","d044ffb1:L649 agent"],"by":["claude-code"]} -->

## F-build-28702 deed_care.py edits must be regenerated into BrainDeedRules.swift
After editing amika-brain/amika_brain/deed_care.py run `python amika-brain/tools/gen_deed_swift.py` to write AmikaCore/Sources/AmikaCore/BrainDeedRules.swift. `gen_deed_swift.py --check` exits 1 when the Swift file is behind.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L600 tool"],"by":["claude-code"]} -->

## F-tests-28700 Python deed, follow-up and memory tests run in about 22 s from the bridge venv
Command: `cd amika-brain && ../amika-watch-bridge/.venv/bin/python -m pytest -q tests/test_deed_care.py tests/test_follow_up.py tests/test_memory*.py` gave `1217 passed in 22.31s` (L600).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L600 tool"],"by":["claude-code"]} -->

## D-28703 Her own lines about their events are on by default again
SpeaksFirstPlan.eventLinesDefault = true, pinned by SpeaksFirstOffTests. The one control is the daily number (0 to 12, 4 at first). A thing is named only when its last word is on a closed list (SpeaksFirstThings.swift eventHeads/pairedHeads); clauses, objects, names and things over days are refused, so silence rather than a broken line. No line in a care episode, none up to the first morning slot 8 h or more after a flag (eventLinesWait), none from a key a flagged turn holds, none for a finished, quit or cancelled thing. Rejected: a wider reader of free talk (each blind set before found a new harm class).
Why: docs/briefs/her-sense.md part 2 (R-27802, R-27803, D-27809) replaces F-rules-01's closing after round 7

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-28704 Hands answer from quoted memory, written by code
HandsMemory.swift, HandsMemoryCalendar.swift: before a hand says it cannot see the calendar or looks a name up, it quotes what they told her. Written by code, not her model. A person, pet or thing they told her about is never looked up on the web; an explicit 'on Wikipedia' ask keeps back only persons and pets. Low moments, flagged rows and rows that read as orders are never quoted. The Python brain has no hands.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-her-sense-28700 A Forget by topic must also leave the talk's own history
In Swift 'Forget what I said about X' took the memory rows but the session history still gave her next prompt the sentence; the week-sim did not show it, HerSenseTurnTests did. ForgetSpoken.dropTopics (BrainTurn.swift, after memory.keep) is brain.py _drop_forgotten. And the filter 'CoreTests' matches the whole AmikaCoreTests module in swift test --filter.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-her-sense-28701 her-sense at 887553311: gate exit 0, week-sim results
Full gate exit 0 on 887553311 (lead 5ffe331cd merged). week-sim: every hands miss of the brief fixed; recall 21/31 and 27/45, stale 11/11 and 16/17, false lines stopped 7 of 14 and 7 of 20, all the same as the base. Her own lines on: across the week one line rings (Fri: the dentist appointment, after it was moved), none broken. Not measured: the apps' compile (Compile queued), a real iPhone, her real model, phone-eval's blind sets on the new line builder.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-tests-28701 #expect with a throwing call still fails with try in front; bind the call to a let first
Tried: #expect(try !texts(s).contains("flight") && texts(s).contains("galway"), ...) (unverified) in AmikaCore/Tests/AmikaCoreTests/HandsMemoryTests.swift failed the Swift build with `macro expansion #expect:1:211: error: call can throw, but it is executed in a non-throwing autoclosure`. Worked: put `let left = try texts(s)` on its own line, then #expect(!left.contains("flight") && left.contains("galway"), ...) (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1044 agent","d044ffb1:L1074 tool","d044ffb1:L1083 agent"],"by":["claude-code"]} -->
