---
title: Bridge tests
type: findings
---
# Bridge tests

## F-bridge-tests-01 Bridge pytest needs requirements-dev.txt after a merge
Finding: after merging the lead, pytest collection failed with "ModuleNotFoundError: No module named 'segno'" (bridge/pairing.py), after earlier 'No module named cryptography' and 'numpy'. Fix: .venv/bin/pip install -q -r requirements-dev.txt; then 701 passed.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L384 tool","a6386375:L387 tool","a6386375:L983 tool","a6386375:L986 tool"],"by":["claude-code"]} -->
