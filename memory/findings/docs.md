---
title: Docs
type: findings
---
# Docs

## F-docs-4000 KNOWN_ISSUES lives at docs/KNOWN_ISSUES.md, not the repo root
Tried: head -30 KNOWN_ISSUES.md from the repo root. Error: 'head: cannot open 'KNOWN_ISSUES.md' for reading: No such file or directory'. The file is docs/KNOWN_ISSUES.md.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3232 tool","e1102fb4:L3236 tool"],"by":["claude-code"]} -->
