---
title: Notes from branch claude/v15-review-71
type: branch-notes
branch: claude/v15-review-71
---
# Notes from branch `claude/v15-review-71`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-eval-70000 review-71 blind set frozen at 73fca38; pre-final trial numbers
review-71 step 1: blind set frozen at 73fca38 in evals/blind71; status in docs/briefs/review-71-status.md. Trials ran on pre-final shas only, so these are not final: reach 66 of 120 right, awake 0 of 20 days fail, web 13 of 20. Steps 2-4 run on each builder's gate-0 sha once it is posted. send_message to the lead was refused from this cloud session, so the status went in the file.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-70000 Review-71 scores the builders' final shas only; earlier trials are not verdicts
Decision: the reviewer ran its blind-set pipelines on pre-final shas (reach 3f19727, awake-2 f5d5970, web 54a7943) as trials only, and gives a verdict only on each builder's final gate-0 sha (reach final is 3f197275f).
Why: the builders' final shas had not arrived yet; the trials were run so the pipelines could be checked.
Rejected: not stated.
Why: the reach trial on `3f19727` is not a verdict yet, because these checks are still to do: the 11 call and place events and the Watch and Apple-only ends (to be read from source), the crisis fixture through the new readers, turning each guard off, and the whole-diff read.
Why: reach's final sha `3f197275f` is the same commit as the trial `3f19727`, so the trial's 66 right of 120 stands as the machine score for the verdict. awake-2 and web-act are not at gate 0 yet, so their trials (awake-2 `f5d5970`) are not verdicts.
Why: the builders' gate-0 shas have to reach the reviewer through the lead or a file on a branch, because messages between the sessions are blocked and the lead's shas likely cannot arrive by message either.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["9c5e45b5:L229 agent","9c5e45b5:L245 agent","9c5e45b5:L269 agent","9c5e45b5:L321 agent"],"by":["claude-code"]} -->

## D-70001 Checkpoint: --next flags before the summary text
Decision: write the checkpoint with --next flags first and the summary text last.
Why: the call with the summary first printed usage text and saved nothing (L255); the reordered call saved (L266).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L255 tool","9c5e45b5:L265 agent","9c5e45b5:L266 tool"],"by":["claude-code"]} -->

## D-70002 speaks-up owns what her own first lines say; D-27851 reopens D-2233
Decision (lead, relayed to the reviewer): speaks-up (claude/v15-speaks-up) owns what her own first lines say and whether; D-27851 reopens D-2233, so her lines about what the person told her come back on by default. awake-2 keeps delivery, and its 20 days stay valid for delivery. The lead asks for 40 blind states for speaks-up once it has a sha; her real mind judges, with the harness in AmikaCore/PhoneEval.
Why: the lead's cross-session message.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L301 tool"],"by":["claude-code"]} -->

## F-review-70000 Reach trial on 3f19727 (not a verdict): 66 of 120 right, 3 wrong
Trial on reach's unfinished commit 3f19727: 66 of 120 asks right (55%, bar 85%), 3 wrong (2.5%, bar 3%), 0 sends or calls without a yes. 39 asks got no action, mostly indirect call asks, who-called questions, follow-ups and typo'd place asks. Two plain text asks were answered 'needs a Mac' and are to be read at the verdict. Four expectations (m32, e07, m09, p30) are open to argument.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L229 agent"],"by":["claude-code"]} -->

## F-review-70001 Awake-2 trial on f5d5970 (not a verdict): no day fails the five bars
Trial on awake-2's unfinished commit f5d5970 over the reviewer's 20 days: none fail the five bars; all 14 must-ring nudges post within 2 minutes; all 5 must-not-ring stay silent; 16 pass and 4 are open where the brief does not say what is right. Switching each of the three guards off in the harness makes days fail (production source not yet checked). Weak spots: only one kept line rings in the days, so posting when right is barely tested; the days and the builder's 200 assume Always-location is on, and the default (off) is untested.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L269 agent"],"by":["claude-code"]} -->

## F-tools-70000 Checkpoint: the summary text must come after the --next flags
Tried: a checkpoint call with the summary text first and --next after it. It printed only the usage line `checkpoint [--next STEP]... [--session ID] [--file FILE] [--json] <summary...|->` and no 'Checkpoint saved' line. With --next first and the summary last, it saved ('Checkpoint saved: the last step and next steps are kept for this session's own brief').

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L254 agent","9c5e45b5:L255 tool","9c5e45b5:L260 tool","9c5e45b5:L265 agent","9c5e45b5:L266 tool"],"by":["claude-code"]} -->

## F-tools-70001 Lead messages reach this session through ReadNotifications; status goes to a file
A cross-session message from the lead arrived through ReadNotifications, not through the blocked send path. Earlier the reviewer found it could not send_message to the lead, so its status is written to docs/briefs/review-71-status.md on claude/v15-review-71. The lead cannot message the reviewer and reads the reviewer's final text, not the branch file.
Corrected 2026-12-23 by the self-check (L301); it said: "A cross-session message from the lead arrived through ReadNotifications, not through the blocked send path. Earlier the reviewer found it could not send_message to the lead, so its status is written to docs/briefs/review-71-status.md on cl…"

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["9c5e45b5:L229 agent","9c5e45b5:L299 agent","9c5e45b5:L301 tool","9c5e45b5:L321 agent"],"by":["claude-code"]} -->
