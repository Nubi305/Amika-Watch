---
title: Proactive
type: findings
---
# Proactive

## F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
heart-b 86a9451 merged into the lead. Event-sequence probe (exhaustive depth 5/7 plus 60-150k random runs, 4 time zones): 0 sends with Health Context off, 0 double check-ins with a steady clock. A Watch clock set back 30-60 s inside the wait can still show two (Moments.swift:238 compares wall times; MomentsWatch.swift:172 can move the ledger backwards). Source: docs/reviews/v15-heart-r6.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->
