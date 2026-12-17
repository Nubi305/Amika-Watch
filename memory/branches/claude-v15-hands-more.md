---
title: Notes from branch claude/v15-hands-more
type: branch-notes
branch: claude/v15-hands-more
---
# Notes from branch `claude/v15-hands-more`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2800 hands-more: shortcuts.run, health.read, contacts.read ask first; Shortcuts and Health are phone-only hands
Three AGENT.md tools, default ask first, enforced on the iPhone (agent_policy.py ENFORCED phone, AgentPolicy.enforcedPhone): shortcuts.run (HandsShortcuts, opens shortcuts://run-shortcut?name=, says opened never ran), health.read (HandsHealth, sleep/steps/heart rate read only, filed history is HandsHealth.historyLine with no numbers via PhoneHands.failedHistory), contacts.read (a compose order with a name uses compose + contacts.read; a number said aloud uses compose only). Hands.phoneOnly = [.shortcuts, .health]: the iPhone's hands take them even with the Mac as her mind (Hands.onPhone(_:macAway:intent:)). Watch voice timers/alarms already route to PhoneHands (D-272), not duplicated. Branch claude/v15-hands-more.
Why: The brief's defaults (ask first) and its deed rules: the Bridge has no Shortcuts or Health tool, so her brain must never

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
