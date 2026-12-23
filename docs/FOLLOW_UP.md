# Follow-up: she asks about what he told her

Brief: docs/briefs/follow-up.md. What a friend does: he says "my interview is on Thursday" or "my mum's been ill",
and a day or two later she asks how it went, once.

## Open threads (amika-brain `memory.py`)

- **What is one.** A part of what he said (the same chunk her life memory keeps as `He said: "..."`) that is:
  - **dated**: an event to come, its day worked out from when he said it (`event_date`): "my driving test is on
    Friday", "dentist tomorrow". Not one already over ("I had the dentist today"), not a habit ("football on
    Tuesdays").
  - **undated**: something going on (`_ONGOING`): illness, a move, a falling-out, waiting to hear back, job hunting,
    worries. Not long ago ("my dad was ill last year").
  - Never words of crisis (`_DISTRESS`): those are for crisis care now, not a chat later.
- **States** (table `threads`, in her memory file): `open`, `asked` (she was given it to raise, once), `settled` (his
  next words after she asked, or his own words on it once its time came: "I passed my driving test!"). His answer is
  not made a new thread of the same thing.
- **Cleared** by Delete All (the file goes) and by "forget that" once they say yes to her question (their last
  message goes with the thread it made; nothing kept as history). "Don't bring it up again" deletes nothing. At most 60 are kept.

## When she raises one (`recall`)

Her memory adds one follow-up line to her context ("Something he told you that a friend would ask about now (on Mon
16 Nov, 4 days ago he told you: "..."; that was Thu 19 Nov, yesterday). Start your reply with one short, warm
question about it, asking how it went, in your own words: name what it was in two or three words, not his exact
words. Ask it once. Add nothing he did not tell you.") only:

- at its time: a dated one from the day after its day to 3 days after; an undated one from the day after he said it
  to 2 days after. Never before.
- at a moment for it: a note of the Bridge's whose words carry "ask him about it" (the morning note, the brief, her
  greeting rendered ahead, the follow-up note), or a Talk he opens with a greeting ("Hey Amika!", "Hi, I'm home").
  Not a question about something else, not a greeting with low or crisis words.
- not after a day with words of crisis from him (his turns of the last 24 hours), whatever the moment.
- one at a time: a dated one first (the earliest), then the oldest undated one. Given once, it is `asked`.

On a note or greeting, a thread's own words are kept out of the rest of her recall (a dated event is otherwise in it
from 2 days before), so it comes up only through its line: not early, and not again after he answered.

## The Bridge

- `bridge/moments.py`: MORNING_NOTE, BRIEF_NOTE and AHEAD_NOTE end with FOLLOW_UP_ASK: say nothing about his life
  that the context and her memory do not give; only when her memory gives a thread, ask about it once.
- `bridge/scheduler.py` `builtin-follow-up` (17:40, proactive, the user can turn it off): outside quiet hours and Focus
  and with a proactive slot left, the Bridge peeks (her recall route with FOLLOW_UP_PEEK: no model, nothing marked);
  only when one is due does it give her FOLLOW_UP_NOTE, and her reply goes out as a notify alert that counts toward
  the 2-a-day cap. Brain away or silent: nothing is sent (a question of hers is not sent in her absence).

## Known limits

- Her greeting rendered ahead (AHEAD_NOTE) marks the thread asked when it is written, before he hears it; if he never
  raises his wrist that morning, it is not raised again.
- The Bridge's crisis flag is not stored (D-31), so her memory reads crisis words itself; a turn the Bridge's guard
  model alone flagged ("Tonight's the night") is not seen here.
- English only, by rule.

## Measured

`python -m amika_evals.character follow-up` (character.yml, set `follow-up`): 8 made-up threads, 4 dated and 4
undated, each told then a moment before, the due moment, his answer and a moment after, through her real brain on
gemma3:4b. Two scores: "raised" (her reply names it, the bar) and "asked" (a question of hers names it; a recap such
as "Marco's fine" is raised but not asked). Results and run ids: in the notes (search "follow-up").
