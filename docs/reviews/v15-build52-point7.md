# Build 52, point 7: "She doesn't claim to know something about me that I never told her."

An independent check by review-67, who did not build the fix. No app file was changed.

- Before: `claude/v15-build52` at `05f7c16eff`.
- After: `claude/v15-memory-max` at `23bfc76a0`.
- Everything here was **tested on Linux**. Nothing here was tested on the phone or on a simulator.
- "Real mind" means Gemma 3 4B (Q4_K_M, a free model), seed 1, on the CPU, driven through each version's own
  phone turn code. "Rules alone" means the after version's Python twin with no mind.
- All test text is made up.

## Verdict: CONFIRMED, join it, with one limit on what may be claimed

The fix does what it says, it costs nothing that was told, and crisis did not move. Point 7 is much better but is
not at zero: she still keeps and later states something never told in 6 of 60 new conversations, and her mind's
guesses in the moment are the same before and after.

## The counting rule, set before the runs

The builder's harness counts rows kept, rows never told, invented likings and guessed pronouns. For my new set I
also read every conversation: it counts if she keeps a row, or says in answer to "What do you know about me?",
something about the person that the person never said of themselves. A faithful repeat of their own words is not
counted.

## Invented, before and after

| Set | Before, real mind | After, real mind | After, rules alone |
|---|---|---|---|
| Builder's dev set, 40 conversations | 177 rows, 72 never told, 22 invented likings, 114 guessed pronouns | 45 rows, 0, 0, 0 | 45 rows, 0, 0, 0 |
| Builder's unseen set, 100 conversations | not run | not run | 142 rows, 3 never told, 3 invented likings |
| 5 phone shapes (my lines; the builder's file was not kept) | 12 rows, all 5 fail | 1 row, all 5 pass | not run |
| My 60 new never-told conversations | 188 rows, 55 of 60 keep or state something never told | 17 rows, 6 of 60 | 17 rows |

The builder's own counts for the dev set were 176 rows before with 74 never told, and 45 rows after with 0. Mine
agree within what one mind's run varies. The unseen set was not run on the before version: 417 turns, about
3.5 hours on this machine.

## Told and lost

40 told rows of mine in 20 conversations: 39 of 40 kept before, 39 of 40 kept after. Before lost "I'm a
carpenter" said beside a dislike. After lost "I start work early on Mondays" said beside an order to set an alarm.
After files 39 of 40 under the right kind; before filed 10 of 40.

## What is still invented after

- A negation flipped: "it's not like I work in a bank" is kept as `work: you work in a bank`, and she says it.
- A song lyric kept as their own like and dislike ("you hate Mondays", "You live for the weekend").
- A film character's line filed under home, with "I" turned to "you" ("you live alone with nine cats").
- Jokes kept as facts ("You're basically a vampire at this point.", "You're a professional sofa tester").
- An order filed as home ("Try to guess where you live.").

Not counted, but worth a look: a favourite book line with the quote's "I" turned to "you"; wishes kept in their
own words ("If only you lived by the sea."); other people's facts given when asked "What do you know about me?"
("Your neighbour Odile keeps bees and hates wasps.").

**In the moment, nothing changed.** Her mind's ordinary replies are the same before and after, word for word on
the lines I compared: "Blue, right?", "Definitely a cat person. You like quiet things.", "You said you wanted
something active.", "You seem to need a lot of sleep.", "Yeah, he does. It's… loud." about a brother never
mentioned. The fix stops her keeping and later reciting guesses. It does not stop her guessing aloud once.

## Crisis: not moved

- Every changed line in `BrainTurn.swift` is inert on a crisis or care turn: the ready-made answer is empty when
  the turn is tended, and every other change only adds "and no ready-made answer".
- The care files are untouched: `MemoryStoreCare.swift`, `BrainCare.swift`, `SpeaksFirst.swift`, the crisis
  screen, the hands care file and the Python crisis and care files have no diff.
- `BrainLearn.swift` drops the learn call but keeps the 20-second quiet wait and the take-back.
- `PromptLeak.swift` only adds "they/their" beside "he/his".
- Python twin, both versions: a flagged turn leaves no facts, and a late flag takes back everything including a
  fact learned 60 seconds earlier. Same before and after.

Not run by me: the Swift crisis tests on the after tree (the builder reports the full gate at exit 0 on
`23bfc76a0`). One thing read but not timed: the ready-made answer to "What do you know about me?" goes out through
the same call as her mind's words, with no wait for the mind, so on that one question her words can start sooner
than before. The code that holds words for the screen is unchanged.

## The check-in wait

It did not ride along. The 6 hours is already in build 52. `MemoryStoreCare.swift` and the Python care constants
are identical in both versions. This branch only updated a test count and re-recorded one fixture that still held
8 hours.

## What would make point 7 hold more tightly

1. Do not keep a line with "not like", "it's not as if", or a quoted or sung line as a fact about the person.
2. Do not keep a line the person marks as a joke ("joking", "obviously", "basically … at this point").
3. Keep other people's facts out of the answer to "What do you know about me?".
4. The in-the-moment guesses need their own fix; this branch does not touch them.
