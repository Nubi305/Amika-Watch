# float: she lives outside the app, floating over the iPhone's screen

Branch `claude/v15-float`, from the lead (51d2b2879). Opus builds; a Fable reviewer reads before the merge (R-013).
Push with `[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in progress. Part of
the working product (D-27810: being visibly alive).

## Why (the person's words, 2026-12-21)

"She's supposed to be alive... She is not walking around inside the application or outside the application. Why is she
not walking around my iPhone?" and "let's keep working to making her real alive able to be outside the app".

## The one way iOS allows it

No app may draw over the Home Screen or other apps, except through Picture in Picture. AVPictureInPictureController
with an AVSampleBufferDisplayLayer content source (iOS 15+) shows a small window the person can drag anywhere, over
every app and the Home Screen, while the app keeps running in the background. Read Apple's current documentation for
the iOS 27 SDK before building; say "not measured" for what only a device can show.

## What to build (one step each)

1. **Her window.** Render her into sample buffers (the drawn body and life layer, `Shared/AliveBodyView.swift`; her
   private pack's clips when imported; never the pack in tests, D-009) at a low frame rate (start at 15 fps), sized for
   the PiP window. She idles, looks around, walks a few steps within the window and back (the walk clip with
   `own_head` when the pack has one), and sleeps late at night.
2. **Letting her out.** A switch in Settings, "Let her float over your screen", offered once on Home with one sentence
   saying what it does. With it on, she floats when the person leaves the app (automatic start from inline), and on
   request ("Amika, come with me"). Tapping the window brings the person back to her in the app. Closing the window
   turns floating off until the next time they let her out.
3. **She's alive out there.**
   - When she wants their attention (a reminder due, a follow-up, a thought within the D-27809 budget), she waves in
     the window and says it in a bubble. If her voice is on and the phone isn't silenced, she speaks it.
   - Her mouth moves when she speaks.
   - While she floats, the Live Activity and Dynamic Island (everywhere's work on `claude/v15-everywhere`; use its
     API, don't duplicate it) show her state.
4. **Cheap and safe.**
   - Pause or slow the rendering in Low Power Mode and when the phone is hot.
   - Hold the frame budget; no main-thread decoding; the clip cache stays within its 64 MB.
   - Stop cleanly when memory runs low.
   - No `!`, `try!` or `fatalError`; every escaping closure is `@Sendable` (F-crash-27800).
   - During a care episode or the check-in window (R-2200), she's calm: breathing only, no waving, no proactive lines.
   - Crisis screening stays first for anything she says (R-022).
5. **Honest notes.** In docs/KNOWN_ISSUES.md, add: App Review may question Picture in Picture used for a companion and
   not a video (fine on TestFlight; the person decides before a store release), and what floating costs in battery,
   measured where CI can and "not measured" where only a device can.

## Tests

Unit tests for the frame pipeline (frames advance, cadence holds, pausing on low power and heat, calm during care).
A UI test that the switch, the offer and the start path work in the simulator as far as it allows PiP. Hand crash-storm
the journey "she floats" for the product bar.

## Rules that bind this task

D-27810, R-27801, R-019, R-015, R-016 (a switch the person controls), D-009, R-022, R-2200, D-27809, R-024, R-97200,
R-2201 they/them, R-28900 commit subjects. Push only to `claude/v15-float`.
