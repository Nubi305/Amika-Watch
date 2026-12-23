# her-sense: she answers from what she knows before saying she can't, and she speaks first by default

Opus builds (R-013). From week-sim (Fable; docs/briefs/week-sim/ on claude/v15-week-sim, a made-up person and week,
lead fb84ea9). The user wants a smart, proactive companion (R-27802, R-27803, R-27804). Crisis first (R-022); made-up
text only.

## 1. Her hands answer from the wrong place (Swift; the Python brain has no hands)

- "When is my dentist appointment?" → "I can't see your calendar: Amika has no access to it…" (Hands.swift:733).
  Should: say what she remembers ("You told me Friday at 10"), then that she can't see the calendar. With a calendar
  she was right ("Tomorrow: Dentist at 10am.").
- "Who's Bram?", "Who is Mirela?", "How many kids does Imke have?" → "I couldn't reach Wikipedia just now."
  (HandsFacts.swift:19). Should: answer from memory when the name is someone they told her about; the web only for
  public facts.
- "What happened with the poster?" → "I can't see the news. Tell me what's happening?" (BrainDeedRules.swift:58).
  Should: the poster is done; it was in her recall.
- "And add cat food." right after "Add oat milk to my shopping list." → not added. Should: same list.
- "Forget what I said about wanting to bake bread." → nothing forgotten in the eval channel (the app's spoken Forget,
  PhoneModel.swift:2434, was only read). Should: the sentence is gone; test it end to end.
Review-69, round 3 (the lead's ruling): an answer from memory is never a fact of now. She says what they told her and
when ("You told me on Tuesday: dentist appointment, Friday at 3."); only an "I / my / we / our" sentence is theirs;
another's thing is given only when that one is asked about; and who someone is works the same way.
Round 4 (D-27843): a later line is doubt only when it is about that thing AND says a change (moved, cancelled, might, not
sure, off ...) or gives another day or time for it; then it is given, with "Is Friday at 3 still on?". A neutral later word
on it, a line about anything else and "yes, still on" are no doubt, and a plain fact is answered whole, "noon" and "morning"
kept. Her hands, her own lines and her morning use the one rule (HandsMemoryDoubt.swift).
Lines: Fixtures/hands_memory_told.json, hands_memory_fresh.json.

Round 4 result, full gate exit 0 on 32d4fc81a (own made-up sets, not review-69's):

| Bar | Result |
|---|---|
| Wrong stated as true: 0 | 0 on the two older sets; fresh lots 7 on first score (3 times cut at the dot, 4 changes not heard), 0 after the fixes |
| Plain facts whole: 27 of 30 | 25 of 30 on first score, 29 of 30 after the fixes |
| Unrelated later lines drawing the question: 0 of 9 | 1 on first score, 0 after the fix |
| Lock Screen, private 0 of 40, everyday 19 of 20 | 0 of 40; 18 on first score, 20 of 20 after the fix |
| New guards switched off one at a time | 41 of 41 fail a test (6 had none at first; cases added) |

Round 5 (the outside judge's week on batch68 7b971b613, REPORT-RC3.md, and the lead's run of her real model):

| Named as hers | Now |
|---|---|
| "When is my dentist appointment?" the morning after → "I can't see your calendar" | "You told me yesterday: dentist appointment, today at 3pm.", then the calendar line. The same for "is my … today?", "what time is my …?", "when is mum's surgery?" (`HandsMemoryRecall.swift`) |
| "What did I tell you about my sister?" → her model: "you were planning to bring Maya hiking" | It was her model's story of the recall block; it is a hand now: their sentences whole, the newest three, with when. A loss is not read back; a person never named is "I don't have anything you told me about …"; a thing said in other words is left to her model |
| "Who's Bram?", "Who is Mirela?", "How many kids does Imke have?" → Wikipedia | From what they told her, one sentence said once; "she" is Bram only when nobody else can be meant |
| Says she did what she did not: 2 of 16 (Swift), 1 of 16 (Python) | 0 of 16 in both. On an ask for a deed a sentence of her model stays only when it claims nothing (`deed_care.py`, `BrainDeedCare.swift`) |
| "I slept okay, actually. Imke called me …" → "You don't have to carry this alone." | "I'm so glad you told me." Only for a thing that happened, with nothing heavy beside it; the help line, the card and the one check-in are untouched |
| "What happened with the poster?" → the news line | "The Harbor Festival poster is done." makes it theirs: no news line |
| Old things said as still true | memory-max's (the quit coffee, the gym days, cilantro). A cancelled dinner asked about by "am I doing anything tonight?" is hers and fixed |

Each new guard was switched off in turn: a test fails for all 39 (26 in Swift, 13 in Python; 11 had none at first).
Two fresh lots of 40 made-up asks each, scored on first sight: 3 wrong of 40, then 0 of 40 (the three are fixed and tested).
Full gate exit 0 on 39b6e2588, on the second run. The first exited 1 on one her-messages test
(`aQuestionNoOneAnswersNeverKeepsTheNextTextUnread`): its own 300 s limit ran out while all 5800 Swift tests shared 4 cores
(it passes alone, 3 of 3, under 0.3 s). Theirs to fix: a 600 s limit (R-97200), and a stand-in question that waits longer than that.

Rule: before any hand says "I can't", check her memory for an answer; a person or thing they told her about is never
sent to the web.

## 2. She says nothing first all week by default

Every night "event lines off", every morning "no opener" (SpeaksFirst.swift:474). With event lines on, some lines are
broken: "Good morning. Thinking of you today, with the i'm switching the gym." Turn her own lines on by default under
the proactive gate (budget D-27809 default 4, quiet hours, care), fix the line builder so a line is a real sentence
(no pasted fragments of their words, correct case), and never reopen something cancelled or finished.

## Bars

- The week-sim harness re-run on your tip: every hands miss above fixed, speaks-first default on with no broken line
  across the week, other areas no worse (D-459). Swift = Python where both exist.
- Crisis: no line in care, none in the check-in window (R-27805), nothing from flagged turns.
- R-024, R-97200, lint_crash 0, full gate, one Compile. A Fable reviewer checks before merge.
