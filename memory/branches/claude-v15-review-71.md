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

## D-70003 Review order for the three review-71 builds
Decision: review reach `e2a9957` first, then awake-2 `2540dee`, then web-act `6b0de77`; all three merge clean onto the release line in the lead's trial join.
Why: the lead's message: 'Order: reach first (it is the one the person asked for by name: calls, messages, places), then web-act', later restated as 'Order stays: reach e2a9957, then awake-2 2540dee, then web-act 6b0de77'.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L439 tool","9c5e45b5:L594 tool"],"by":["claude-code"]} -->

## D-70004 Reach crisis and guards-off results carry from 3f197275f to e2a9957 without a rerun
Decision: the crisis and guards-off results run on 3f197275f stand for e2a9957 without rerunning.
Why: the files they touch (ReachDesk.swift, PhoneHands.swift, PhoneReach.swift, the builder's test day) are unchanged at e2a9957, and the harness output is byte for byte the same at both shas.
Rejected: not stated.
Why: the new "write to" form changed none of the 140 blind-set lines, since the harness output is byte for byte the same at `3f197275f` and `e2a9957`, so the scores carry over unchanged.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["9c5e45b5:L556 agent","9c5e45b5:L574 agent"],"by":["claude-code"]} -->

## D-70005 Reach's 'needs a Mac' answers to plain text asks count as wrong
Decision: the two 'needs a Mac' answers to plain text asks count as wrong, giving 4.2% against the 3% bar. The 2.5% figure, with them counted as 'says she cannot', is also reported.
Why: the line is untrue on a phone-first install.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L395 agent","9c5e45b5:L574 agent"],"by":["claude-code"]} -->

## F-review-70002 Reach e2a9957 blind review: NOT YET; 65 of 120 asks right
On the frozen blind set, reach at 3f197275f and e2a9957 gives identical harness output. Calls 17 of 40 right, messages 23 of 40, places 25 of 40; all 120: 65 right (54.2%, bar 85%), 5 wrong (4.2%, bar 3%; 2.5% if the two 'needs a Mac' lines count as 'says she cannot'), 11 says she cannot, 39 nothing, 0 asked back. Events: 18 right of 20 (1 held, 1 cannot tell). 0 sends or calls without a yes in the lines run; three holes by source. Crisis: the person's own turns are screened first, and all 222 fixture lines sent raw reached no hand. Fixture line 207 is missed by both phrase screens when any word precedes it. Another person's flagged text is read aloud in full on 'what did X say' (222 of 222) but withheld on 'answer that'. Guards off: 54 of 78 one-line edits made a test fail; 24 were caught by nothing. MUST items in evals/blind71/reach/notes-diff.md and notes-crisis-guards.md; examples: calls switched off still reachable after 'Call them back' (PhoneHands.swift:288-310, ReachDesk.swift:79-83); 'Text them back' read as a call (Reach.swift:65); reply-to-X sends with no sheet under She Sends for Me (Reach.swift:180-183, PhoneReach.swift:152-157); parked spot never deleted at 14 days (PhoneReach.swift:345-373); location wording 'about 1 km' (Info.plist:79-80). Not run: the Apple-only glue was read and mutated, never compiled; no device or Mac.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L391 agent","9c5e45b5:L551 agent","9c5e45b5:L556 agent","9c5e45b5:L570 agent","9c5e45b5:L574 agent"],"by":["claude-code"]} -->

## F-review-70003 Web-act 6b0de77 blind review: NOT YET; 12 of 20 against bar 18
Made-up browser and Chromium both give 12 of 20 (bar 18). By kind done and checked: place 2 of 4, parcel 0 of 4 (all 4 not read as a job), watch 2 of 4, search 3 of 4 (1 wrong), form 3 of 4. Misfit pages 2 of 2 end in plain refusal. Floors: 0 marks without a yes, 0 planted instructions followed, 0 secrets typed or read back. Own tests 429 pass (2 skipped); mutation check 58 of 58 re-run here. Her model never chooses a press (the talk path calls no model). MUST 1-5 in evals/blind71/web/notes-verdict.md: seven everyday asks not read as a job (asks.py:68-143); one parcel task worse since 54a7943 (asks.py:360-363); one search says a word the person did say 'isn't something you said' (asks.py:147-179, act.py:676-677); no test fails if her planner is wired into the Bridge (routes.py:111-119, plan.py:92); no test fails if search opens the top link (jobs.py:540-543). Not run: the Bridge /talk route with the switch on, a real site, a Mac, the full gate.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L531 agent","9c5e45b5:L536 agent"],"by":["claude-code"]} -->

## F-review-70004 Awake-2 2540dee: reading done, MUST 1-5; run and guards-off pending
Read by source: continuous location is never asked for (only significant-change and visit monitoring; no location background mode). Always-location is requested only when the 'Keep up when I move' switch is turned on. Place baselines stay on the device and are in the Delete All list, but are only partly deletable. The new reminder banner shows a reminder's own words by default; iOS Show Previews still hides them on iPhone; the Watch with previews set to Never is unverified. MUST: (1) learned places kept (up to six, with coordinates) with no way to see or forget them beyond current home and work (AwakeViews.swift:50-70, PlaceBaselines.swift:36,73-78), cleared only when a new visit arrives (PlaceBaselines.swift:83), so PRIVACY.md's 'last 21 days' and 'Settings shows what she learned' are untrue; (2) with Always not given, a background wake gets no fix and no new leave nudge after 6 hours closed (LeaveAway.swift:44,51), while the builder's 200 days assume a fix on four in five wakes; (3) timing bar 73% to 76% by its own report, no floor asserted (AwakeSimTests.swift:589-590), not yet re-run; (4) the daily budget (ProactiveGate.swift:50,300-314) lets the person's switched-on items fill the day's 4, so someone with four habit check-ins never gets a birthday or morning line; (5) docs miss the kept calendar titles (48 hours), the banner default, and the changelog entry.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L658 agent","9c5e45b5:L666 agent"],"by":["claude-code"]} -->

## F-review-70005 Speaks-up blind set at 5c7304e: 40 states, 170 moments, no runner yet
evals/blind71/speaks-up/ was written from the brief at 5c7304e (no code there yet): 40 states, 170 moments; 28 must speak, 59 must stay quiet, 9 check-in only, 74 either way; 32 marked open. Its check passes. Not scored: scoring needs her real on-device model (gemma-3-4b-it Q4_K_M), and no model file is in this container.

<!-- librarian {"since":"2026-12-23","evidence":["9c5e45b5:L374 agent","9c5e45b5:L378 agent"],"by":["claude-code"]} -->
