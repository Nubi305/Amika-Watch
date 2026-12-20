# Brief: desk-life (on the Mac she lives on the screen: she moves around and brings what's new)

Branch `claude/v15-desk-life`, from the lead. Opus builds. An independent reviewer reads before the merge (R-013).
Push with `[skip ci]`. Dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

The person, 2026-12-20 (R-27800): "Remember, I need to also interactive like in my Mac that she's not
just an application but she's actually on the screen, moving around maybe checking updates or messages or whatever,
like a real companion or real assistant."

Today's desk window (`AmikaMac/MacDeskWindow.swift`, docs/MAC_APP.md "On the desk") shows:
- her face;
- her last line;
- a Talk button;
- a fixed corner.

That is an app, not a presence. The Mac stays optional (R-021, phone first), but this is what a Mac companion means to them
(R-019).

Ideas only, no code (R-017):
- desktop mascots that walk the screen edge and sit on windows (Shimeji-style);
- the cat that follows the cursor (oneko);
- desktop pets with needs and moods (VPet-style);
- assistants that peek in when something arrives.
Check each licence before taking an idea, and list what was taken in the report.

## Rules

- D-009: her art comes only from the imported private pack at run time. Tests and screenshots use the stand-in art.
- Crisis (docs/MAC_APP.md D-31 and D-68, R-2200, D-67001 saved as D-27801):
  - nothing she raises on her own goes out during a care episode, or in the check-in window after a flagged turn;
  - a flagged reply on the desk still opens the full window with the card.
- Privacy: everything stays on the Mac.
  - No mail or message content in logs.
  - Bubbles show sender names only (from Contacts) unless they turn on "Show previews".
  - Delete All clears everything this adds.
- Each source she checks has its own switch. Mail, Messages and Updates are off until they turn them on. Calendar
  and Reminders follow the existing switches.
- R-024 fixed clocks, R-97200 polls bounded at 600 s, R-2201 they/them.

## What to build (one step each)

1. **The engine** (AmikaCore, pure, fully tested with a fixed clock and fake screen geometry). A `DeskLife` state machine:
   - **idle**: breath and blink.
   - **wander**: a calm move along the bottom of the visible frame, above the Dock.
     - She faces the way she goes (mirror).
     - She glides with a light bob and a lean.
     - She uses a `walk` clip when the pack has one.
   - **perch**: she settles at a screen edge or corner.
   - **look**: her head and eyes follow the cursor within limits, through the neck track.
   - **step aside**: the cursor lingers on her or a window is dragged over her, so she moves away.
   - **peek**: something new arrived, so she leans in from the edge with a bubble.
   - **sleep**: no input for a long time, or night hours. She dims and breathes slowly.
   - **hidden**: a full-screen app, a presentation or screen sharing is on.
   Pacing:
   - Moves are rare and calm. At most one wander every few minutes, on a "Calm / Lively" setting.
   - She never moves while they're typing or dragging (CGEventSource seconds since the last event; no extra permission).
   - She honours Focus / Do Not Disturb and "Quiet until tomorrow".
   - She stays on her own display, inside its visible frame, off the menu bar and the Dock.
2. **Her full body on the desk.**
   - The desk window draws her whole figure from the pack's phone-full clips, with the same importer and the same
     clip player as the phone.
   - The window is transparent and borderless, at a default height of about a third of the screen, with sizes.
   - The engine drives where the window is and which clip plays.
   - Click her to talk, double-click for the full window, drag to move her, right-click for the menu (size, stop
     wandering, quiet, what she checks).
3. **She checks things for them**, through the Mac tool host that already exists (docs/MAC_HANDS.md); add sources
   only where none exists:
   - **Mail**: new unread count and senders.
   - **Messages**: new message count and who.
   - **Calendar**: next event within 15 minutes ("Standup in 10 minutes").
   - **Reminders**: due now.
   - **Updates**: `softwareupdate --list`, at most once a day, on power; App Store updates if readable without extra
     tools.
   How she brings them:
   - Each new thing is a glance: she peeks or walks over with a small bubble, with no sound by default.
   - Click the bubble to hear it, or to answer ("reply to her", "open it", "later").
   - Glances have their own quiet budget, a few an hour, batched when several arrive.
   - Anything spoken unprompted goes through D-66001's gate (saved as D-27803).
4. **Settings and energy.**
   - An "On the desk" section with these switches:
     - Wander (on/off);
     - Calm / Lively;
     - Check for me: Mail, Messages, Calendar, Reminders, Updates;
     - Show previews (off by default);
     - Sleep at night.
   - Energy: draw only while visible. Run 30 fps while moving and lower while still. Stop wandering in Low Power Mode.
     Measure CPU on the hosted Mac runner over 60 s idle and 60 s wandering.

## How it's judged

- **Engine tests** for every transition, with a fixed clock and fake geometry. They must show:
  - she never leaves the visible frame;
  - she never moves while typing;
  - she's hidden in full screen;
  - she says nothing in a care episode;
  - the budgets hold.
- **Mac UI tests and audits** (AmikaMacUITests), using made-up state: the desk window, bubbles, the menu and the
  settings, in light and dark. Attach screenshots made with the stand-in art.
- **CPU numbers** from the hosted runner.
- **The gate**: exit 0. **Compile**: green.
- **Report as your final message**: each step, what's measured, what's only checkable on their Mac, and the ideas taken
  (with licences).
