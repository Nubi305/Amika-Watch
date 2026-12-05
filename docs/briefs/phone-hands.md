# Task: phone-hands (branch claude/v15-phone-hands)

The goal (docs/PHONE_FIRST.md): she keeps her word with no Mac. Today `MacNeed` sends reminders, timers, alarms,
calendar and meetings to the Mac (`AmikaCore BrainChoice.swift:176-230`). With the Mac away, she can only say she
can't (F-phone-04). The Bridge answers a reminder before her brain sees the turn, and vets it against the crisis
screen (`amika-watch-bridge/bridge/reminders.py`, 229 lines; D-138: a flagged turn books nothing).

## What to build

1. **Reminders on the phone.**
   - Port `reminders.py`'s parsing and replies to AmikaCore with parity vectors from the Python (the generator
     pattern of `gen_backstop_swift.py`).
   - Book them with `UNUserNotificationCenter` (they show on the Watch too). Cancel and list them.
   - The same crisis vet: a flagged turn books no reminder. Harm to others counts (docs/briefs/crisis-reach.md).
2. **Timers and alarms on the phone,** with AlarmKit where iOS 26+ has it, else notifications.
3. **Calendar and meetings, read-only** from EventKit, with permission asked in context. What she says about them
   follows the Bridge's current wording.
4. **`MacNeed` shrinks** to what only the Mac can do: Look, mail, messages, approvals. With the Mac set as her mind
   and reachable, today's behaviour stays.
5. **Delete All** removes what she booked, and the permissions note.

## How it is checked (the judge)

- 100% parity with `reminders.py` on its test cases and on vectors you add (made-up text).
- A flagged turn books nothing: tests on every path (reminder, timer, alarm).
- `MacNeed` tests updated: every case still routes right, and none of today's tests breaks.
- A UI test: "remind me at 6 to call the plumber" with no Bridge books a notification and she confirms it.
- AmikaCore `swift test`, Bridge pytest, `check_all.sh`, `check_guards.py`, `swiftc -parse` on app files you touch.

## Files you own

- New AmikaCore `Hands*.swift` with tests and vectors.
- `MacNeed` in `BrainChoice.swift` (that type only).
- New AmikaPhone `Services/PhoneHands*.swift`.
- Info.plist usage strings for EventKit and AlarmKit.
- Your generator.

Ask the lead before changing `reminders.py` or the Bridge. In `PhoneModel.swift` add calls only.
