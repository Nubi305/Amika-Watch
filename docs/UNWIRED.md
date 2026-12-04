# What no screen uses

Task device-truth, 2026-12-04. This is a list for the lead. Nothing here was deleted. "Unwired" means code in the
apps or in AmikaCore that nothing reachable from an app target uses. Tests may still use it, which is the point:
tested logic that no screen calls is a feature nobody can feel.

## 1. Outskirts run

- Tool: Outskirts 3.32.0, the maintained Periphery fork (F-device-02), built from source at f4f9fbc by
  `.github/workflows/unwired.yml`. Only the app targets are built (the iPhone app with its Watch app, widgets and
  complication; the Mac app), so code that only a unit or UI test reaches counts as unused.
- Run id: **not measured**: not run yet. A new workflow can be dispatched only once the default branch has it, so the
  lead dispatches it from the lead branch after main fast-forwards to a green run that includes this branch. The tag
  trigger in the workflow was not used: this session may push only its own branch.
- Raw count: **not measured** (no run yet).

## 2. Checked by hand against the code

A first pass with grep before the run. It listed AmikaCore's 680 public top-level types and kept those that no app
file names (97 named nowhere outside their own file, 100 more named only inside AmikaCore). Most of those are still
reached, for example through a function in the same file that an app calls, so a name count proves little. The rows
below are the ones checked by hand: `git grep -w <name>` over every Swift file except AmikaCore's tests and the UI
tests finds each **only in its own declaration**. Nothing in the apps or the rest of AmikaCore names it.

| # | AmikaCore name | File | Meant for (spec) | What the apps do instead |
|---|---|---|---|---|
| 1 | `ClockDriftObserver` | ClockDrift.swift | 18.7: notice a drifting PC clock from every response's `X-Server-Time`, with no extra requests | PhoneWiring checks only `/health`'s `serverTime` (`ClockDrift.warning`), so drift shows only after a health check |
| 2 | `DigestDiff` (with `NeedsReplyTracker`) | DigestDiff.swift | 19.2: the alert haptic for a **new** NEEDS REPLY, silent in quiet hours, Focus or Theater Mode; 4.4 and 16.10: the stale-digest banner | No app calls `newNeedsReply` or `alertHaptic`; `NeedsReplyTracker` is named only by DigestDiff |
| 3 | `OfflineQueue` | Presentation.swift | 17.6: the Watch keeps up to 5 requests while the iPhone is away, dropping the oldest | Not used; the Watch has its own outboxes (ideas, replies) |
| 4 | `LookIntent` | Presentation.swift | 4.7 and 16.5: the phrases that mean "Look" ("Amika, look", "what do you see") | TalkModes.swift and BrainChoice.swift each keep their own list of look phrases, so there are three lists |
| 5 | `HapticEvent` | AccessibilityText.swift | 16.9 and 19.2: one haptic per important event (hourly, new needs-reply, sent, error, Talk start, Look success), all off with Settings > Haptics off | Not used; the Watch plays haptics directly (WatchViewModel, WatchViews, BreathingView) |

Checked and **not** a gap: `ContrastMeter` (ContrastMeter.swift) is reached only from the UI tests' audit rules
(AmikaPhoneUITests/AuditRules.swift, AmikaMacUITests/MacAuditRules.swift), as designed.

Count checked by hand: **5 unwired + 1 not a gap**, of 197 grep candidates. The other 191 are not judged here: wait
for the Outskirts results.

## 3. When the run lands

Copy the run id and the raw count into section 1. Then go through its results the same way: AmikaCore first, by file,
each row with the screen or feature it was meant for (from AMIKA_WATCH_SPEC.md, docs/SPEC_STATUS.md and the notes).
Say for each row whether it was checked by hand. The workflow's job summary prints the count by result kind, by
folder and by AmikaCore file, and the artifact `unwired` holds the JSON and the Xcode-format list.
