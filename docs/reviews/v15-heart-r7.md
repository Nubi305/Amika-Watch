# Review: heart r7 (claude/v15-heart-b @ 6d1c505, D-62 follow-ups)

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: merge** (merged b8bbbb4c).

- Simulator on the real BedtimeSchedule.plan / afterDeleteAll with a model of the pending requests: 40,000 random
  sequences in America/New_York over both DST nights, start times moved among nine values, switches toggled,
  re-plans, Forget moments, Delete All; 321,792 fires. Two fires less than 12 h apart: 0 without a wipe. Gaps over
  36 h with unchanged settings: only the documented case (six weekly requests pending, no re-plan after the left-out
  night); a re-plan always restores the nightly request.

## Non-blocking

- B-N2: a wipe forgets tonight's notice, so a second can come the same evening (Forget moments could keep the memory).
- B-N3: the Watch's Delete All doesn't reset its in-memory settings; the wristRaised re-plan then plans under the old
  ones until the iPhone's defaults arrive. One line in wipeThisWatch (settings = AmikaSettings()) removes the
  dependency.
- B-N4: the iPhone sender (no Watch app) doesn't re-plan when the app comes to the front.
- B-N5: "same evening" is 12 h on the clock (a next-morning start before 11:00 is left out once).
- B-N6: a time-zone change between plan and re-plan could record a left-out occurrence as shown (no double found).
- B-N7: wipe ordering on both devices is right if the system applies remove-then-add in call order (not measured).
- B-N8: never two senders; each device keeps its own memory.

Tests at 6d1c505: AmikaCore 900; Bridge 1714 passed, 9 skipped; bandit clean; lint_isolation passes.
