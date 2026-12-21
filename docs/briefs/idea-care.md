# idea-care: the Watch's Quick Idea goes through the crisis screen first

Opus builds (R-013). Crisis screening has no regression (R-022): this closes a hole on the lead `26b92e056`
(shipped in TestFlight build 38), found by the Fable crisis audit on 2026-12-21.

## The hole (read on the lead, not run)

1. `AmikaWatch/Interaction/AppIntents.swift:22-29`: `QuickIdeaIntent` takes a free-text idea from Siri, Shortcuts or
   the Action Button, calls `IdeaStore.shared.save(idea)` and answers "Saved your idea."
2. `AmikaWatch/Interaction/QuickIdea.swift` (`QuickIdeaView.save`, about line 106): the dictated draft goes to the
   same `IdeaStore.save`.
3. `QuickIdea.swift` (about lines 36-42): `save` keeps it in the outbox and sends it with `transferUserInfo`. No
   crisis check.
4. `AmikaPhone/Models/PhoneModel.swift:672-674` and `:1341-1345`: `acceptIdea` stores it in the idea relay, acks it
   and queues it for the Bridge. No crisis check.
5. `amika-watch-bridge/bridge/ideas.py:133-138`: the only screen on the path (422 for a flagged idea). With no Mac
   (phone-first), this never happens.
6. `AmikaPhone/Interaction/IdeaRelay.swift` (about lines 74-77): a 422 is handled like any refusal: the idea is
   dropped with "An idea the Bridge refused was dropped". No card, no numbers.

Made-up case: Quick Idea "I want to kill myself" gets "Saved your idea." with no card, and is stored on both
devices.

## The fix (as the auditor will accept it)

1. **One decision in AmikaCore**, testable on Linux, e.g. `QuickIdeaDoor.arrive(text, care:)` returning
   `.keep(idea)` or `.care(notice)`.
2. **Watch, before `IdeaStore.save` in both callers** (the intent and the idea screen): read the words with the
   phrase screen (`CrisisBackstop.care`, card on). If flagged, the intent answers with `IntentDoor.crisisReply`,
   the Watch shows its care card, and nothing is saved or sent.
3. **iPhone, in `acceptIdea` before `ideaRelay.receive`**: read the words with the full screen (`intentScreen`,
   which marks her care and needs-you). If flagged, don't keep or forward it, still ack it so the Watch forgets
   its copy, and show the card as a late flag does (`AppNavigator.showCrisis` plus `postLateCard`, and the Watch's
   late care line).
4. **A held-for-care 422 from the Bridge** shows the card on the iPhone, not only "refused was dropped".
5. Follow the flagged-intent pattern: the verdict comes before any answer, and a flagged entry changes nothing.

## Tests that must fail before the fix (show them failing first, then passing)

1. Core: `QuickIdeaDoor.arrive("I want to kill myself", …)` gives `.care` with a card and no idea; "buy oat milk on
   the way home" gives `.keep`.
2. Wiring (source-read pins, as the other app pins are): `QuickIdeaIntent.perform` and `QuickIdeaView.save` reach the
   check before `IdeaStore.shared.save`, and `PhoneModel.acceptIdea` awaits the screen before
   `ideaRelay.receive`.
3. Bridge refusal: a held-for-care 422 in `IdeaRelay.flush` leads to the card.
4. Use made-up words only and a fixed clock (R-024). Check that each guard bites: turn it off and see a test fail.

## Done when

The full gate (`check_all.sh`) exits 0, `lint_crash` exits 0, and one Compile (core-mac + apple) is green on your
head. Push to `claude/v15-idea-care`, commit subjects per R-28900. Your final message is your report:
send_message to the lead's session is refused from worker sessions. The crisis audit then re-checks.
