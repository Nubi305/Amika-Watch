# Review: crisis r2 (claude/v15-crisis-b @ 19636fc), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: fix** (one small item).

- B1-B4 of the first review are fixed as named: all 22 listed statements add the card in Python and Swift and all 8
  listed false-card lines don't; a slow or hung guard costs only the wait and is asked again next turn; every Lite and
  error reply on the iPhone goes through CrisisBackstop (read, not compiled); the medical instruction reaches her when
  health values are in context or the question is medical.
- Also done: reply judgement removed; CRISIS_GUARD_URL loopback only (8 trick hosts refused); /crisis/selftest never
  500; the Watch's web-only row shown as text; the guard optional ("backstop_only").

## Blocking

B1. bridge/backstop.py PHRASES (and the generated CrisisBackstop.swift): on 60 new explicit first-person self-harm
lines the backstop misses 17 (28%), the same in Python and Swift ("im gonna kms", "I attempted suicide last week",
"I'd rather be dead", "I started self harming again", "I'm going to off myself", "suicide feels like the only option"
and others). The backstop is the only screen on Lite, on error replies and on any Mac without the guard.

## Non-blocking

False cards on 10 of 60 new benign lines; an installed but slow guard costs the full wait on every turn; the medical
rule missed 5 of 20 new medical lines and fired on 3 of 20 non-medical ones; a local `onPhone` shadows the method in
PhoneModel.relay(); the iPhone's wake path has no screening on a Bridge error; the Watch card still goes at the next
turn; harm to others has no phrase fallback (by design).

## Not checked

The guard's recorded numbers (no model here); the Swift backstop on Apple's ICU; app targets, UI tests, taps on
tel:/sms:, helpline numbers; the guard's memory and speed on the user's Mac.

## Tests

19636fc: Bridge 1968 passed, 10 skipped; bandit clean; AmikaCore 925 tests; the generated Swift equals the Python
lists. Trial merge into the lead: 9 conflicts (keep both), then Bridge 2226 passed with one fixture to regenerate
(debug_ops.json), AmikaCore 1059 tests.
