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
