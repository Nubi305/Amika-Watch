# Review: heart (heart-b 86a9451), round 6

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02.

Review of origin/claude/v15-heart-b at 86a9451 (own work 89a2c7f, 86a9451)

VERDICT: merge. Every claim holds with a steady clock, and D-49 privacy holds on every path I ran. Three double check-in paths exist, but each needs the Watch clock to step back at least 30-60 s inside a short window, so I rate them non-blocking. If your bar is literally "no clock change can ever produce a second check-in", treat N1-N3 as fix; each is a few lines.

CLAIMS
- B5 (Health Context off while a stress ask waits: one check-in): holds. `MomentPolicy.handling` takes `lastShown` (Moments.swift:233-241) and MomentsWatch.swift:164-165 passes `ledger.lastShown`. Probe case: ask, Health Context off, timeout shows nothing, next pattern shows the Watch-only check-in, late allowed answer is recorded and not shown.
- NB1 (ask ids persist): holds. `MomentAskIds` is Codable; key `amika.moments.askIds` is loaded in `init`, saved after `id(for:)` and after `answered`, and removed in `wipe()` (MomentsWatch.swift:47, 95, 170, 236). `DeleteAll.keptKeys` does not contain it, so `keysToRemove` removes it. A JSON round trip was an event in every probe sequence.
- NB3 (stale morning answer never shown): holds, by reading and the branch's own tests; I wrote no morning probe.
  - Bridge: moments.py:372-377 rebuilds the brief for `now` on a memory hit with `voice=False` (no log line, no second claim).
  - Watch: `oldMorning` drops answers stamped more than 10 min from now (either direction); `staleAnswer` puts the ask back in `waiting` (MomentsWatch.swift:158-161).
- Texts say up to 3 a day with Health Context off: holds. `MomentText.limitFooter` is used at HeartRelay.swift:53; the Moments.swift header and docs/MOMENTS.md say the same.
- Clock set back up to 24 h does not skip the daily limit: holds in the plain case, with one hole (N3).
  - Plain case: Watch-only at 15:00, clock back 24 h, patterns at +0, +8 h, +20 h and +28 h are all blocked.
  - At 24 h + 1 s back, a second one shows at once, as documented.
- D-54 (fallback on "unreachable", send error or the 30 s wait; late allowed answer recorded, not shown): holds.
  - Timeout, relaunch, late answer: one Watch check-in.
  - "unreachable" push, then the timer, then a late answer: one.
  - A refusal (`cap_reached`) never falls back.
  - The fallback is blocked when a check-in was already shown that local day.
  - The send-error path was read, not run: MomentsWatch.swift:113-115 calls `unanswered`, which calls `fallBack`.
- D-49 privacy: holds. No probe sequence sent an ask with Health Context off. By reading:
  - `consider` returns before `ask` when Watch-only.
  - `watchFallback` returns nil with Health Context off.
  - `MomentRelay.answer` answers `off` without calling `claim`.
  - The Bridge refuses `off` before its claim memory (moments.py:365-368).
- One Watch-only check-in a local day, not skipped by a relaunch: holds with a steady clock, across midnight and DST nights.

HOW I PROBED
I modelled MomentsWatch's `consider` / `handle` / `unanswered` / `fallBack` line for line over the real AmikaCore, in a throwaway test file that went away with the worktree.
- Events: pattern, Health Context toggle, timeout, allowed / cap / unreachable answers for the oldest or latest id, relaunch, time steps of 20 s to 3 h and to 00:02 next day, clock steps back and forward.
- Runs: exhaustive to depth 5 (13 events) and depth 7 (7 events), plus 60,000-150,000 random 14-step sequences per configuration.
- Configurations: New York (June, both DST nights), Lisbon, Azores and Havana, each starting with Health Context on and off.
- Result with no clock events: 0 sends with Health Context off, 0 pairs of Watch check-ins on one local day, 0 Bridge answers shown on top of a Watch check-in, 0 pairs of any check-ins within 3 h.

BLOCKING
None.

NON-BLOCKING (N1-N5 reproduced in the probe; N6-N7 read in the code)
- N1. Moments.swift:238 (`lastShown >= askedAt`). The clock steps back 60 s during the 30 s wait.
  - Input: ask at 14:10:00, clock back 60 s, timeout fallback shown at wall 14:09:30, allowed answer 2 min after the ask.
  - Output: the answer is also shown at 14:11:00, so two check-ins 90 s apart. The fallback's ledger time is before `askedAt`.
- N2. Same line, the B5 path.
  - Input: ask, clock back 40 s, Health Context off, pattern shows Watch-only at 14:09:25, allowed answer within the wait.
  - Output: shown at 14:09:30, two check-ins 5 s apart.
  - Fix for N1 and N2: mark the ask id as "shown by the Watch" in `MomentAskIds` instead of comparing wall times.
- N3. MomentsWatch.swift:172 records a not-shown late answer at `now`, which can move the ledger backwards.
  - Input: fallback shown at 00:29:30, clock back 1 h, late allowed answer recorded at 23:30:30 the previous day, Health Context off, pattern 3 h 10 min later.
  - Output: a second Watch check-in at 02:40:30 on the same local day. Without the late answer it is blocked.
  - Fix: never replace a ledger record with an earlier time.
- N4. The iPhone answers `off` when its Health Context is already off and the Watch's is not yet synced. `recordsRefusal` then blocks every stress check-in, Watch-only included, for the rest of the local day (0 shown at +6 min and +4 h). It fails closed and predates this branch.
- N5. A not-shown late answer for an old id X, landing between a new ask Y and Y's answer, suppresses Y through the B5 rule.
  - Input: Watch-only at 09:00, Health Context on, X times out at 13:00 (fallback blocked), Y asked 31 min later, X's answer then Y's.
  - Output: neither shown, though the Bridge may have counted two slots. Fails closed.
- N6. `oldMorning` compares the iPhone's stamp with the Watch's clock. With more than 10 min of skew no morning greeting is ever shown, and while waiting each answer is treated as stale until the timeout.
- N7. docs/MOMENTS.md says the 3-hour cooldown is "moot" with Health Context off. It still applies across midnight: Watch-only at 23:59 blocks 00:05 the next day. Harmless.

TESTS
- Bridge pytest: 1261 passed, 8 skipped.
- bandit as CI runs it (`bandit -q -r bridge main.py -b bandit-baseline.json`): exit 0, no output.
- AmikaCore `swift test`: 633 tests in 88 suites passed.
- `swiftc -parse` passed on HeartRelay.swift, MomentsWatch.swift and MorningView.swift, the three app files these commits touch.
- I read the MomentsWatch diff for Swift 6 and found nothing. Not compiled on macOS, not run on a device.

The worktree /tmp/rev8-heartb is removed; nothing was changed, committed or saved.

For the project's notes:
- The B5 rule compares wall times (Moments.swift:238), so a clock step back between an ask and the Watch's own check-in defeats it (N1, N2).
- MomentsWatch.swift:172 records a not-shown late answer at `now`; after a clock set-back this moves the ledger backwards and reopens the Watch's day limit (N3).
- An `off` answer from the iPhone during a Health Context sync race is recorded as a refusal and blocks Watch-only check-ins for the day (`recordsRefusal`, Moments.swift:256).
- Measurement at 86a9451: Bridge 1261 passed / 8 skipped, AmikaCore 633 tests, bandit clean.
- With a steady clock the event-sequence probe found no double check-in and no send with Health Context off.
