---
title: Notes from branch claude/v15-smart-home
type: branch-notes
branch: claude/v15-smart-home
---
# Notes from branch `claude/v15-smart-home`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-4200 smart-home: AGENT.md defaults for the Apple Home tools
Decision: `home.read` defaults to ask first and `home.control` defaults to off. Registered in AgentPolicy.swift, agent_policy.py and agent_gate.py, and the Swift and Python tests expect those defaults.
Why: the brief says read-only by default, with control tools hidden until the person opts in (docs/briefs/smart-home.md, from the research idea #11).

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L379 agent","e43d8c98:L442 agent"],"by":["claude-code"]} -->

## D-4201 smart-home: writes count as done only after read-back
Decision: a home write is reported done only after iOS reads it back. An unconfirmed write is a failure, never said as done. Locks and doors always need explicit confirmation, and she never unlocks on her own or during a care episode.
Why: the brief: "write_unconfirmed, and unconfirmed counts as a failure. She never says a light is off unless iOS read it back off."

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L33 tool"],"by":["claude-code"]} -->

## D-4202 smart-home: thermostat match tolerance 0.6 °C
Decision: a thermostat reading counts as the target when it is within 0.6 °C (was 0.3 °C).
Why: the agent's comment at the change: "a thermostat keeps its own step (0.5 °C)", so 0.3 would never match a reading at one step.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L331 agent"],"by":["claude-code"]} -->

## D-4203 smart-home: Swift home asks are held to Python by generated vectors
Decision: bridge/home_ask.py is the source of truth. tools/gen_home_vectors.py writes AmikaCore/Tests/AmikaCoreTests/Fixtures/home_ask_vectors.json, and HomeAsk.swift is tested against it.
Why: the same pattern as place-remind's gen_place_remind_vectors.py (L172-L173) and the soul fixtures.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L296 agent","e43d8c98:L297 agent","e43d8c98:L451 agent"],"by":["claude-code"]} -->

## F-parity-4200 The Python bridge has no straight() helper; the apostrophe table is copied
Tried: `grep -n "^def straight" bridge/*.py` in amika-watch-bridge found nothing. `straight` lives in amika-brain/amika_brain/memory.py (line 92). Worked: place_remind.py copies its marks table as `_MARKS`, and home_ask.py does the same.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L246 agent","e43d8c98:L251 agent","e43d8c98:L253 tool"],"by":["claude-code"]} -->
