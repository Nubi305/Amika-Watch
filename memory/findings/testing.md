---
title: Testing
type: findings
---
# Testing

## F-testing-48000 Deed-rule replays skip the brain's order of checks, so they miss life-question skips
Seen on 2026-12-06. The offline replays of the deed rule call the rule directly and never go through the brain's order of checks, so they missed the life-question skip described in the deed-care finding. The assistant's view: true-word's 450-case blind review likely has the same blind spot. Not yet changed; the fix choice is open with the lead.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11816 agent"],"by":["claude-code"]} -->
