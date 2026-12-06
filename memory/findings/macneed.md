---
title: Macneed
type: findings
---
# Macneed

## F-macneed-17700 MacNeed precision case: climate questions ("this time of year", season + weather words) are taken as .tools
Held-out stop-h1 "What's the weather like in Kyoto this time of year?" is a climate question, not a live lookup, but `MacNeed.of` returns `.tools`, so the route sends it to a paired Mac or says MacAway's line first with no Mac. The lead (2026-12-06): not urgent; fix with a closed list of frames (season / "this time of year" / "in spring" etc. beside weather words = talk) next time MacNeedTalk is touched (D-431: enumerate what it takes). Weather as a live ask stays MacNeed .tools.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
