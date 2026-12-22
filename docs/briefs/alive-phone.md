# alive-phone: she lives on the iPhone screen, wanders, and comes to get their attention

Branch `claude/v15-alive-phone`, from the lead (51d2b2879). Opus builds; a Fable reviewer reads before the merge
(R-013). Push with `[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in progress.
This is part of the working product now (the new decision on being visibly alive, R-27801's ninth journey).

## Why (the person's words, 2026-12-21)

"She is not moving or being active or being like a real companion. Why is that? She's supposed to be alive. She's
supposed to be active. She's supposed to be trying to talk to me or get my attention. She is not walking around inside
the application or outside the application. Why is she not walking around my iPhone?"

## What exists

Her drawn body and face with a life layer (`Shared/AliveBodyView.swift`, `Shared/AliveAvatar.swift`, BodyRig, BodyClip);
her private art pack's clips when the person has imported it (Settings, "Import Her Art"; the full-body switch turns on
when such a pack is installed); the walk clip with `own_head` and the 512-file cap (desk-life steps 6 and 7 on
`claude/v15-desk-life`: cherry-pick or merge only those); speaks-first; remind-me's proactive gate (budget D-27809).
On the Mac, desk-life makes her wander the screen: steal its ideas (DeskLife, DeskWorld), not its window code.

## What to build (one step each)

1. **She wanders the app.** Home is her space. She idles: breathes, blinks, looks around, glances at the person, shifts
   her weight, stretches, sits, and grows sleepy late at night. Every so often she walks across the screen and back
   (the walk clip when the pack has one, mirrored for the other way; the drawn body walks otherwise). The chat stays
   readable: she walks behind or beside it, never over the person's text.
2. **She greets them.** When the app opens or comes back she turns to them and says something short that fits the
   moment and what she knows ("You're back!", "How did the meeting go?"). The words come from her mind, the crisis
   rules hold, it's spoken if her voice is on, and opening the app counts as the person's prompt.
3. **She calls for attention.** When she has something (a reminder due, a follow-up, a thought within the budget) and
   the app is open, she walks to the front, waves, and a speech bubble says it. When the app is closed, that becomes a
   notification with her face (everywhere's work; use its API, don't duplicate it).
4. **She answers touch.** A tap: she looks up and smiles or waves. A long press: she comes close. A tap during a care
   moment gets calm, not play.
5. **No art pack?** Home shows a gentle card, "Bring her to life: import her art", with the steps, once, dismissible.
   Everything above still works with the drawn body.
6. **Cheap and safe.** Frame budget (no main-thread decoding; clip cache ≤ 64 MB, as now). Pause big motion in Low
   Power Mode and when the phone is hot. Respect Reduce Motion (she still lives, with smaller moves). No `!`, `try!` or
   `fatalError`; every escaping closure `@Sendable` (F-crash-27800). Nothing animates during a care episode except
   calm breathing (R-2200).

## Tests

UI tests with made-up art (never the private pack, D-009): frames change within 10 s of opening; she greets on open;
she walks and returns; Reduce Motion and Low Power cut the walk; the card shows without a pack. Give crash-storm the
journey "she's alive" for the product bar.

## Rules that bind this task

The new alive decision, R-27801, R-019 a real companion, R-015 her look, R-009/D-009 privacy (her art never in the repo,
tests or CI), R-022 crisis first, R-2200, D-27809 the budget, R-024, R-97200, R-2201 they/them, R-28900 commit subjects.
Push only to `claude/v15-alive-phone`.
