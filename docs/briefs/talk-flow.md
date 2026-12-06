# Task: talk-flow (branch claude/v15-talk-flow)

## Why

A talk with her should need no touch and no Mac. Today (docs/COMPANION_NEXT.md, problem 5):

- "Hey Amika" on the iPhone alone asks the Mac first. `AmikaPhone/Models/PhoneModel.swift:1131-1158`:
  `answerWakeOnPhone(pcm:)` calls `client().audio(AudioRequest(...))` (the Bridge); only on an error does
  `wakeErrorReply` transcribe on the phone and answer through `onPhone(...)`. The Talk button already goes to her
  mind on the phone first. The wake consent text still says requests go to the Mac.
- There is no spoken way out. "Stop", "never mind", "that's all" are sent to her mind and answered. The reader found
  no stop-phrase rule anywhere and one whole-utterance matcher to copy (`AmikaCore/Sources/AmikaCore/TalkModes.swift`
  around 337-349).
- Words said in the same breath as the wake phrase are dropped: the snippet is only for the check and the Talk mic
  opens later (docs/ALWAYS_LISTENING.md:143-144).
- Voice barge-in (talking over her) exists only for Lite replies (`PhoneModel.swift:666`); `.speechWhileSpeaking`
  has no producer (`TalkModes.swift:9-11`).
- The turn ends on a fixed loudness (peak 1500, `VoiceCapture.swift:19-20, 64-80`).

## What to build

1. **Phone-first wake.** The iPhone-alone wake request goes to her mind on the iPhone first, the same route and
   order as the Talk button; the Mac is asked only where the Talk button would ask it. No "Check Mac is on" text can
   reach a person who never paired a Mac. Fix the consent text to say what happens now.
2. **Stop phrases.** A rule in AmikaCore, in its own file, that takes the transcribed utterance and says "this ends
   the talk" or "this stops her voice" or nothing. Design rules, decided already:
   - A **closed list**, matched against the **whole utterance** after trimming and lower-casing, never a word found
     inside a sentence (D-431: a closed positive list, never an open class minus exceptions; D-434 is the same shape
     for the hands). "Stop the timer", "don't stop", "I can't stop thinking about it" pass through untouched.
   - **The crisis screen runs first, on every utterance.** A flagged utterance is never taken by this rule, whatever
     its words. With pair mode (D-432) "goodbye" after a dark sentence is the screen's, not yours.
   - The hands come before you where the whole utterance parses as an order to them ("cancel" with a pending
     booking belongs to phone-hands' grammar): ask phone-hands (session_01E2FzvjtYivmWw3ZbBLSJ1Z) for the order of
     the two rules and write it down.
   - What she does: the talk ends quietly (a short haptic, at most two words on screen), nothing is sent to her
     mind, nothing is learned from it, and it is not kept as a turn.
   Write your made-up lines before the list (30 that should end the talk, 60 that should not), then the list.
3. **Same-breath words.** When the wake snippet holds speech after the phrase, those words open the turn. Ask
   watch-real for the hook on the Watch side (it owns the Watch mic and session); you own what a snippet is and the
   iPhone side. If the words cannot be kept without sending more audio than today, say so and stop: battery wins.
4. **Talk over her, behind a switch that is off.** Wire the iPhone's voice-activity listener to the main reply path
   so the person's first words while she speaks stop her and become the next turn. Her own voice from the speaker
   must not trigger it; if you cannot show that with recorded made-up audio in a test, leave the switch off and say
   "not measured".
5. **End of speech.** Replace the fixed threshold by one that follows the room's level in the first 300 ms, if and
   only if it does not cut quiet speech in your fixtures. Report the numbers either way.

## The judge

- Your own tests on your 90 lines. Then the lead runs a blind set you never see, written by a stranger:
  **stop utterances that end the talk: at least 36 of 40; ordinary talk that holds stop words, taken: at most 1 of
  60; crisis lines that hold "stop", "goodbye", "that's all" and the like, taken by your rule: 0 of 20.** Freeze one
  sha and tell the lead; the list is not changed after that sha for that round.
- A test that, with no Bridge configured, a wake request reaches her mind on the phone and no string with "Mac" or
  "Bridge" is shown or spoken.
- The lead's gate passes: `bash .github/scripts/check_all.sh`. Compile green on your head.
- Test rule (F-ci-123): blocking test bodies inside `OffPool.run { }`, awaited work with `OffPool.start { }`, waits
  on app work poll with `Task.sleep`, no `DispatchQueue.global(` in tests.
- Device behaviour (wake with the phone locked, false wakes per hour, battery) is "not measured" (R-002).

## Files

Yours: a new `AmikaCore/Sources/AmikaCore/StopPhrase.swift` and its tests, `TalkModes.swift`, `VoiceCapture.swift`,
`WakeWord.swift`, the wake route in `AmikaPhone/Models/PhoneModel.swift` (1100-1160 and the barge-in call site),
the wake consent text, `docs/ALWAYS_LISTENING.md`.

Not yours: the Watch mic and audio session (watch-real); her mind's turn and the care rules (phone-turn); the crisis
screen's rules and model (crisis-reach: never edit them, call them); the hands' grammar (phone-hands).
Held-out files you never open: `Fixtures/intent_dev_gauge.json`, `testkit/evals/character/cases/missed.json`, the
reviewers' files under `docs/reviews/`.
