---
title: Notes from branch claude/v15-alive-phone
type: branch-notes
branch: claude/v15-alive-phone
---
# Notes from branch `claude/v15-alive-phone`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-41700 alive-phone: Home's wander runs in both layouts; full body stays off by default; UI tests at rest unless -AmikaWander
alive-phone step 1 (d90e38d): HomeWander moves her along her band in the full-body layout (below her words) and the bust layout (behind the words over her lower part); no band when her words sit beside her or at the accessibility text sizes. FullBodySwitch.defaultOn stays false. Existing UI tests keep her at rest unless they pass -AmikaWander. Rejected: flipping the full-body default in this step.
Why: Turning the full body on by default would move PhoneHomeUITests' bust layout checks; that default is the lead's and the

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41701 alive-phone: the greeting on open is an answer, not an unprompted line
alive-phone step 2 (c0e4eba): OpenGreeting spends none of the proactive budget (D-27809). It is held by the care episode, quiet hours, a running turn and a 20-minute gap after her last greeting or the last Chat line. Her mind writes the line through its raw model stream on the aside chain, so nothing goes to her memory or history. The line is cleaned and phrase-screened; otherwise a rule-built line is used. Speaking is skipped under -AmikaUITest.
Why: The brief: opening the app counts as the person's prompt.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
