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
