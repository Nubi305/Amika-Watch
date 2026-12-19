---
title: Soul
type: findings
---
# Soul

## F-soul-75400 calendar.add is enforced nowhere
`calendar.add` is in neither `enforcedMac` nor `enforcedPhone` (the fixture `enforced` block in `agent_cases.json` lists only the Mac's 8 and the phone's 4 tools). It is hidden from both apps' Settings on `claude/v15-soul`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2012 tool","7cf8833f:L1922 tool"],"by":["claude-code"]} -->

## F-soul-75401 Mac brain sees only the backstop crisis mark for soul edits
On `claude/v15-soul` the Mac brain sees only the backstop crisis mark, not the Bridge's full crisis verdict. Soul edits are refused on that mark plus the crisis topics in the protected list. This is the lead's review item 10, still partly open; see `docs/briefs/soul-status.md`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2148 agent","7cf8833f:L2156 agent"],"by":["claude-code"]} -->
