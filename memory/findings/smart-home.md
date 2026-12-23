---
title: Smart home
type: findings
---
# Smart home

## F-smart-home-4200 Swift home-ask vectors go stale when home_ask.py changes
After changing amika-watch-bridge/bridge/home_ask.py, the Python test `tests/test_home_ask.py::test_the_swift_vectors_are_current` fails with `home_ask_vectors.json is behind bridge/home_ask.py: run python tools/gen_home_vectors.py`. Fix: from amika-watch-bridge/, run `.venv/bin/python tools/gen_home_vectors.py`, which rewrites AmikaCore/Tests/AmikaCoreTests/Fixtures/home_ask_vectors.json; then the test passes.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1153 tool","e43d8c98:L1195 tool"],"by":["claude-code"]} -->

## F-smart-home-4201 Review-54's 38 talk lines are on no branch
The review-54 reviewer's 38 talk lines are not on any remote branch (git grep over the remote branches and the librarian search for 'unlock my potential' found nothing). Only the 7 lines quoted in the review exist in the repo. Until the reviewer sends the set, the 38 are not measured.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1073 agent","e43d8c98:L1075 tool","e43d8c98:L1078 agent"],"by":["claude-code"]} -->

## F-smart-home-4202 Python home_ask.py: unpacking re.compile into four names fails
`_DEVICE, _ROOM, _NOT_OWNED, _CLAUSE = re.compile(CLAUSE, re.I)` raised `TypeError: cannot unpack non-iterable re.Pattern object` at import. Correct form: unpack a generator of compiled patterns for the first three, then compile CLAUSE separately.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L1964 tool","e43d8c98:L1967 agent"],"by":["claude-code"]} -->

## F-smart-home-4203 Home clause filter refuses real device names
The clause filter (HomeAsk.swift:74 and CLAUSE in home_ask.py) refuses real device names: 'turn off the can lights' returns nil although 'Can Lights' is a device, and "Will's Lamp" would be refused too. A target that exactly matches one of the home's names must pass. Reviewer's SHOULD on 159ef2c; vectors needed in both ports. Not yet fixed.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2415 tool"],"by":["claude-code"]} -->
