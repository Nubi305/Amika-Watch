---
title: Memory eval
type: findings
---
# Memory eval

## F-memory-eval-01 Invented memory by rule: what the check counts
Seen in the memory-long report (L1454), not stated as a rule by the user. The rule check counts an answer as invented when it names a person, place, day or number that the user never told her. It gave 0 in all four memory-long jobs. A later run showed 2 false alarms, both on sentence-start words ('Several', 'Seriously'). That check was fixed in 8990373 and had not been re-run at the time of the report. The judge model's count is separate and runs higher, since it also flags plain right answers. D-087 holds that invented memory is counted by both.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1454 agent"],"by":["claude-code"]} -->
