# Brief: remind-me (she reminds them like a person would, and starts their day with what matters)

Branch `claude/v15-remind-me`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

On 2026-12-19 the person asked for her to be "a real companion" that does real tasks and gives reminders (R-019).
Today she books reminders, alarms and timers well (`PhoneHands`, AlarmKit, D-26826), but what reaches them when they
come due is a system alarm or a plain notification, not her. A companion reminds them in her own words, lets them
answer back, starts their day with what matters, and remembers to ask how it went. The real-tasks worker
(`docs/briefs/real-tasks.md`) runs alongside on routing and the "everything on" screen. Don't change routing here.

## Read first, then build on it (don't duplicate)

- **speaks-first** (`docs/briefs/speaks-first.md`, `SpeaksFirstLedger`, `SpeaksFirstCheckIn`): the morning line on
  the first wrist raise, the fixed check-in after a flagged turn (R-2200), and care episodes.
- **needs-you** (`docs/briefs/needs-you.md`): quiet hours.
- **her-day** and **follow-up** (`docs/briefs/her-day.md`, `docs/briefs/follow-up.md`; `BrainRecalled.followUp`):
  what she asks back and how often.
- **errands** (`docs/briefs/errands-status.md`): calendar, lists, weather and places.
- **phone-hands** (`docs/briefs/phone-hands.md`): booking, the ledger, AlarmKit and Delete All.

## Privacy and rules

- **D-009:** test data is made up. R-024: a fixed clock everywhere. R-97200: test waits poll, bounded at 600 s.
- **No model at fire time:**
  - Her reminder lines are written when the reminder is booked, from fixed templates in her voice with the slots
    filled in. A notification never waits on a model, and nothing runs in the background that iOS would kill.
- **Care comes first:**
  - During a care episode her playful lines turn plain; reminders they set still ring.
  - Follow-ups and the brief's extras pause.
  - The fixed check-in (R-2200) is never replaced or delayed.
- **Lock Screen privacy:**
  - Notification bodies follow iOS's "Show Previews" setting (`hiddenPreviewsBodyPlaceholder`).
  - A Settings switch, "Her reminders on the Lock Screen: show / hide the words", defaults to iOS's setting.
- **AGENT.md:** a tool that is off contributes nothing to the brief, and asks iOS for nothing.

## What to build

1. **Her reminders, in her words.**
   - When a reminder she booked comes due, the notification is hers: her name, her picture as the attachment, and
     her line ("It's 5. You wanted to call the dentist.").
   - Actions: Done, In 10 minutes, Tonight, Tomorrow morning. Tapping opens her with that reminder in context, so
     "push it to 8" works.
   - On the Watch it arrives as hers, with the same actions.
   - Interruption level: time-sensitive for what they booked; never critical.
   - A "done" or snooze is recorded, so she doesn't ask about a reminder they already closed.
   - Tests: the notification content and actions for made-up reminders. Snooze books the right time across a
     clock change. Delete All removes pending ones.
2. **Their morning, in one line.**
   - Extend speaks-first's morning line; never add a second one. When the tools are on, it includes:
     - today's first two events and how many more;
     - reminders due today;
     - the weather only when it changes plans (rain, below 0 °C, above 32 °C);
     - list items they asked to be reminded of.
   - It stays short, under 30 words spoken, rule-built, and adds 0 tokens to her prompt.
   - It respects the morning-lines switch and quiet hours.
   - Tests over made-up days: empty, busy, rain, a care episode.
3. **Leave-time nudges.**
   - For a calendar event with an address, when places and location are on: one notification at travel time plus 10
     minutes ("Leave in 10 to be at the dentist by 3."), from MapKit's ETA when the event is within 3 hours.
   - Re-checked once, 30 minutes before.
   - Tests with a fake ETA source. The live ETA is not measured without a device.
4. **She asks how it went.**
   - For something they set out to do ("buy milk", "call the dentist"), she may ask once, the next fitting moment,
     through the existing follow-up machinery: "Did you get the milk?"
   - At most one such ask a day. Never in a care episode. Never about anything they closed or cancelled.
   - Their answer closes it.
   - Tests on made-up timelines.

## Bars

- Every existing speaks-first, needs-you, follow-up, hands and crisis test still passes.
- No-worse on every blind set (D-459).
- New tests cover each item, both ports where the logic lives in AmikaCore and the Python brain.
- Compile green, with a UI-test screenshot of a delivered notification (the simulator can post one to itself).

## Report

Your final message gives the shas, the Compile run ids, what each item does, and what is not measured (real
device: notification delivery timing, the Watch's mirror, live ETA). The commit subject is the step plus the gate
exit (R-28900).

## Status (2026-12-19, claude/v15-remind-me)

Built: items 1–4 in AmikaCore (tested) and the iPhone app. Item 4 is on by default with its own switch, "She asks how
your errands went" (the lead's ruling on D-3703).

Not built:
- Morning-line list items "they asked to be reminded of": no such source exists yet (the lead: fine for now).
- The Python brain's port: the logic lives in AmikaCore only; the Mac path has none of items 2–4.
- Reminders on the Watch's Mac path keep "Reminder: x" with no buttons (docs/KNOWN_ISSUES.md).
- The morning on the Watch's first wrist raise has no day line.

Not measured: delivery timing on a real iPhone, the Watch's mirror, live MapKit ETAs, the D-459 blind sets.
