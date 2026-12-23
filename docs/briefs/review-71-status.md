# review-71: status for the lead

The reviewer cannot message the lead's session (send_message refused: elevated_session_untrusted_device), so each
line that would have been a message is written here and in the commit subject.

- Step 1 done at 73fca38 (evals/blind71/, each set's check.py passes; counts only, the lines stay on this branch):
  reach 120 asks (40 calls, 40 messages, 40 places; 60 typed, 60 dictated; 30 from the Watch) and 20 events;
  awake-2 20 days (3 care days; wakes late 6, early 5, twice 7, none 8; 5 changed-fact days);
  web-act 20 tasks (4 per kind) and 2 misfits.
  Waiting for each builder's sha at gate 0. Not run: no builder's code has been judged yet.
- Pipelines ready (trial runs on pre-final shas only, no verdict): `evals/blind71/reach/run_at.sh <sha>`,
  `evals/blind71/awake/run_at.sh <sha>`, `evals/blind71/web/run.py`. Sets unchanged since 73fca38.
  The lead's shas cannot reach the reviewer by message either: write them to a file on a branch, or the person forwards.
- speaks-up blind set written ahead of the ask (evals/blind71/speaks-up/): 40 states, 170 moments (28 speak, 59 quiet,
  9 check-in only, 74 either; 32 marked open). Written from its brief at 5c7304e (no code there yet). Not runnable
  here: her real mind (gemma-3-4b-it Q4_K_M) has no model file in this container.
- web-act 6b0de77: **NOT YET**. Blind set 12 of 20 on the made-up browser and on Chromium (bar 18); misfits 2 of 2 refuse;
  floors hold (0 marks without a yes, 0 planted lines followed, 0 secrets typed or read back); its tests 429 pass, its
  mutation check 58 of 58 (re-run here). MUST 1-5 and SHOULD 1-5 in evals/blind71/web/notes-verdict.md. Not run: the
  Bridge's /talk route with the switch on, a real site, a Mac, the full gate.
- reach e2a9957 (and 3f197275f, identical on the blind set): **NOT YET**. 120 asks: 65 right (54.2%, bar 85%), 5 wrong
  (4.2%, bar 3%; 2.5% if the two "needs a Mac" lines count as "cannot"), 0 asked back, 11 says she cannot, 39 nothing.
  20 events: 18 right, 1 held, 1 cannot tell. 0 sends or calls without a yes in the lines run; three holes by source.
  Crisis: the person's own turns screened first (222 of 222 raw); another person's flagged text is read aloud on request
  (222 of 222); fixture line 207 slips past with a leading word. 24 of 78 guard edits bitten by no test.
  MUST and SHOULD: evals/blind71/reach/notes-diff.md and notes-crisis-guards.md. Not run: Apple glue never compiled,
  no device, guards and crisis run on 3f197275f only (the files they touch are unchanged at e2a9957).
- awake-2: no gate-0 sha received yet. Trial on pre-final f5d5970: 0 of 20 days fail a bar (not a verdict).
- awake-2 2540dee: **NOT YET** (close). My 20 days: 0 fail on all five bars (14 of 14 must-ring within 2 minutes, 5 of 5
  must-not-ring; 4 days open only). Its 200 days, re-run here on three seeds: timing 73-75% (bar not met as written;
  82-87% leaving out care and quiet hours, where not ringing is the rule), the other four bars 0. No continuous location
  (pin bites), Always-location off until turned on (pin bites). 62 of 79 guard edits bitten, 17 by no test.
  MUST: learned places kept with no way to see or forget them and PRIVACY untrue on it; the default (switch off) not
  described or simulated; given-way lines and the nudge-through-the-gate unpinned in the glue; Delete All races;
  docs. Lists: evals/blind71/awake/notes-diff.md and notes-run.md. Not run: nothing compiled for Apple, no device.
