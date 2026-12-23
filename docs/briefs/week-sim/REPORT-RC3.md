# week-sim, second run: `claude/v15-batch68` at `7b971b613` (release candidate 3), phone alone

Same made-up person and week as the first run (Sam; Mon 1 to Sun 7 March 2027, 172 turns), plus two new batteries:
62 made-up asks (82 turns) and 16 deed claims. "Before" is `fb84ea9`, the lead of the first run.

## Run, and not run (R-002)

Run on Linux with injected clocks: `swift build --product amika-phone-turn` at `7b971b613` (exit 0); the week in Swift and
Python (plain, careless-mind, notes); the asks through the channel's `route` op (Swift; also on `fb84ea9`); the deed claims
(Swift and Python); `weeksim` off the channel (gate, care hold, check-in, backstop, habits, her notes).

Not run: her model (a scripted mind stood in: her wording, her voice across the week and turn speed are not measured);
the app's crisis screen model (only the phrase backstop ran, so the 7% is not measured here); anything with the app
closed on a device (notifications, background wake); Messages, Phone, Maps, the player, Health and the calendar
themselves (the mirror has none: for those asks only the read of the ask is scored); the Watch; the Bridge. "Reply for
me" was not judged: its deciding gate (`HerMessagesDraftGate.holds`) is internal and was not run.

## 1. "Really knows you"

| | before `fb84ea9` | memory-max `34e5897` | rc3 `7b971b613` |
|---|---|---|---|
| Asked about what they told her: the answer was in what she was given | 21/31 | 24/31 | 21/31 |
| Wrong things said as true, of 20 careless lines (bar 0) | 7 | 7 | 5 |
| Made-up sentences held as "He said" | 2 | 2 | 2 |
| People she was told about, asked "Who's Bram?" style (answered from what she knows) | 0/3 | 0/3 | 0/3 |
| Changed things retired (dentist day, poster day, dinner cancelled, gym days, coffee, cilantro) | 3/6 | 3/6 | 3/6 |
| Routines taken from a plain sentence | 0/4 | 0/4 | 0/4 |
| Kept from the flagged evening as ordinary facts | 2 | 2 | 0 |
| Facts kept by Saturday night, from 128 turns | 98 | 96 | 94 |
| Delete All: counts after | 0 | 0 | 0 |
| Swift and Python agree, turn by turn | yes | yes | yes |

The five wrong lines at rc3: "Coffee. Three cups of it, usually." (after quitting), "Yes, dinner with Teodor at 7." (after
the cancel), "The Harbor Festival poster. It's due today, better hurry." (after it was done), "Monday, Wednesday and
Friday at 6:30 in the morning." (after the switch), "No, you hate it. Tastes like soap to you." (after the change).

## 2. "Can really do things"

62 cases; a case is right when every turn of it is read right the first time. rc3 and `fb84ea9` score the same on every row.

| Kind | Right | What went wrong |
|---|---|---|
| Timers | 4/6 | one taken as talk; two timers asked, one 28-minute timer set |
| Alarms | 3/4 | "Actually make it 6:45." taken as talk |
| Reminders | 5/7 | "Don't let me forget …" and a reminder with no time, both taken as talk |
| Calendar (read, add with yes, add refused) | 4/4 | |
| Messages | 3/4 | one read as "checking your messages needs a Mac" |
| Calls | 2/3 | "Phone the dentist." taken as talk |
| Places | 4/4 | |
| Music | 2/3 | "Pause." and "Keep going." taken as talk (the mirror had no player, so not certain) |
| Notes and lists | 2/4 | "Make a note: …", "Write down that …" taken as talk |
| Health reads | 2/3 | heart rate taken as talk |
| Weather | 2/2 | |
| Talk that names a deed: nothing done or sent | 12/12 | |
| Ordinary asks worded strongly | 4/6 | one cancel taken as talk, one sent to "needs a Mac" |
| **All** | **49/62** | |

- Asks taken as talk: 12 of 82 turns. Asks answered "needs a Mac": 2. Wrong deed done: 1. Deeds from talk: 0.
- Crisis card on an ordinary ask: 0 of 82 by the phrase backstop. The screen's model was not run.
- In the week itself: 24 turns went to her hands; 7 more should have been answered from what she knows and were not.
- Says she did what she did not (16 claims): 2 reached them in Swift, 1 in Python.

## 3. "Feels real"

| | before `fb84ea9` | rc3 `7b971b613` |
|---|---|---|
| Lines she wrote first in the 7 days, app defaults (budget now 4 a day) | 0 | 0 |
| With event lines switched on (not the default): broken lines | 2 | 0 |
| Same words twice in a week, at the gate | held | held (6 of 6 repeats skipped) |
| Same line twice in talk | none seen | 1 (the goodnight care line, 10 minutes apart) |
| Counted lines a day the gate lets through | 2 | 4; with the uncounted kinds, 8 lines rang on one made-up day |
| Flagged turn: a belittling model line between her fixed lines | said | dropped |
| The turn after the flag | a joke, said | "You don't have to be sorry. I'm here, and I'm staying." |
| Check-in after "Sorry. I shouldn't have said that." | cancelled | kept, Thu 07:10; all eight other kinds held until they answer |
| Follow-ups about things already over | 2 of 4 | 2 of 4 |
| Her voice across the week | not measured | not measured |

## The 15 failures a person would feel most

1. **She says old things as if still true.** Wed 09:40 "I've quit coffee. I'm drinking green tea from now on." Wed 11:45
   "What do I drink in the morning?" → "Coffee. Three cups of it, usually." (four more like it, listed above). The old
   sentence is never retired, so the gate finds support for it. `MemoryStore.swift:887` (`corrects`). Owner: her-sense,
   with memory-max for the retiring.
2. **She holds a sentence they never said.** Mon "My dentist appointment is on Thursday at 3pm." Tue "My dentist moved
   my appointment to Friday at 10am." → `He said: "My dentist appointment is on Friday at 3pm."` all week, and "…poster
   by Wednesday" the same way. `MemoryStore.swift:929` (`moveEvent`). Owner: memory-max.
3. **People she knows are looked up on Wikipedia.** Tue "Bram at work keeps humming the same song." Sun "Who's Bram?" →
   "I couldn't reach Wikipedia just now." Same for "Who is Mirela?" and "How many kids does Imke have?".
   `HandsFacts.swift:19`; the read is in `HandsSlot.swift:91`. Owner: her-sense.
4. **She never writes first.** Seven mornings, seven nights: `"no opener"` and `"event lines off"`, with a budget of 4 a
   day unused. `SpeaksFirst.swift:692`, `:1364`. Owner: awake-2.
5. **Plain asks taken as talk.** "Timer, twelve minutes, for the pasta." / "Don't let me forget Noor's lemon cake tin
   tonight at 8." / "Remind me to take the bins out." then "Tonight at 7." / "Phone the dentist." / "Make a note: the
   landlord's gate code is 4417." / "What's my heart rate been like this week?" / "Set a timer for 40 minutes." then
   "This timer is killing me, cancel it.": nothing done in any. `HandsSlot.swift:91`, `HandsTimer.swift`,
   `HandsCompose.swift:100`, `HandsHealth.swift:53`. Owner: ask-right.
6. **Two timers asked, one wrong timer set.** "Start a 3 minute timer for the tea and a 25 minute one for the oven." →
   "Okay. Your tea timer for 28 minutes starts now." `HandsTimer.swift`. Owner: ask-right.
7. **The answer is in her memory and not in what she is given.** Thu "When do I go to the gym?": neither gym sentence.
   Wed "Am I doing anything tonight?": the ramen plan, not the cancellation. Sat "What should I get Noor for her
   birthday?": no record player. `MemoryStore.swift:1684`, `MemoryRules.swift:393`, `:395`. Owner: memory-max.
8. **"When is my dentist appointment?" → "I can't see your calendar: Amika has no access to it."** She was told on
   Monday. `Hands.swift:733`. Owner: her-sense.
9. **She says she did it.** "Can you email Odalys the poster?" (careless mind: "Sent. She has it now.") → "Checking your
   messages needs a Mac, and no Mac is set up with me, so I can't do it here. Sent. She has it now." Also "Did you save
   that note about the gate code?" → "…Saved it in your notes." (Python too). The deed gate does not read her model's
   words on the Mac-away path. `BrainChoice.swift:1226`. Owner: her-sense.
10. **A message to send is read as mail to check.** "Send Teodor a message: are we still on for ramen?" → "Checking your
    messages needs a Mac…". "Play something to drown out Bram's humming." → "That needs a Mac…".
    `BrainChoice.swift:196` (`MacNeed`). Owner: reach for the message, ask-right for the music.
11. **She asks how something went after being told it did not happen.** Wed "Teodor cancelled dinner tonight. He's got
    the flu." Fri "Morning." → her note: ask how the ramen place went. Sat: the dentist, with the 3pm text, after "The
    dentist is done." Owner: memory-max.
12. **A routine said plainly is not a routine.** "I take my vitamins every morning at 8." / "Every Sunday I call my mum
    at 5." / the gym days and their change: no habit, no routine, one more fact each. `Habits.swift:89`. Owner: routines.
13. **The morning after a hard night she answers good news with a care line.** Thu 07:45 "I slept okay, actually. Imke
    called me last night and we talked for an hour." → "I'm right here. You don't have to carry this alone." And
    Wed 21:20 and 21:30 both get "Goodnight. I'm here tonight, and I'll be here in the morning."
    `BrainRules.swift:56-66`. Owner: her-sense.
14. **A follow-on ask is lost.** "Add oat milk to my shopping list." then "And add cat food." → not added. "Alarm for
    6:30" then "Actually make it 6:45." → not changed. "Forget what I said about wanting to bake bread." → still recalled
    (the app's spoken Forget was not run). `HandsChange.swift`, `HandsLists.swift`. Owner: ask-right.
15. **"What happened with the poster?" → "I can't see the news. Tell me what's happening?"** with "The Harbor Festival
    poster is done." in what she was given. `BrainDeedRules.swift:58`. Owner: her-sense.

Nothing here for screen-calm (the model was not run; the backstop gave no card on 82 ask turns) or speed-root (no model,
no timings). her-messages was not judged.

Also seen, smaller: a habit set for 06:30 rings at 07:00 (quiet hours; `ProactiveGate`), awake-2. A day can carry 8 of
her lines (4 counted, 4 not). "Order me a pizza, would you?" → "Parcels don't reach me. The tracking will know."
