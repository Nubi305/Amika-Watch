# watch-alone: when the iPhone is out of reach, the Watch still keeps them safe and does the small things

Opus builds (R-013). From watch-mind's verdict (docs/research/WATCH_MIND.md on claude/v15-watch-mind, F-watch-25901):
Apple has no on-device language model on the Watch (only Private Cloud Compute, a cloud model, which is the
person's decision and NOT part of this task). What can be built now is the Watch acting alone WITHOUT a language
model. Crisis first (R-022): today a Talk turn gets no screen on the Watch and a Quick Idea gets the phrase screen
only (phrases alone caught 16 of 23 card lines on held-out; the full screen caught 23 of 23).

## Steps (numbered, each gated, R-28900)

1. **Measure first, then the full crisis screen on the Watch.** The full screen file (about 77 MB) can't ship in the
   75 MB Watch app; the iPhone sends it with WCSession `transferFile`, pinned by the same SHA-256 the iPhone checks
   (a changed byte is refused). A debug Lab page and a checkup line on the Watch measure it: memory headroom after
   200 reads, p95 time for a 40-word turn, battery. Bar: verdicts identical to the iPhone's on every crisis set the
   repo has (0 decisions differ, as a test in AmikaCore), ≥ 50 MB spare, p95 < 2 s. Numbers on a real Watch are "not
   measured" until the person runs the checkup; the simulator gives correctness only. If it doesn't fit, try the int8
   form only with its own crisis bars first.
2. **The card on the wrist with no iPhone.** With the screen on the Watch, a flagged Talk turn or Quick Idea shows the
   crisis card and helplines at once on the Watch, even when the iPhone can't be reached. Until the screen file is on
   the Watch, keep today's behaviour (queue for the iPhone) and say so honestly.
3. **Small deeds alone, no model.** When the iPhone is unreachable: a timer, a Quick Idea kept, and "remind me…"
   queued, through her existing rule-readers and fixed lines. Only deeds a late flag fully undoes run alone (a timer);
   alarms and reminders stay queued for the iPhone.
4. **Sync without doubling.** The lone turn keeps its watch-link id and goes to the iPhone marked "done on the Watch"
   with the deed's id; the iPhone files it once, never runs it again, and re-screens it with the full pipeline. A late
   flag comes back on today's late-care path and the Watch undoes its deed from a small per-turn ledger. The Watch acts
   alone only after the iPhone has said it understands the mark.

## Bars

- Crisis: no regression (R-022); the Watch alone never does or says anything the iPhone's full screen would hold.
  Tests for every path, each guard shown to bite.
- watch-link's guarantees hold (never lose, double or fake a message); its tests stay green.
- Delete All covers the screen file and the ledger. R-024, R-97200, `lint_crash` 0, the full gate, one Compile per
  step touching the apps. No cloud model, no network model, free only (R-001).
