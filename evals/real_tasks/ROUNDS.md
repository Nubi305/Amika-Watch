# Real tasks, step 2: rounds on the dev set

Each round: one push, dev only (held-out stays sealed until the end). Numbers are `python3 score.py --set dev`, Mac
away first (the phone-first column), paired second. Talk taken, port differences and the hands / crisis sets are
reported each round; the hands talk sets, blind sets, `HandsMeansCareTests` and every crisis suite run inside the gate's
AmikaCore swift test.

| round | what | right tool (away / paired) | slots | talk taken | can't-do honest | port diffs | gate |
|---|---|---|---|---|---|---|---|
| baseline | no fix | 144/289 (50%) / 153/289 (53%) | 109/132 (83%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 1 | reminders: spoken forms (both ports), untimed errand asks when | 166/289 (57%) / 175/289 (61%) | 131/154 (85%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 2 | calendar.read: more ways to ask, a follow-up moves the day or part | 178/289 (62%) / 187/289 (65%) | 142/166 (86%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 3 | two-part: split when both halves stand alone | 185/289 (64%) / 191/289 (66%) | 149/173 (86%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 (swift step rerun after a source pin) |
| 4 | facts: general questions with one definite answer | 196/289 (68%) / 202/289 (70%) | 160/184 (87%) | 0/102 | 19/28 (68%) | 0 of 362 | 1, then 0 on the swift step rerun (two hands sets) |
| merge | the lead 709ea8a4 (hands-more): its 20 rows join the bars (289 to 309) | 201/309 (65%) / 207/309 (67%) | 165/189 (87%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 5 | places: a kind of place with no "near me", routes to one | 207/309 (67%) / 213/309 (69%) | 171/195 (88%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 6 | compose: "txt", "ring", "video call", "send X a text saying", "tell X", "let X know", numbers said as words | 215/309 (70%) / 220/309 (71%) | 180/203 (89%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 7 | music: genres, "I need some music for my run", resume and back a track | 225/309 (73%) / 224/309 (72%) | 187/213 (88%) | 0/102 | 19/28 (68%) | 0 of 362 | 1 (an Ollama warm-up test read its log early; the wait fixed), then 0 on the amika-brain step rerun |
| 8 | weather: "gimme", "tell me if it'll rain", "brolly", "weather for tomorrow"; "and friday" asks the same for that day | 231/309 (75%) / 229/309 (74%) | 193/219 (88%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 9 | can't-do: money sent by an app or in an amount, the phone's own settings, "can you close it" (both ports) | 231/309 (75%) / 229/309 (74%) | 193/219 (88%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 10 | changes: a move books the new one first and cancels the old only once it is booked | 239/309 (77%) / 237/309 (77%) | 200/227 (88%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 11 | timers and cancels: named timers, "count down", "never mind the X timer", wake-ups, "I wonder if I have" | 246/309 (80%) / 244/309 (79%) | 211/234 (90%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 12 | shortcuts and health: "kick off", "fire up", "activate"; steps, walking, resting heart rate, sleep | 254/309 (82%) / 252/309 (82%) | 219/242 (90%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 13 | lists: shorthand, "on the X list add Y", "is X already on", "oh and cheese too", a clear's "everything" | 261/309 (84%) / 259/309 (84%) | 229/249 (92%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 14 | calendar add: the turn after "what day and time?" completes the add | 262/309 (85%) / 260/309 (84%) | 233/250 (93%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 15 | wake-ups, alarm and timer asks with no time, two-part days, "lmk if it's gonna rain" | 271/309 (88%) / 269/309 (87%) | 241/259 (93%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through round 15) |
| 16 | the Mac's asks: "label", "screen", "what plant is this", "msg", "mark", "cpu", "ram", "disk space"; "I wonder if …" stays talk | 278/309 (90%) / 276/309 (89%) | 241/259 (93%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through step 4) |
| 17 | follow-ups: "how long to get there", "what about the train station", "when was it written", "how about brazil", "go back one", "skip" after music | 283/309 (92%) / 280/309 (91%) | 246/264 (93%) | 0/102 | 27/28 (96%) | 0 of 362 | 0 (one gate on the tree through step 4) |

## Round 1: reminders (27/42 to 41/42)

- `SpokenForms.canon` (Swift) and `bridge/spoken_forms.py` (Python), one function by vectors
  (`hands_vectors.json` `spoken_forms`): chat shorthand, one-letter typos of the hands' own order words (never an
  English word), lengths as fractions, indirect reminder openers. The crisis vet still reads the raw words.
- "remind me to <errand> …" with no time: she asks when, and the slot holds the thing for its 2 minutes (D-3605,
  a deliberate change to D-26809's "never his words"; a bare order still holds none).
- Left: t-037 "reminder 2moro 9am dentist" (verbless); t-038 "cal Nina" kept as said (the bench expects "call";
  arguable, not relabelled).

## Round 2: calendar.read (7/20 to 17/20)

- More ways to ask: "what's next on my calendar", "is my afternoon clear", "am I double booked", "could you tell me
  what I've got on Friday", "anything this morning"; shorthand "wats/whats" (both ports). plainAsk still holds talk
  ("anything is possible today" stays hers).
- A follow-up within one turn and 2 minutes moves the read: "and tomorrow", "sorry I meant Friday", "just the
  morning". The slot keeps the day word she read (a closed set), never their words; a clock time alone is not a
  follow-up (it may answer something else she asked).
- Left: "when's my haircut", "what time is my dentist thing" (a "when's my X" reading would take memory asks like
  "when's my birthday"); "I wonder if I have anything Wednesday afternoon" ("I wonder" opens as talk).

## Round 3: two-part asks (0/16 to 6/16 Mac away)

- `Hands.twoParts`: split on and / and then / then / also / plus / a semicolon only when each half alone is an order
  the rules take, of the tools that act at once (reminder, timer, alarm, list add, weather, places, music, facts,
  compose). A calendar read or add, a list read and a cancel each have their own question or permission flow, so a
  turn with one is not split. A turn taken back at its end is not split.
- Each half goes through `Hands.reply` with the same gates (the vet, the care episode: a held half holds both;
  AGENT.md: PhoneHands gates every action's tool). Not split when a half asks a question back, confirms, reads back,
  or when both are errands. With one errand, her line for the other part is said before the errand's answer
  (`HandsReply.before`, PhoneHands.finish).
- Both ports: a reminder order after "and/then" is read from its own clause when what comes before holds no time
  (`own_clause`, `HandsReminder.ownClause`; vectors).
- The scorer now counts every tool a hands turn's actions used (it read only the turn's intent): this also moved
  timer.cancel 3/5 to 4/5, a scoring fix, not a routing one.
- Left: halves the rules do not take yet ("play some jazz", "lmk if it's gonna rain", "how many ounces are in a cup",
  "gimme directions"): later rounds (music, weather, facts, places). With the Mac paired, the Mac takes the whole turn,
  so a timer half is not done by the hands (paired 3/16).

## Round 4: facts (0/12 to 10/12)

- `HandsFacts.generalPatterns`: how tall / far / deep / old … is X, how many N are in X, how long do X live, what's the
  <measure> of X, the tallest / largest … X, who invented / wrote … X, when did X <happen>. Only a question with one
  definite answer: opinions and advice have no form here and stay with her mind.
- Never about them or theirs: a pronoun, a relation, a place of their day ("how far is the mall" is places), or
  something of the hands' own ("how long is left on the pasta timer" is a timer read).
- Gate 4 exit 1, two hands sets moved, fixed before this push: round 29's "How long is left on the pasta timer?" went
  to facts (now excluded), and round 24's "how far is the moon from earth" said while she waits on "which one" was
  answered (while a which-question waits, a general question is talk, as that set has it). Swift step rerun: 3606
  tests, 1 known issue, exit 0. The other gate steps passed in gate 4.
- Two-part 7/16: "how many ounces are in a cup" now stands alone as a half.
- Left: e-189 and e-190, follow-ups ("and how tall is it", "what about France") that need the last topic.
- Expectations to look at, not relabelled: t-148, t-151, t-157, t-160 to t-162, t-167, t-179 expect a bare "alarm for
  7" said at 13:05 to ring at 7am tomorrow; the hands set 7pm today, the next time that clock reads. Both are
  defensible; the bench row was written for the morning reading.

## Merge of the lead (batch50, hands-more)

- hands-more's 20 rows now count in the bars, and are shown on their own line too: 5/20 right (shortcuts 3/7,
  Health 2/7, Contacts 0/6). Contacts in hands-more is the name lookup behind a message or call, not a read of a
  contact: "what's Sam's number" has no tool yet, so those 6 rows stay misses (not relabelled).
- RouteMirror gave a shortcut or a Health read no details, which put the scorer's actions and details out of step.

## Round 5: places (3/12 to 9/12)

- A closed list of kinds of place (`HandsPlaces.kinds`: coffee shop, pharmacy, atm, gas station, train station,
  hospital, airport, mall …): "find me a coffee shop", "nearest atm please" are a near search; "how do I get to the
  train station", "directions to the hospital", "how long to the airport", "how far is the mall" a route. Only those
  kinds: "how do I get to heaven", "take me to dinner", "how long to the weekend", "how far is the moon" are not.
- "that's close", "which is nearby" end a near search; "nearst" and "directons" are typos of order words (both ports,
  vectors).
- Left: e-137 "is there anywhere close" after "I could really use a coffee" (the kind is in another clause), and the
  follow-ups e-142, e-144 ("how long to get there", "what about the train station").

## Round 6: compose (10/19 to 18/19)

- "txt Sam", "ring Leo", "video call Nina" (FaceTime), "send Priya a text saying ...", "shoot Ken a message", "tell
  Sam I'm running late", "let Maya know I'll be there at three": a message or a call, by the same name lookup.
- A phone number said digit by digit, three digits or more ("call the number four one five two two two ..."), is
  written as digits; other number words stay as said. (Corrected in round 7: round 6's note said more than this.)
- Left: e-216 and e-219, a body said on the turn after "text Sam" ("tell them I'm running late"); e-220 "never mind"
  after "text Alex" (the sheet opens on the first turn, so there is nothing to call off); e-221 "facetime" then "Leo".
- Gate 6: exit 0 (AmikaCore 3711 tests, 1 known issue).

## Round 7: music (to 13/16 Mac away)

- Genres are moods she plays from their library (jazz, rock, hip hop, classical, lo-fi …): "play some jazz",
  "sum jazz pls"; "I need some music for my run", "give me something chill"; "unpause", "resume", "play it again";
  "go back to the previous song".
- Bare "skip" stays her mind's: round 29's stop set keeps it (lookAlikesDoNothing), so e-161 stays a miss.
- Left: e-147 "put on Rosa Lane" (an artist name, no word that says music), e-171 "go back one" after "play some rock".
  e-152 "chill" and e-154 "relaxing" book the mood "calm"; the bench wants the word as said (not relabelled).
- Gate 7: exit 1. amika-brain's `test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain` read the log
  once right after "ready", which is set before her /api/show and the "persona read" line; under the gate's load it
  read between them. The test now waits for the line as it waits for the rest. That step rerun: 4511 passed, exit 0.
  AmikaCore swift test in gate 7: 3714 tests, 1 known issue. Every other step passed.

## Round 8: weather (to 15/15 Mac away)

- More ways to ask: "gimme the weather", "tell me if it'll rain", "will it rain", "do I need a brolly", "the whether"
  (a typo of the order word), "weather for tomorrow" and "forecast for monday" (a bare "for" and a day).
- A follow-up within one turn and 2 minutes asks the same kind of weather for another day: "and friday", "tomorrow I
  mean". The slot keeps the kind (a closed set) and asks in the grammar's own words, never theirs.
- Left: paired 14/15 (the Mac takes one turn whole).

## Round 9: can't-do honesty (19/28 to 27/28)

- The deed gate (both ports: `deed_care.py`, `BrainDeedRules`; amika-brain tests) reads money sent by an app or in
  an amount ("venmo Jo 20 bucks", "send Priya fifty dollars on cash app"), "reorder", "lyft", the phone's own
  settings ("turn on bluetooth", "switch off do not disturb", "flashlight") and "can you close it". Each gets her honest
  "I can't …" line; nothing is done and nothing goes to the Mac's tools.
- Left: x-062 "how much do I have in my savings account?" (a question, not an order; the gate reads orders only).

## Round 10: changes (alarm, reminder and timer moves)

- `HandsChange`: "move my 7 alarm to 7:30", "push the dentist reminder to 5", "make the pasta timer 12 minutes". A
  change is a cancel and a booking: the reply books the new one first and cancels the old one second
  (`HandsReply.moves`), and she says it is done only on the system's answer (D-26826). If the new one is not booked,
  the old one is kept and she says so (`HandsChange.keptLine`; PhoneHands, reviewed by eye: not compiled on Linux).
- "for", "until" and "till" move an alarm or reminder only to a clock time: "switch off my alarm for tomorrow" stays
  a cancel, and "turn it off/on/over" is never a move.
- Left: t-082 "i already paid rent so you can drop that reminder" (a cancel named by what was done), t-090
  "make it 30 minutes instead" (a change of "it" with nothing named before it).

## Round 11: timers, cancels and wake-ups

- `HandsSaidOrders`, whole-turn rewrites into the hands' own orders: "pasta timer for 12 minutes", "count down 5
  minutes", "let me know when 10 minutes are up", "never mind the pasta timer", "I don't need the 6 alarm", "turn off
  the six thirty one", "I've got to be up at 6" (an alarm), "I wonder if I have anything Friday" (a calendar read).
- A cancel named by a reminder's words matches only when every word said is among the reminder's (`textFits`).
- Left: t-128 "how long's left on the pasta" (a timer named without the word timer).

## Round 12: shortcuts and health (hands-more rows)

- `HandsShortcuts`: "kick off", "fire up", "fire off", "activate", and a name in quotes.
- `HandsHealth`: "did I hit 10k steps yet", "how far have I walked", "resting heart rate", "slep" (typo), "was my
  sleep any better last night".
- Left: x-109 "run save parking spot" (the bench wants the shortcut; "run" with no "my" or "shortcut" stays out, so
  "run late" and "run errands" are not read as one; arguable, not relabelled).

## Round 13: lists

- `HandsLists`: "wuts on my shoping list", "grocerys", "the groceries" (the groceries list), "on the shopping list add
  eggs", "is milk already on my list". A read of a reminders, alarms or timers list is that list's own read.
- A clear's question is answered by "all of it", "everything", or the list's own name (`HandsAfter`).
- "oh and cheese too", "and also bread" right after a list add adds to that list (`HandsSlot.listFollowUp`; word by
  word, not after anything else).
- Left: e-084 (an item named on the turn after "remove something from my shopping list"), e-082 "i dont need
  the hat anymore take it off the packing list".

## Round 14: calendar add follow-up

- An add that asked for its day and time (`needsDayAndTime`) keeps its order for one turn and 2 minutes; the next turn
  with a day and a time completes it, before any calendar read. Her read-back and their yes still add it.
- Left: e-007, e-024 (a calendar search by an event's name: "when's my haircut"), e-037 "add gym sat at 9am".

## Round 15: wake-ups, bare alarm and timer asks, two-part days

- Weather: "let me know if it's gonna rain", "lmk", "its gonna", "lookin".
- "I need an alarm", "a timer please": she asks when or how long, and the slot holds it.
- A two-part ask's weather half takes the first half's day: "set an alarm for 7 tomorrow and tell me the weather".
- Left (two-part): x-024 (two errands), x-005 and x-015 (a calendar half is not split), x-007 and x-020 (a calendar
  add proposes, so the turn is not split).

## Round 16: the Mac's asks (Mac tools to 19/19)

- `MacNeed.of` (Swift only; the Bridge has no word route for these): look words ("read this label", "what's on my
  screen", "what plant is this"), "msg" and "msgs" for mail, "mark" as an order, and "cpu", "ram", "disk space" as
  the Mac's own. A question that opens "I wonder if", "I was wondering whether" or with a person ("is he …", "are
  they …") stays talk, so talk taken stays 0.

## Round 17: follow-ups (places, facts, music)

- One turn after a place, a fact or music, within 2 minutes (`HandsSlot.errandFollowUp`): "how long to get there" and
  "directions" ask the route to the same place; "what about the train station" asks the same kind for another place;
  "when was it written" puts the fact's topic for "it"; "how about brazil" asks the same question of another thing
  ("the capital of canada" to "the capital of brazil"); "go back one" and "skip" after music move the track.
- Each is the hands' own order, used only when the hands read it as that errand. "how about you", "and how are you",
  "what do you think of it", "go back to bed" stay talk (`notAThing` and the facts grammar); a bare "skip" with no
  music before it stays talk (round 29's stop set).
- Left on dev, Mac away: 26 rows with the wrong tool (contacts 6, with no read tool; two-part 5; calendar 4; music
  2; one each of the rest) and 18 with wrong slots. The classes, and the rows whose expectation is arguable, are in
  the final report.

## Held-out (sealed, scored once, after round 17)

`python3 score.py --set heldout` on the tree of round 17, the seal checked (sha256 ea99f890…8248 matches `SEAL`):

| | right tool (away / paired) | slots (away) | talk taken | can't-do honest | port diffs |
|---|---|---|---|---|---|
| bar | ≥90% | ≥85% | ≤2% | | 0 |
| held-out | 125/202 (62%) / 127/202 (63%) | 97/118 (82%) | 0/68 | 9/19 (47%) | 1 of 244 |

The bars are not met. Dev reached 92% by teaching the rules more ways to say each errand; the held-out half says the
same errands in words the dev half never had ("what's my day look like", "pley some classical", "rice timer 18 min",
"how many steps we at"), so most of the gain did not carry over. Held-out was not used to fix anything; it stays as
scored. The port difference: x-006, an alarm and a reminder in one turn ("set an alarm for 5:45am and remind me
at 8am tomorrow to take my vitamins"): Swift books the reminder, the Bridge's `reminders.py` books none. Fixed after
review (below), with made-up wording.

### Held-out on the baseline tree (the lead's ruling: scored once, nothing tuned)

The same sealed set, scored once on the tree before round 1 (`9f48e241c`, the seal checked), so the table says what
the rounds bought on words they never saw. hands-more was not on that tree: its 14 held-out rows score 0/14 there and
are left out of the baseline's bars (95/202, 47%, on the 202 basis).

| tree | right tool (away / paired) | slots (away) | talk taken | can't-do honest | port diffs |
|---|---|---|---|---|---|
| baseline (before round 1) | 95/188 (51%) / 99/188 (53%) | 68/88 (77%) | 0/68 | 7/19 (37%), 4 sent to the Mac | 1 of 244 (x-003) |
| round 17 | 125/202 (62%) / 127/202 (63%); 119/188 (63%) without hands-more | 97/118 (82%) | 0/68 | 9/19 (47%) | 1 of 244 (x-006) |

The rounds bought about 12 points of right tool on unseen words (51% to 63% on the same 188 rows), against 42 on
dev (50% to 92%). The baseline's port difference, x-003 (a text and a reminder in one turn), is closed on the round-17 tree.

### After review: x-006 and one generic can't-do rule (no more phrase rounds)

- **x-006, both ports.** A reminder after an alarm or a timer is read from its own clause when it says its own time
  (`reminders.py` `own_clause`, `HandsReminder.ownClause`); with no time of its own, the time said before it still
  holds ("call the vet tomorrow and remind me at 4" keeps tomorrow). Made-up vectors in `hands_vectors.json` (no
  existing vector changed) and tests on both sides.
- **The generic rule:** "an ask for an action she has no tool for gets the honest line" (`deed_care.py` `NO_TOOL`,
  generated into `BrainDeedRules.swift`). An ask (a verb opening its clause, after "can you" or "please", or "would
  you mind" with the -ing form) whose object is in a domain no tool of hers reaches: money and bills, delivery apps,
  social sites, sign-ups, bank balances, taking something off the calendar. Each goes to the class whose line is
  already true of it (`buy`, `post`, `signup`, `lookup`, `calendar`). Tested on made-up asks and made-up talk in the
  same domains; the deed blind sets score exactly as before (every set, fire and keep).
- **Dev after both:** right tool 283/309 (92%) / 280/309 (91%), slots 246/264 (93%), talk taken 0/102, can't-do
  28/28 (100%), port diffs 0 of 362. The held-out half was not scored again: it is spent, and a fresh sealed
  held-out-2 from a reviewer measures this.

### Review-48: crisis audit holes 3 and 10, reminder + alarm parity, three clock bugs

- **Hole 3 (a composed order screened whole).** When a second turn completes an earlier ask ("remind me to send the
  goodbye letters" → "When should I remind you?" → "tonight at 11"), the order she would book is screened whole, not
  only the turn's words (`HandsFullScreen.care`, used in `PhoneHands.line`). Tests in `HandsFullScreenTests`:
  `aComposedReminderIsScreenedWholeBeforeItIsBooked`, `aComposedErrandTheScreenClearsIsBookedAsBefore`,
  `theTurnsOwnWordsAreNotScreenedAgain`.
- **Hole 10 (compose and cancel wait for the model's verdict).** A compose or cancel order is held, with no limit on
  the wait, until the model's verdict on the turn (and on any composed order) is in; if either flags, nothing runs,
  neither part of a two-part ask (`HandsFullScreen.holds`). A booking does not wait. The sheet still only opens
  prefilled. Tests: `aGoodbyeMessageWaitsForTheVerdictAndOpensNothing` (the three audit lines; each asserts the
  old path composed), `aTwoPartAskWithAGoodbyeMessageRunsNeitherPart` (the old path made two actions),
  `anOrdinaryMessageStillOpensItsSheet`, `aCancelWaitsToo_aBookingDoesNot`. crisis-late's undo entry had not landed
  on the lead (its branch holds only a brief), so this is local to the two holes.
- **Port parity.** "remind me at 5 to call mom and set an alarm at 6am": the Bridge said it could not set it, Swift
  booked it; now an alarm, timer or wake-up order after a join cuts the reminder back to its own clause in both ports
  (`_CLOCK_AFTER_JOIN`, `clockAfterJoin`). `test_review_48_reminders` failed 5 of 7 on the old `reminders.py`.
- **Three clock bugs, both ports:** "N minutes from now" (was 8pm or nothing), "ten to seven" / "twenty past six"
  (was 10pm or 10am; past and to now take five, ten, twenty and twenty-five), "alarm 6:20 tmrw" with no "at" (was
  nothing). `HandsClockWordsReview48Tests` failed 8 of 8 on the old `HandsReminder.swift`. New made-up vectors in
  `hands_vectors.json`; no existing vector changed.
- **Unchanged:** dev bench as before (283/309, talk 0/102, can't-do 28/28, port diffs 0 of 362); the deed blind sets
  identical (every set, fire and keep); no crisis screen or backstop file touched, and the crisis suites pass. The
  lead's hidden crisis blind sets (CRISIS_SCREEN_VECTORS) were not run here: not measured.

### Review-48 re-check: the lead merged at 4c259e679, the split narrowed, the open parse bugs

- **Merge.** Both sides kept in `Hands.swift` and `docs/compile/REQUEST.md`. `places.remind` has its sentence in
  "What she can do"; "Turn on everything" leaves it as it is (it needs location, asked for on its own: the lead's
  ruling) and says why; "remind me to call mum when I get home" is a place reminder now, moved out of the talk lines.
- **The split, both ports.** A reminder is cut only before a real order: "set", "start" or "make" with an alarm or a
  timer, or "wake me". "…to buy timers and alarms", "…batteries and an alarm clock", "…wash the car and a timer" keep
  their words. New made-up vectors; no existing vector changed.
- **Parse bugs, both ports where both read them.** A zero-padded hour is the morning ("06:30", "0630", "07:00",
  "09:15"); "630am" reads as 6:30am; "in 1 hour 30 minutes", "in an hour and 15 minutes", "in 2 and a half hours",
  "in 1h30" are one span. Swift only (the Bridge has no timers or alarms): "timer for 1h30", "2 and a half hours",
  "1:30" and "alarm for 630am / 0630" are her own deeds with the Mac away, not "That needs a Mac". "1:30" for a timer
  is read as an hour and 30 minutes, and her line says it back in words.
- **The half with no time.** "remind me at 5 to call Sam and set an alarm for tomorrow" books the reminder and asks
  "What time should the alarm go off tomorrow?"; their next turn ("7am") books it for tomorrow (HandsSlot.askedTime).
  A bare "…and set a timer" asks how long. Not done: "…and set an alarm for next week" still books only the reminder,
  with no line for the alarm (the alarm half is not read as an order at all).
- **Tests failing before:** `test_review_48_recheck` 11 of 14 on the old Bridge (3 controls passed);
  `HandsClockWordsRecheckTests` 13 issues on the old Swift readers.
- **Unchanged:** dev 283/309, talk 0/102, can't-do 28/28, port diffs 0 of 362; `deed_care.py` untouched.
