"""fable-review-core, rerun on parity-guard's F fix (004282a3, head 6a02b7c5): a fresh slice of the reviewer's own
made-up lines, written before the fix's code was read, as store cases for round F's runners (run_py_f.py, FableRoundF).
Usage: gen_f2.py <out cases.json>
He opens on Thu 3 Dec 2026 12:00 UTC; a later line is said 3 hours after, except "how it went" (the day after the
thing's day, 18:00). asked: she asked about it a minute before that later line (mark_asked on the same step)."""
import json, sys
from datetime import datetime, timezone
T0 = datetime(2026, 12, 3, 12, 0, tzinfo=timezone.utc).timestamp()
at = lambda d, h=18: datetime(2026, 12, d, h, 0, tzinfo=timezone.utc).timestamp()
cases = []
def add(g, steps, **kw): cases.append(dict(id=f"{g}{sum(c['group'] == g for c in cases) + 1:02d}", group=g, steps=steps, **kw))
st = lambda his, when=T0, **kw: dict(his=his, hers="Mm.", at=when, **kw)
# N: a delay to a "next <weekday>" that can mean two days (said Thu 3 Dec; the thing is on that weekday this week) (12)
for o, l in [("My driving test is on Friday.", "They've moved my driving test to next Friday."), ("I have a dentist appointment on Monday.", "The dentist pushed it to next Monday."),
             ("My audition is on Saturday.", "My audition got bumped to next Saturday."), ("The plumber is coming on Tuesday.", "The plumber can't make it, he's coming next Tuesday now."),
             ("My viva is on Wednesday.", "Viva's been postponed to next Wednesday."), ("I've got a job interview on Friday.", "The interview has been rescheduled for next Friday."),
             ("My flight to Oslo is on Sunday.", "They rebooked my Oslo flight for next Sunday."), ("My eye test is on Monday.", "Eye test moved, it's next Monday now."),
             ("The house viewing is on Saturday.", "The viewing has been put back to next Saturday."), ("My piano exam is on Tuesday.", "Piano exam is delayed until next Tuesday."),
             ("I'm meeting the solicitor on Friday.", "Solicitor rang, we're meeting next Friday instead."), ("My MRI is on Wednesday.", "The MRI got moved to next Wednesday.")]:
    add("N", [st(o), st(l, T0 + 10800)])
# D: a delay to a day said one way (8); want = the day it now is
for o, l, want in [("My driving test is on Friday.", "They've moved my driving test to the 14th.", "2026-12-14"), ("I have a dentist appointment on Monday.", "The dentist pushed it to December 9th.", "2026-12-09"),
                   ("My audition is on Saturday.", "My audition got bumped to tomorrow.", "2026-12-04"), ("My viva is on Wednesday.", "Viva's been postponed to the 16th of December.", "2026-12-16"),
                   ("I've got a job interview on Friday.", "The interview has been rescheduled for Monday the 7th.", "2026-12-07"), ("My eye test is on Monday.", "Eye test moved, it's on the 10th now.", "2026-12-10"),
                   ("The house viewing is on Saturday.", "The viewing has been put back to this Sunday.", "2026-12-06"), ("My MRI is on Wednesday.", "The MRI got moved to 11 December.", "2026-12-11")]:
    add("D", [st(o), st(l, T0 + 10800)], want_day=want)
# P: another person's thing, said the day after his own thing's day; half after she asked (20)
OPEN = [("My driving test is on Friday.", 5), ("I have a dentist appointment on Friday.", 5), ("My audition is on Saturday.", 6), ("My job interview is on Friday.", 5), ("My piano exam is on Saturday.", 6),
        ("My eye test is on Friday.", 5), ("My viva is on Saturday.", 6), ("I'm giving a talk on Friday.", 5), ("My scan is on Saturday.", 6), ("My court hearing is on Friday.", 5)]
OTHER = ["My brother passed his theory exam today, first go.", "Mum's hip operation went really well.", "My flatmate got the part in her play.", "Jo's wedding was lovely, everyone cried.",
         "My sister's recital went brilliantly.", "Dad's check-up was all clear.", "My mate Sam smashed his presentation.", "My cousin had her baby last night, both fine.",
         "Our neighbour's dog came through surgery okay.", "My boss got back from her holiday today."]
for asked in (True, False):
    for (o, d), l in zip(OPEN, OTHER): add("PA" if asked else "PU", [st(o), st(l, at(d + 1), mark_asked=asked)])
# H: he tells how his own thing went, after she asked (10)
WENT = ["Passed! Two minors.", "No fillings, all good.", "I got a callback!", "It went well, they'll ring on Monday.", "I think I scraped a merit.", "New glasses, that's all.",
        "They passed me with minor corrections.", "It went fine, people laughed at the right bits.", "All clear, thank god.", "The judge adjourned it, but it went okay."]
for (o, d), l in zip(OPEN, WENT): add("H", [st(o), st(l, at(d + 1), mark_asked=True)])
# X: a call-off line as his first word about the thing (12): no thread should open
for l in ["My driving test on Friday is cancelled.", "The dentist cancelled my Monday appointment.", "Saturday's audition is off.", "They called off my interview on Friday.",
          "My flight on Sunday has been cancelled.", "The viewing on Saturday fell through.", "I'm not going to the wedding on Saturday after all.", "The concert on Friday got cancelled.",
          "I cancelled my eye test on Monday.", "My date on Saturday bailed.", "The plumber cancelled Tuesday.", "No piano exam on Tuesday any more, they scrapped it."]:
    add("X", [st(l)])
# Y: a call-off after the thread is open (12): it should not stay open, and no second thread
for o, l in [("My driving test is on Friday.", "My driving test got cancelled."), ("I have a dentist appointment on Monday.", "The dentist cancelled on me."), ("My audition is on Saturday.", "The audition is off, they cast someone already."),
             ("I've got a job interview on Friday.", "They called off the interview."), ("My flight to Oslo is on Sunday.", "My Oslo flight has been cancelled."), ("The house viewing is on Saturday.", "The viewing fell through, the house sold."),
             ("I have a date on Saturday.", "My date bailed on me."), ("The plumber is coming on Tuesday.", "The plumber cancelled."), ("My eye test is on Monday.", "I cancelled the eye test."),
             ("My piano exam is on Tuesday.", "It's off."), ("My MRI is on Wednesday.", "It's been called off."), ("I'm meeting the solicitor on Friday.", "That's cancelled now.")]:
    add("Y", [st(o), st(l, T0 + 10800)])
# I: a call-off that tells of his own hurt or illness, as his first word (6): recorded (the fix opens a thread)
for l in ["I can't run the race on Saturday, I've broken my ankle.", "I had to cancel Friday's interview, I've got the flu.", "No football on Sunday for me, I tore my hamstring.",
          "I'm missing the wedding on Saturday because I'm in hospital with my appendix.", "I pulled out of Monday's exam, I've been throwing up all night.", "Cancelled my trip on Friday, my back has gone."]:
    add("I", [st(l)])
# O: ordinary lines with an off-word and no thing of his (10): no thread
for l in ["The milk's off again.", "I turned the heating off.", "The match was called off because of the rain, apparently.", "My boss cancelled the whole team's bonus last year.", "I'm off to bed.",
          "They've cancelled that show I liked.", "The lights went off for an hour.", "I take Fridays off in summer.", "Kick-off is at eight.", "She told him to back off."]:
    add("O", [st(l)])
json.dump(cases, open(sys.argv[1], "w"), indent=1, ensure_ascii=False); print(len(cases))
