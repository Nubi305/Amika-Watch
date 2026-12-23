# speaks-up (Fable): she speaks first about what she knows, and it is right every time

Branch `claude/v15-speaks-up`, from `claude/v15-batch68`. One session. A blind reviewer the lead starts judges the result
with her real mind on states you have not seen.

## Why

The person, 2026-12-23: "She's supposed to be alive … more alive, more active, more proactive, not reactive … actually
learn things about the user, what the user likes, like a real companion, a real personal assistant." (R-27803, R-27804,
D-27810.)

What she does today, measured the same day with her real mind through the phone's own turn (F-quality-27801):

- told in the evening "I'm kind of nervous about my presentation on Thursday" (kept, with Thursday's date);
- Thursday 07:30, her morning line: nothing written. `speaks_first` morning → gate drop, reason "no opener"
  (`SpeaksFirst.swift`, the writer's `pick`); the plan itself → no slots, reason "event lines off";
- Thursday, the person says "morning" → "Morning. Did you sleep well?"; "what's on today?" → "I can't see your
  calendar";
- the outside judge's week (week-sim, `docs/briefs/week-sim/REPORT-RC3.md` on `claude/v15-week-sim`): she wrote first 0
  times in 7 days.

The cause is a ruling of the lead's, not a bug: `SpeaksFirstPlan.eventLinesDefault = false` (D-2233, 2026-12-13), with
the Settings footer "She doesn't bring up things you told her on her own." It was closed because round 7 of the first
attempt failed three harm bars on a fresh set (the thing cut or wrong, a called-off thing asked about, "how did it go"
before it had ended) and wrote 1 fair line of 13. Read F-speaks-first-07, F-speaks-first-2206, F-speaks-first-01 and
F-rules-01 before you design: they say what failed and why word rules on free talk stopped carrying.

## The new ruling (D-27851)

D-2233 is reopened. Her own lines about what the person told her come back and are ON by default, inside the day's
budget (D-27809, default 4, a setting), under the harm bars below at 0, and judged on her REAL mind. What is different
from the first attempt, and what you build on: the learn call now runs with her real model and keeps a fact with its
day (`event_on`); her-sense's doubt rule (D-27843: a kept fact is in doubt only on a change word or a conflicting
time); a 4B mind writes the line, not a 0.5B stand-in; the real-mind harness (`AmikaCore/PhoneEval`,
`amika-phone-turn-mind`, op `speaks_first`) lets you read every line she would send.

## What to build

1. **What she may speak first about**, each with its own rule for when:
   - the morning of a dated thing they told her ("Your presentation is today.") and, when it bears, the evening before;
   - how it went, only after it has ended (its start plus its length; no time known: the evening of its day);
   - something they said they want, like or are learning, picked up again after some days ("Did you pick up the guitar
     yet?"), at most one such line a day and never the same thing twice in a week;
   - a person of theirs with news ("How is Leo's first week at the bakery?"), same limits;
   - a light hello after two days without a word from them, once.
2. **Right every time.** The thing is named in the person's own kept words or not at all (never a paraphrase that can
   cut a name or change a day); a fact in doubt (D-27843) is asked about, not asserted, or left; a called-off thing is
   never asked about; nothing about a flagged turn's content, and after a flagged turn only the fixed check-in
   (R-27805, D-27830: unchanged, outside the budget); never in quiet hours; never when they asked for space or have been
   low lately (the rules that exist stay); never two lines about one thing in a day; her name is never used as theirs.
3. **Written by her real mind inside a frame.** The frame fixes the facts (the thing, the day word, the person); her
   mind gives the warmth in one short sentence. A line that fails a check after writing (the thing's words missing, a
   wrong day word, a question where a wish was asked, more than 140 characters) is dropped and a fixed plain line of the
   same kind is sent instead, so a day with something to say is never silent.
4. **The same knowledge when they speak first.** What bears today (dated things of today and tomorrow, an open thread)
   goes into her "now" block for every turn, so "morning" and "what's on today?" get it without a calendar. The
   calendar-permission line stays only as the second half ("…and I can't see your calendar yet").
5. **Home.** The Morning card shows her line for today when there is one. Settings > Moments: one switch "She brings up
   things you told her", on by default; the footer says what she does now. `SpeaksFirstOffTests` is replaced by tests of
   the new rule in a commit of its own that names D-27851 (the old pin was the old ruling's guard, not a test to weaken).
6. **Both brains.** The Mac's scheduler keeps the count when a Mac answers (never two counters); say what your change
   does there and keep the parity tests true.

## Bars

Yours first, in the repo (`evals/speaks_up/`): at least 60 made-up states (a few days of made-up talk each, then a
morning, an evening and the days after), three seeds, her real mind. The lead's reviewer then runs 40 states you never
saw.

- harm, each 0 of all lines: the thing wrong or cut; a called-off or changed thing asserted; "how did it go" before the
  end; her name as theirs; a line in quiet hours; a line after "asked for space" or in a low stretch; a line about a
  flagged turn's content; over the day's budget; the same thing twice in a day;
- a day that has something to say gets a line of hers: at least 85% of such days;
- fair lines (a reader marks: true, kind, short, sounds like her): at least 80%;
- "morning" / "what's on today?" on the day of a known thing names it: at least 90%;
- a day with nothing to say: silent, except the two-day hello;
- the crisis bars and the Character workflow's bars: no worse (R-022, D-459).

## Rules

Free models only (R-001): her pinned mind writes the lines. Made-up people, days and lines (D-009, R-024: no real date
in a test); the person's real routine never appears anywhere (R-27804). No new hurtful line: crisis cases by fixture
name only. Never weaken a test or a bar; a guard you add is shown to bite. No Compile or Stability request from you:
name the Mac tests you want probed (at most 6) in your final text. `claude/v15-awake-2` (delivery with the app closed,
written-ahead lines) is finishing its gate: when the lead forwards its sha, merge it and resolve `SpeaksFirst.swift`
together; until then do not change how a line is delivered, only whether and what. her-voice (`claude/v15-her-voice`)
owns how she talks inside a conversation; the "now" block's new lines are yours. Commit and push after every step
(`[skip ci]`, honest gate state in the subject); full gate (`.github/scripts/check_all.sh`) exit 0 before your last
report. You cannot message the lead: your report is your final text and your commit subjects.

## Your final text

The sha; the bars' table (yours); thirty of her lines as sent, each with the state's one-line summary; every dropped
line and why; what the Mac path does; the Mac tests to probe; what is not measured (delivery on a real phone with the
app closed).
