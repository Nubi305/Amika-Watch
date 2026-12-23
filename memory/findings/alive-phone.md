---
title: Alive phone
type: findings
---
# Alive phone

## F-alive-phone-41700 The 'she's alive' journey is AliveJourneyUITests; crash-storm's stability.yml must list it
AmikaPhoneUITests/AliveJourneyUITests.testShesAlive reads only what a Release build shows (no DEBUG probe) and prints STORM-ALIVE <step> ok|FAIL <s> lines. crash-storm's stability.yml (on claude/v15-crash-storm, not this branch) runs only classes it names with -only-testing; it needs -only-testing:AmikaPhoneUITests/AliveJourneyUITests added by crash-storm or the lead.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
