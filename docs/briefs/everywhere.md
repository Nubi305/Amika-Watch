# Brief: everywhere (she is active on the iPhone and the Apple Watch, not only inside the app)

Branch `claude/v15-everywhere`, from the lead. Opus builds. An independent reviewer reads before the merge (R-013).
Push with `[skip ci]`. Dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

The person, 2026-12-20: "She needs to be active on my phone and Apple Watch." They said this right after asking for
her to live on the Mac's screen (R-27800, the desk-life branch). On the phone and Watch today she's mostly an app you
open. These already exist:
- a Live Activity (AmikaWidgets/AmikaLiveActivity.swift, ReminderCountdownActivity.swift);
- a next-event complication and a Talk control (AmikaComplication/);
- widgets;
- speaks-first and the proactive gate (D-66001, saved as D-27803);
- the Always-On switch (R-016).
This branch makes her present where the person already looks: Lock Screen, Dynamic Island, notifications, StandBy,
the Watch face, the Smart Stack and wrist raise. Ideas only (R-017).

## Rules

- D-009: her face comes only from the imported private pack, at run time, on the device. Tests and screenshots use the
  stand-in art.
- Crisis (R-2200, D-67001 saved as D-27801):
  - nothing she raises on her own goes out during a care episode or the check-in window after a flagged turn;
  - no notification, Live Activity, widget or complication ever shows a flagged turn's words;
  - a late flag ends any Live Activity that turn started.
- Privacy: the Lock Screen, the Watch face and notifications show no words of theirs unless they turn on "Show
  previews". Delete All clears every surface.
- D-606: TestFlight builds ship without the extensions' App Group until the person ticks it in the portal (see
  "Needs the person"). Every surface must work in both cases:
  - with the group: her face and state;
  - without it: an honest stand-in, plus one line in "Is she working?" saying what the App Group would add.
- The budget for anything she raises on her own is D-66001's (2 unprompted lines a day; recaps they turned on are
  exempt). Glances on widgets and complications aren't interruptions and don't spend it.
- R-024 fixed clocks, R-97200 polls bounded at 600 s, R-2201 they/them.

## What to build (one step each)

1. **Her messages look like her.** Her notifications are communication notifications from "Amika" with her face:
   - donate an INSendMessageIntent with an INPerson whose image is drawn from the pack's resting face, on the device;
   - the person can allow her through a Focus like a person;
   - she keeps one thread;
   - replying to the notification answers her through the door, with the crisis screen first.
2. **She's on the Lock Screen and in StandBy.**
   - Lock Screen widgets: circular (her face and mood), rectangular (her face plus the next thing: an event, a habit, a
     reminder), inline.
   - A StandBy widget: her face larger and alive at night (dimmed, slow breathing; tapping talks).
   - Interactive App Intent buttons where they fit: Done on a habit or reminder, Talk.
   - Timelines follow her day: morning greeting face, next-event face, quiet at night.
3. **Dynamic Island and Live Activity when she's doing something for them.**
   - The things: thinking about a reply, a timer, a reminder about to ring, a place reminder armed, her mind
     downloading.
   - Her small face in the compact and minimal views, and her state in the expanded view.
   - One activity at a time.
   - It ends on its own when the thing ends, and on a late crisis flag.
4. **The Watch.**
   - A complication with her face: circular (mood), corner, rectangular (her face plus the next thing), on the faces
     that allow it.
   - Smart Stack relevance: she rises when there's a next event within 30 minutes, a habit check-in, a reminder due
     or a reply waiting. Use WidgetKit relevance APIs where watchOS 26+ has them; otherwise timeline relevance scores.
   - Wrist raise in the app: she greets once per wake, by the hour and what's next, never spoken unless they asked.
   - Always-On, when its switch is on: her dimmed face and the next thing.
   - A distinct haptic for her nudges.
   - Quick replies (Yes / Later / Done) on her nudges.
5. **She's alive in the app too.** Home shows her moving between idle clips (breath, blink, small gestures from the pack)
   while waiting, never frozen, using the pack's clips and the stand-in otherwise. Measure energy on the hosted
   simulator: frames only while visible, lower rate when still.

## Needs the person (D-606)

For her face on widgets and the Watch face, two identifiers need App Groups ticked in the Apple Developer portal:
- `<prefix>.amikawatch.widgets`
- `<prefix>.amikawatch.watchkitapp.faces`
Each needs the group `group.<prefix>.amikawatch`. Write the exact clicks in docs/TESTFLIGHT_DAY.md if they aren't there
already. The lead asks the person. Until they've done it, every surface works with the stand-in.

## How it's judged

- **Tests** with a fixed clock for every timeline, relevance and budget rule. They must show:
  - nothing is shown or sent in a care episode;
  - no flagged words appear anywhere;
  - a late flag ends the activity;
  - Delete All clears every surface.
- **UI tests and screenshots** (stand-in art), in light and dark and at the largest text size:
  - the Lock Screen and StandBy widgets;
  - the Live Activity's compact, expanded and minimal views;
  - the Watch complications.
- **The gate**: exit 0. **Compile**: green.
- **Report as your final message**: each step, what's measured, what only the real iPhone 17 Pro Max (iOS 27) and Watch
  can tell, and what the App Group adds.
