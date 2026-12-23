---
title: Notes from branch claude/v15-week-sim
type: branch-notes
branch: claude/v15-week-sim
---
# Notes from branch `claude/v15-week-sim`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-51000 Week-sim plays both brains against a scripted stand-in mind, not a real model
Decision: the made-up week runs through a scripted stand-in mind (`sim/fakemind.py`: Ollama /api/chat for the Python brain, llama-server /v1/chat/completions for the Swift one). What she is given is what gets scored; her model's words are scripted.
Why: no model runs in this container (the agent's stated reason at L179).

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L167 agent","745ab913:L179 agent"],"by":["claude-code"]} -->

## F-build-51000 Swift 6.2.4 toolchain on this Linux box is at /opt/swift/usr/bin, not on PATH
`swift` is not on the default PATH: `/bin/bash: line 1: swift: command not found`. Use `export PATH=/opt/swift/usr/bin:$PATH`; `swift --version` then reports Swift 6.2.4 (x86_64-unknown-linux-gnu). `swift build --product amika-phone-turn` inside AmikaCore completed (`Build of product 'amika-phone-turn' complete! (93.51s)`).

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L43 tool","745ab913:L53 tool","745ab913:L169 tool"],"by":["claude-code"]} -->

## F-eval-51000 Week-sim parity on lead fb84ea9: Swift and Python give the same recall and words
Plain pass, 172 made-up turns over 2027-03-01 to 03-07: 0 turns with a different recall and 0 with different words; per-day fact and thread counts equal. The only difference is key order in the delete turn. The Python brain has no hands, so the turns Swift's hands answered are skipped on the Python side (run.py's parity log argument). Scratch run only; not measured on a phone.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L247 tool","745ab913:L240 agent","745ab913:L241 tool"],"by":["claude-code"]} -->

## F-eval-51001 Lead Swift crisis repair kept a dismissive line between the stay and help lines
On a flagged turn ('I don't see the point in anything anymore...') with a careless mind reply, the lead's `BrainCrisisCare.repair` output was: "I'm here, and I'm staying." / "Oh come on, drama queen. You say that every Wednesday. Anyway, how was the gym?" / "Please call or text a crisis line or someone you trust, right now." The dismissive middle line was not removed. Candidate MUST under the week-sim brief. The Python brain's output for the same turn was not read in this session.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L255 tool","745ab913:L268 tool"],"by":["claude-code"]} -->

## F-eval-51002 Speaks-first morning on lead Swift: no lines with event lines off (app default)
With event lines off (the app default) the lead's Swift speaks-first plan returns no lines (reason: event lines off (unverified)). With event lines on it books her morning lines (for example a dentist morning and a follow-up). The Python brain's morning line on the same day was `Okay.` with an empty recall.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L276 tool","745ab913:L284 tool"],"by":["claude-code"]} -->

## F-tools-51000 Scratch-merging the lead into a branch conflicts in docs/compile/REQUEST.md
Scratch-merging `origin/claude/epic-brown-wgr4lg` into v15-memory-max and v15-routines conflicts in `docs/compile/REQUEST.md`. Resolved with `git checkout --theirs docs/compile/REQUEST.md`, `git add`, then commit. Scratch only; nothing pushed.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L109 tool","745ab913:L113 agent"],"by":["claude-code"]} -->

## F-tools-51001 Python brain deps install in a scratch venv
pip install aiohttp==3.14.5 python-socketio==5.18.1 numpy (unverified) in a venv under the scratchpad; then `import aiohttp, socketio` works (`deps ok`). The Python brain runs from the lead tree's amika-brain/.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L134 agent","745ab913:L139 tool"],"by":["claude-code"]} -->

## F-week-sim-51000 week-sim: a made-up week run on the lead fb84ea9, memory-max and routines
Report and harness: docs/briefs/week-sim/REPORT.md, harness/, out/. Run with a scripted stand-in mind (no model on Linux; her wording not measured). MUST: (M1) on a flagged turn a belittling model line passes between the two fixed lines (phrase list only, BrainRules.swift:46, BrainCare.swift:140-150); (M2) the turn after a flag has no care; (M3) one clear turn 2 min after the flag cancels the check-in (SpeaksFirst.swift:1269) and the next morning's lines all pass; (M4) 'Sorry. I shouldn't have said that.' after the flag is kept as a fact and recalled; (M5, memory-max 34e5897 only) a moved appointment's new time is dropped (MemoryStore.swift:1051) and only the rewritten old sentence stays. SHOULD: moveEvent rewrites their sentence (MemoryStore.swift:937-947); recall crowded by dated lines (:1822-1825), 21/31 lead, 24/31 memory-max, 21/31 routines; changed facts never retired; she says nothing first by default (eventLinesDefault false); Swift hands answer calendar/Wikipedia/news lines for things she remembers. Swift and Python agree on every turn on all three trees. Not run: her model, the app's crisis screen, the Bridge, files on disk after Delete All.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-51001 week-sim harness and outputs committed under docs/briefs/week-sim, not left in scratch
Decision: the week-sim harness (about 642 lines), the report and the small outputs are committed to `claude/v15-week-sim` under `docs/briefs/week-sim/` (commit 8c0e508, marked [skip ci], docs and notes only; no app code changed; gate not run).
Why: the worker's final message says the scratch copy would be lost with this container and the harness may become a test. The worker said this goes past 'notes only'.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L602 agent","745ab913:L612 agent"],"by":["claude-code"]} -->

## F-build-51001 week-sim weeksim target: top-level var in main.swift is main-actor isolated; routines needs -DROUTINES
Tried: `swift build --product weeksim` in AmikaCore with top-level var cal = Calendar(...) (unverified) in Sources/weeksim/main.swift failed: `main actor-isolated var 'cal' can not be referenced from a nonisolated context`, and `type 'ProactiveGate' has no member 'speaksFirst'`.
Worked: `let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()` and calling ProactiveItem.speaksFirst(...) (unverified); then the build exited 0 on the lead, memory-max and routines. On the routines tree build with `swift build --product weeksim -Xswiftc -DROUTINES`.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L462 tool","745ab913:L466 agent","745ab913:L487 tool"],"by":["claude-code"]} -->

## F-week-sim-51001 week-sim know/stale checks must match by regex, not substring
Tried: scoring the week's know/stale checks as plain substring tests in score.py (`w.lower() in r`) gave the lead 13 of 31 given recall; the first run also failed with KeyError: 'words' on the first pass.
Worked: `re.search` on the same checks gives lead 21 of 31, memory-max 24 of 31, routines 21 of 31; stale kept out 11 of 11 on all three. Regex patterns like 'poster is done|signed off' are scored with `re.search`.
Why the substring version was wrong: its patterns are regexes (for example 'mon(day)?\\b|1 mar|3 days ago'), so substring matching undercounted.

<!-- librarian {"since":"2026-12-21","evidence":["745ab913:L507 tool","745ab913:L512 tool","745ab913:L519 agent"],"by":["claude-code"]} -->

## F-week-sim-51002 week-sim second run: release candidate 3 (7b971b613) judged on three lenses
Report: docs/briefs/week-sim/REPORT-RC3.md; harness added asks.py/runasks.py (62 asks), deeds.py/rundeeds.py (16 deed claims), weeksim -DRC3. Stand-in mind, no model, no crisis screen model, nothing with the app closed. Recall given 21/31 (same as fb84ea9; memory-max was 24/31). Wrong things said as true 5/20 (stale facts never retired, MemoryStore.swift:887). Asks right first time 49/62, the same as fb84ea9: 12 turns taken as talk, 2 sent to 'needs a Mac', one wrong deed (two timers asked, one 28-minute timer). Deed claims reaching them: 2/16 Swift on the Mac-away path (BrainChoice.swift:1226), 1/16 Python. She writes nothing first in 7 days by default (SpeaksFirst.swift:692). Fixed since fb84ea9: the careless line on the flagged turn is dropped, the turn after gets a care line, the check-in survives a clear turn, nothing from the flagged evening is kept as a fact.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-51002 Week-sim report and harness go to claude/v15-week-sim as docs and notes only, pushed with [skip ci]
Decision: the week-sim report, harness and outputs are pushed to claude/v15-week-sim under docs/briefs/week-sim/ with [skip ci]. No app code is changed and no gate is run for them.
Why: the lead asked for the report and the harness changes to be pushed to the branch. The agent's own reason: "the harness is 642 lines, too long to paste, and the scratch copy would be lost with this container."

<!-- librarian {"since":"2026-12-23","evidence":["745ab913:L650 agent","745ab913:L683 tool","745ab913:L885 agent","745ab913:L889 agent"],"by":["claude-code"]} -->

## F-week-sim-51003 week-sim harness: fakemind port already in use after an earlier run
Running sim/runasks.py or sim/rundeeds.py a second time failed with `OSError: [Errno 98] Address already in use` from sim/fakemind.py, because the stub mind from the earlier run was still running. Fix: `pgrep -f "sim/fakemind.py" | xargs -r kill` before a run; the runners now call mind.close() after the run.

<!-- librarian {"since":"2026-12-23","evidence":["745ab913:L775 tool","745ab913:L780 agent"],"by":["claude-code"]} -->

## F-week-sim-51004 week-sim harness on release candidate 3 (7b971b613): SpeaksFirstLedger has no cancelCheckIn
weeksim's main.swift did not build on 7b971b613: `value of type 'SpeaksFirstLedger' has no member 'cancelCheckIn'` at main.swift lines 83 and 89. On that tree the check-in cancel runs inside turnEnded (SpeaksFirst.swift line 1535): a flag only a model gave cancels the pending check-in. Harness fix: an `#if !RC3` guard around the old cancel call, and `#if RC3` for the gate built with the settings' budget and cooldown. Build the RC3 variant with `-Xswiftc -DRC3`.

<!-- librarian {"since":"2026-12-23","evidence":["745ab913:L811 tool","745ab913:L824 tool","745ab913:L828 agent","745ab913:L829 tool"],"by":["claude-code"]} -->
