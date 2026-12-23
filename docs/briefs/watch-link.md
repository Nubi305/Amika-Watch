# watch-link: the Watch and the iPhone never lose, double or fake a message

Branch `claude/v15-watch-link`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in progress.

## Why

The person wants an app that doesn't break. The Watch talks to the iPhone over WatchConnectivity with no Bridge
(R-021), and an earlier review found the Watch keeps the iPhone's last link status forever
(`docs/reviews/v15-resilience.md`). Ideas to take, not code (R-017), from the person's research:
- tareksabry1337/WatchLink (MIT): ack, retry and de-duplication;
- vbshuliar/mochi-for-watch (Apache-2.0): an approval bound to exactly what was shown;
- HyunSeob/iphone-cli (MIT): four honest outcome states;
- CollierKing/watchtalk (MIT): per-turn timing and keeping the Watch's network path alive.

## What to build (one step each, with tests on a fake session; no device needed until the end)

1. **Ids, acks, retry, no doubles.** Every Watch → iPhone message (and back) carries an id. The receiver acks it and
   drops a repeat id. The sender retries with backoff until acked or the message is too old, then says so
   honestly on the Watch. An approval tapped twice runs once. The link status shown on the Watch ages out (no
   "connected" forever).
2. **An approval covers only what it showed.** An approval token is bound to a hash of the card's exact content
   (slot, amount, recipient, words). If anything changes, the old approval is void and a new card is needed. Tests
   change each field.
3. **Honest outcomes.** Every action Amika reports (her hands, errands, home, reminders, messages) ends in exactly one
   of four states: `done`, `pending`, `not sent`, `unknown`, and her words match it ("I've set it", "It's waiting
   on…", "I couldn't send it", "I'm not sure it went through"). She never says "done" for `unknown`. Where an action
   has two results (the other side agreed / it was saved), report them separately. Tests for each tool.
4. **The Watch's network path.** Apple's TN3135 allows a watchOS app direct networking only in certain cases (an
   active audio session is one). Read watchtalk's approach and Apple's note, compare with
   `AmikaWatch/Services/WatchResilience.swift`, and propose and build only the changes the Watch needs when the iPhone
   is out of reach. Say plainly what needs a real Watch to measure.
5. **Per-turn timing.** Log time to first sound and whether each Watch turn was answered, per turn, into Amika Lab's
   latency page (no words, only numbers).
6. **Device checklist.** Fold watchtalk's real-device checklist ideas into `docs/WATCH_CHECK_16.md` for the person's
   next Watch session.

## Done when

Tests for every step pass on the fake session (dropped, delayed, duplicated and reordered messages; a changed card;
each outcome state), gate exit 0, Compile green (R-003), a Fable reviewer says MERGE. Device-only parts are listed as
not measured.

Rules: R-002, R-003, R-004 (never force-push), R-017, R-021, R-022 (a crisis turn from the Watch is never dropped or
doubled; the crisis card reaches the Watch), R-024, R-97200, R-2201, F-crash-27800 (every escaping closure `@Sendable`;
WatchConnectivity calls back off the main thread). Push only to `claude/v15-watch-link`.
