---
title: Notes from branch claude/v15-desk-life
type: branch-notes
branch: claude/v15-desk-life
---
# Notes from branch `claude/v15-desk-life`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-98200 Mac desk: she lives on the screen (desk life)
Decision: On the Mac, the desk window is a transparent borderless window holding her whole figure. DeskLife (AmikaCore) picks where she stands, which clip plays and where she looks; AmikaMac/MacDeskLife.swift reads the screen, cursor, key idle time and full-screen state each frame and moves the window. She breathes, wanders along the bottom edge only after 10 s with no key (DeskLife.wanderAfterKeys), perches at an edge, looks at the cursor, steps aside when a window is dragged over her, bubbles new things, and sleeps when nobody is there. A click talks; a double-click opens the full window.
Why: the user's words, as quoted in docs/briefs/desk-life.md: "she's not just an application but she's actually on the screen, moving around maybe checking updates or messages or whatever, like a real companion or real assistant."
Rejected: the fixed-corner window with her face, last line and Talk button, which the brief calls "an app, not a presence".

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L42 tool","93c80850:L109 agent","93c80850:L122 agent","93c80850:L463 agent"],"by":["claude-code"]} -->

## D-98201 Desk care hold: a flagged turn starts it; a medical note alone does not
Decision: a turn's care notice starts or renews the Mac desk's care hold only when it has a crisis category (self_harm, distress, harm_to_others). A care notice with only the medical note, or none, is a clear turn (DeskCareHold.turn). A failed turn with no verdict was never screened, so it does not end the hold.
Why: the screen flags on its categories (Crisis.swift, CrisisCategory); the medical note has none. The no-verdict rule is the agent's own reason in its code comment (L443). Why for the medical-note rule beyond that: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L375 tool","93c80850:L382 agent","93c80850:L387 agent","93c80850:L443 agent"],"by":["claude-code"]} -->

## D-98202 Desk checks: which switches decide what she looks at
Decision: for the desk's updates check (DeskChecks in AmikaCore), Mail, Messages and Updates have desk life's own switches, off until the person turns them on. Calendar and Reminders follow the switches that already exist: the iPhone's Calendar context and the `reminders` line of AGENT.md (the Bridge holds the check to it).
Why: the agent's stated reason is that Calendar and Reminders follow switches that already exist. Why Mail, Messages and Updates are off by default: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L499 agent","93c80850:L500 agent"],"by":["claude-code"]} -->

## F-build-98200 A 2^53 Int shift fails the Watch lint (check_guards)
Tried: `1 << 53` in AmikaCore/Sources/AmikaCore/DeskLife.swift. check_guards failed with `[no_int_that_overflows_on_the_watch] AmikaCore/Sources/AmikaCore/DeskLife.swift:570: 1 << 53 (an Int shifted past 32 bits on the Watch: name a 64-bit type)`. Worked: the Double literal `0x1p53`, as AliveRandom.unit does (its comment: `1 << 53` is an Int, and the Watch's Int is 32 bits, where it is 0). The fix was to reuse AliveRandom instead of a new RNG.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L213 tool","93c80850:L219 agent","93c80850:L234 tool","93c80850:L241 tool"],"by":["claude-code"]} -->

## F-process-98200 Ids cited by the desk-life brief are not in the notes
`node .context-librarian/cli.mjs show D-27801 D-27803 R-27800` printed `no entry D-27801`, `no entry D-27803` and `no entry R-27800`. docs/briefs/desk-life.md cites them ("saved as D-27803"), and grep found the wording only in the brief. Use the brief's text, not those ids, until they are in the notes.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L57 tool","93c80850:L63 tool"],"by":["claude-code"]} -->
