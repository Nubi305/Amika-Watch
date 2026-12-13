# Task: ways-in (branch claude/v15-ways-in)

## Why

Her mind lives on the iPhone, and the iPhone has no way in to her from outside the app (docs/COMPANION_NEXT.md,
problem 9): no Siri phrase, no Shortcuts action, no Spotlight, no Action Button, no Control Center control, no
Handoff. The Watch has a Talk control, Siri phrases and an Action Button intent, never tried on a device and without
tests; the reader names two likely failures there: the control's intent may run inside the extension, where its
inbox is a different object, so Talk never starts (`AmikaComplication/TalkControl.swift:2-4`), and mirrored actions
that open the app may not open it. Widgets, the complication and the Live Activity show state but lead nowhere
specific.

## What to build

1. **Three App Intents on the iPhone**, in a new folder `AmikaPhone/Intents/`:
   - **Talk to Amika**: opens the app straight into a listening turn.
   - **Ask Amika** with a text parameter: runs one turn on her mind on the phone and returns her reply as the
     intent's result and spoken dialog, without opening the app when iOS allows it.
   - **Tell Amika** (a quick thought to keep): files the words as a turn for her to hold, replies in two or three
     words.
   An App Shortcuts provider with phrases, so Siri, Shortcuts, Spotlight and the Action Button get them with no
   setup.
2. **The same door as every other turn.** An intent's words go through the one turn path the Talk button uses: the
   crisis screen first, then the hands, then her mind, then the care rules. An intent never answers past the screen:
   a flagged utterance gets the crisis reply and the app opens on the crisis card; Siri is never left to read
   something else. Put the routing in a pure AmikaCore type so Linux tests can pin it.
3. **A Control Center control and a Lock Screen control** for Talk on the iPhone.
4. **Deep links**: widget, complication, Live Activity and each notification open the right place (Talk, Chat at
   that reply, the reminder), through one link type in AmikaCore with tests.
5. **The Watch's intents**: read them, fix what code can show is wrong (the inbox across the extension boundary),
   add tests for the routing, and write the device checks into `docs/LAB.md`.
6. **Honest limits.** What needs the paid account or Apple's grant (CarPlay's voice entitlement, Siri on a free
   Apple ID if it does not work there) is written down as "not measured" or "needs the paid account" with the page
   you read it on. Fetch Apple's pages; do not answer from memory.

## The judge

- AmikaCore tests on the routing type: every intent input reaches the same entry the Talk button uses; **20 of 20**
  made-up flagged lines given to Ask and Tell return the crisis reply and never her mind's text; an empty or
  whitespace Ask returns a question, not a turn.
- Link tests: every link the widgets, complication, Live Activity and notifications make parses to the right place;
  an unknown link opens Home and nothing else.
- Compile green on your head with the intents in the iPhone target and the control in its extension. If an intent
  can be run in the simulator on CI, run Ask once and assert the reply is not empty; if it cannot, say so.
- The lead's gate passes: `bash .github/scripts/check_all.sh`.
- Test rule (F-ci-123): blocking test bodies inside `OffPool.run { }`, awaited work with `OffPool.start { }`, waits on
  app work poll with `Task.sleep`, no `DispatchQueue.global(` in tests.
- Siri, Spotlight, the Action Button and the controls on a real iPhone and Watch: "not measured" (R-002), with the
  script in `docs/LAB.md`.

## Files

Yours: `AmikaPhone/Intents/` (new), the control in the iPhone's extension, a new AmikaCore routing file and a link
file with tests, the project file entries they need, `AmikaComplication/TalkControl.swift` and the Watch intents,
`docs/LAB.md` (your section).

Not yours: the turn itself (`BrainTurn.swift`, `PhoneModel.swift`'s turn code: call the entry, do not change it; if
there is no single entry, ask phone-turn, session_01E2FzvmcdoyYya81pLgZKom, to give you one), the crisis screen, the
hands, her memory.
Held-out files you never open: `Fixtures/intent_dev_gauge.json`, `testkit/evals/character/cases/missed.json`, the
reviewers' files under `docs/reviews/`.
