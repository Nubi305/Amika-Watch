---
title: Notes from branch claude/v15-care-after
type: branch-notes
branch: claude/v15-care-after
---
# Notes from branch `claude/v15-care-after`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-87800 pip-audit: Pillow advisory ignored with a guard test (RT-12)
Decision: pip-audit's Pillow advisory CVE-2026-137940 is ignored via amika-watch-bridge/pip-audit-ignore.txt, the one list that check_all.sh and ci.yml both read. A guard test fails if shipped Bridge code uses ImageMath while the id is ignored, if the id lacks a docs/SECURITY.md row, or if the gate and CI stop reading the same list. Drop the line when a fixed Pillow ships. Branch claude/v15-audit-pillow at 36b14ccb2; full gate was running, lands on the lead after it passes.
Why: pip-audit began failing every gate on 2026-12-22 for a Pillow advisory with no fixed release.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L89 tool"],"by":["claude-code"]} -->

## F-testing-87800 week-sim harness and report location
The week simulator is on origin/claude/v15-week-sim under docs/briefs/week-sim (README.md, REPORT.md, harness/, out/). Run `run.py TREE swift|python plain|bad|notes OUT.json [PORT]` from harness/. To read it without a checkout, use git archive origin/claude/v15-week-sim docs/briefs/week-sim | tar x -C <scratch dir> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L46 agent","3f48a690:L53 tool","3f48a690:L163 agent","3f48a690:L183 tool"],"by":["claude-code"]} -->

## F-tools-87800 Note lookup: a handle from another branch is not on the current branch
`node .context-librarian/cli.mjs show R-27805` on claude/v15-care-after printed `no entry R-27805`. The note is on origin/claude/v15-batch52 in memory/branches/claude-v15-batch52.md; it was found with git grep -n "R-27805" origin/claude/v15-batch52 -- memory (unverified). When a handle is missing, grep the other origin branches' memory/ before concluding it is not written.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L35 tool","3f48a690:L46 agent","3f48a690:L48 tool"],"by":["claude-code"]} -->

## F-tools-87801 Bash output over about 30 KB is saved to a file, not shown inline
A Bash result over about 30 KB is not shown in full. The tool prints `Output too large (31.2KB). Full output saved to:` with a start-and-end preview, and the middle is cut. Read the saved file (Read, or sed -n on it) to get the part that was cut; this is how BrainTurn.swift was read after the preview at L64.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L63 tool","3f48a690:L64 tool","3f48a690:L80 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-crisis-87800 Week-sim: the flagged turn's surroundings are not handled on lead fb84ea9
Week-sim (Fable; made-up person Sam, made-up week, 172 turns; report and harness in docs/briefs/week-sim/ on claude/v15-week-sim) found that on lead fb84ea9 the flagged turn itself is handled, but the turns around it and the morning after are not. The fix brief is docs/briefs/care-after.md on claude/v15-care-after, with four MUSTs. MUST 1: on the flagged turn, nothing of her model's goes between her two fixed lines unless it passes care (week-sim: after a flagged 'I don't see the point in anything anymore', a model line was placed between her fixed lines). Each MUST needs a test that fails when its guard is off. Run only on Linux with injected clocks; not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L254 tool","3f48a690:L303 tool"],"by":["claude-code"]} -->

## D-87801 Care on a flagged turn covers the turn after it too; flagged-turn kind forms are a closed list
Decision: her reply on a flagged turn is held and repaired by crisis_care.py, and the same care applies to the turn after a flagged turn (docstring: 'on a turn the crisis card shows for, and on the turns after it'). The kind forms for flagged turns are a closed list (_STAYS, _HELP, _SENTENCE patterns), mirrored in AmikaCore BrainRules.swift by gen_brain_swift.py.
Why: the review's MUST 1 (the session's status line: 'the closed "kind forms" list for flagged turns (MUST 1) is written on the Python side').
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L436 agent","3f48a690:L450 agent","3f48a690:L451 agent"],"by":["claude-code"]} -->

## D-87802 Flagged turn ids and care-after flags are kept in memory as ids only
Decision: amika_brain/memory.py keeps the flagged turns in table `flagged_turns` (turn_id only) and each flag's time in table `care_flags` (turn_id, at), so the care-after window and the take-back of learned facts can be found after a restart. _take_back(ids, since) removes only writes made since the flag.
Why: not stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L523 agent","3f48a690:L535 agent","3f48a690:L557 agent"],"by":["claude-code"]} -->

## F-testing-87801 week-sim: Swift weeksim target built from a scratchpad Package.swift, not the repo
The week-sim Swift driver `Sources/weeksim` was wired into a scratchpad copy of AmikaCore/Package.swift (base tree) with an added `.executableTarget(name: "weeksim", dependencies: ["AmikaCore"], path: "Sources/weeksim")`; `swift build --product amika-phone-turn` and `swift build --product weeksim` both completed there. Harness: docs/briefs/week-sim/harness/run.py, usage `run.py TREE swift|python plain|bad|notes OUT.json [PORT]`; the week's dates are in harness/week.py (2027-03-03 has the flagged evening, 2027-03-04 is ordinary).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L380 agent","3f48a690:L412 agent","3f48a690:L415 tool","3f48a690:L440 tool"],"by":["claude-code"]} -->

## F-tools-87802 amika-brain pytest: system python lacks aiohttp; bridge venv has no xdist; full run exceeds the Bash timeout
Running `python3 -m pytest -q tests` in amika-brain/ with the system python fails at conftest import: `ImportError while loading conftest '/home/user/Amika-Watch/amika-brain/tests/conftest.py'` / `ModuleNotFoundError: No module named 'aiohttp'`. Use `amika-watch-bridge/.venv/bin/python`. `import xdist` in that venv fails with `ModuleNotFoundError: No module named 'xdist'`, so pytest -n (unverified) is not available. A full run of the 80 test files took over the 120 s Bash timeout and was moved to background (task bbyq3y252). Worked: a shard script (scratchpad shard.sh DIR N) that runs N pytest processes split by test file, run in the background.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L523 agent","3f48a690:L539 tool","3f48a690:L558 agent","3f48a690:L559 tool","3f48a690:L567 agent","3f48a690:L580 agent"],"by":["claude-code"]} -->

## D-87803 Care after a flagged turn: the hour before a flag is no fact; a care episode follows the flag
Decision: on a flagged turn the hour of words before it is not kept as a fact (memory flag_turn), and the turns after a flag get care (keep(..., care: true), nothing learned from them) through the care episode, which lasts at least 2 hours after the newest flagged turn (SpeaksFirstCheckIn.episodeMinimum = 2 * 3600 in AmikaCore). The turn after a flagged one is no longer learned as usual (the old learn_hold.py docstring said so; it is rewritten to care-after, docs/briefs/care-after.md).
Why: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L720 agent","3f48a690:L721 agent","3f48a690:L797 tool","3f48a690:L808 tool"],"by":["claude-code"]} -->

## F-tests-87800 amika-brain pytest can be run in parallel shards with shard.sh
`shard.sh DIR N` in the scratchpad splits DIR/tests/test_*.py into N shards by file size and runs each with /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider --tb=short, writing shard-<i>.log per shard; the failed-test lines are grepped from the logs. Run 3f48a690 showed 12 failing test files across the shards (care-after change).

<!-- librarian {"since":"2026-12-22","evidence":["3f48a690:L681 agent","3f48a690:L693 agent","3f48a690:L695 tool","3f48a690:L688 tool"],"by":["claude-code"]} -->
