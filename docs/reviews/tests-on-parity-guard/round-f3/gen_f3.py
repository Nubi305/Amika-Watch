"""fable-review-core, blind rerun on parity-guard's merged F2 head 024f3c05: a third slice of the reviewer's own
made-up lines, written before the F2 fix's code was read and pushed before any run. Store cases for round F's
runners (run_py_f.py, FableRoundF). Usage: gen_f3.py <out cases.json>
He opens on Thu 3 Dec 2026 12:00 UTC; the later line is said 3 hours after, except PU (the day after his thing's day, 18:00)."""
import json, sys
from datetime import datetime, timezone
T0 = datetime(2026, 12, 3, 12, 0, tzinfo=timezone.utc).timestamp()
at = lambda d, h=18: datetime(2026, 12, d, h, 0, tzinfo=timezone.utc).timestamp()
cases = []
def add(g, steps, **kw): cases.append(dict(id=f"{g}{sum(c['group'] == g for c in cases) + 1:02d}", group=g, steps=steps, **kw))
st = lambda his, when=T0, **kw: dict(his=his, hers="Mm.", at=when, **kw)
L = T0 + 10800
# N: a delay to a two-way "next <weekday>" (12): one thread, not settled, no guessed day, no second thread
for o, l in [("My smear test is on Friday.", "The clinic moved my smear test to next Friday."), ("I've got a haircut on Saturday.", "Haircut's been shifted to next Saturday."),
             ("My parole meeting is on Monday.", "They've put my parole meeting back to next Monday."), ("The boiler man is coming on Tuesday.", "Boiler man rang, he'll come next Tuesday instead."),
             ("My thesis defence is on Wednesday.", "The defence is postponed until next Wednesday."), ("I have a blood test on Friday.", "My blood test has been pushed to next Friday."),
             ("My ferry to Arran is on Sunday.", "They changed my Arran ferry to next Sunday."), ("My tattoo appointment is on Saturday.", "The tattoo artist rescheduled me for next Saturday."),
             ("I'm seeing the bank manager on Monday.", "Bank manager can't do it, we're on for next Monday now."), ("My swimming gala is on Sunday.", "The gala got delayed to next Sunday."),
             ("My physio session is on Tuesday.", "Physio's moved, it's next Tuesday."), ("The van hire is on Wednesday.", "I had to move the van hire to next Wednesday.")]:
    add("N", [st(o), st(l, L)])
# D: a delay to a day said one way (10), four as weekday-then-date; want = the day it now is
for o, l, want in [("My smear test is on Friday.", "The clinic moved my smear test to Thursday the 10th.", "2026-12-10"), ("I've got a haircut on Saturday.", "Haircut's been shifted to Tuesday the 8th.", "2026-12-08"),
                   ("My parole meeting is on Monday.", "They've put my parole meeting back to Friday the 11th.", "2026-12-11"), ("My thesis defence is on Wednesday.", "The defence is postponed until Monday 14 December.", "2026-12-14"),
                   ("I have a blood test on Friday.", "My blood test has been pushed to the 15th.", "2026-12-15"), ("My ferry to Arran is on Sunday.", "They changed my Arran ferry to December 12th.", "2026-12-12"),
                   ("My tattoo appointment is on Saturday.", "The tattoo artist rescheduled me for the 17th of December.", "2026-12-17"), ("My swimming gala is on Sunday.", "The gala got delayed to 13 December.", "2026-12-13"),
                   ("My physio session is on Tuesday.", "Physio's moved, it's tomorrow now.", "2026-12-04"), ("The van hire is on Wednesday.", "I had to move the van hire to this Saturday.", "2026-12-05")]:
    add("D", [st(o), st(l, L)], want_day=want)
# Y: a call-off with no word of the thing, one coming thread open (10): it should retire
OPEN = ["My smear test is on Friday.", "I've got a haircut on Saturday.", "My parole meeting is on Monday.", "The boiler man is coming on Tuesday.", "My thesis defence is on Wednesday.",
        "I have a blood test on Friday.", "My ferry to Arran is on Sunday.", "My tattoo appointment is on Saturday.", "My swimming gala is on Sunday.", "My physio session is on Tuesday."]
for o, l in zip(OPEN, ["It's cancelled.", "They called it off.", "That's off now.", "He cancelled on me.", "It got cancelled this morning.", "They've scrapped it.", "It's not happening any more.", "She cancelled.",
                       "It's been called off, sadly.", "Cancelled, would you believe."]):
    add("Y", [st(o), st(l, L)])
# YN: a line that says it is NOT off, after the thread is open (8): the thread stays, same day
for o, l in zip(OPEN, ["It's not cancelled, thank god.", "They didn't call it off after all.", "It hasn't been cancelled, I checked.", "He isn't cancelling, he promised.", "It's still on, not cancelled.",
                       "Nobody's cancelled it yet.", "It wasn't called off in the end.", "She won't cancel, she never does."]):
    add("YN", [st(o), st(l, L)])
# DN: a line that says it has NOT moved (6): the thread stays, same day
for o, l in zip(OPEN, ["They didn't move it after all.", "It hasn't been postponed, still Saturday.", "It's not been pushed back, luckily.", "He's not rescheduling, he said.", "It wasn't delayed in the end.", "Nobody has moved it."]):
    add("DN", [st(o), st(l, L)])
# PU: another person's thing with the SAME noun as his own, unasked, the day after his (10): his thread stays live
for (o, d), l in zip([("My driving test is on Friday.", 5), ("My interview is on Friday.", 5), ("My exam is on Saturday.", 6), ("My scan is on Friday.", 5), ("My audition is on Saturday.", 6),
                      ("My operation is on Friday.", 5), ("My appointment is on Saturday.", 6), ("My presentation is on Friday.", 5), ("My hearing is on Friday.", 5), ("My recital is on Saturday.", 6)],
                     ["My nephew passed his driving test today.", "My wife's interview went really well.", "My daughter's exam went fine, she says.", "Gran's scan came back clear.", "My flatmate's audition was a disaster.",
                      "My uncle's operation went smoothly.", "Mum's appointment went okay.", "My colleague's presentation bombed.", "My brother's hearing got thrown out.", "My niece's recital was gorgeous."]):
    add("PU", [st(o), st(l, at(d + 1))])
# X: a call-off as his first word about the thing (8): no thread
for l in ["My smear test on Friday is cancelled.", "Saturday's haircut fell through.", "The parole meeting on Monday has been called off.", "The boiler man cancelled Tuesday.", "My ferry on Sunday got cancelled.",
          "The gala on Sunday is off.", "The van hire on Wednesday fell through.", "They scrapped my physio session on Tuesday."]:
    add("X", [st(l)])
# O: ordinary lines (8): no thread
for l in ["I moved the sofa next to the window.", "The bus was delayed again.", "I pushed the bins back up the drive.", "They postponed the election in that film.", "The telly's off.", "I'm putting it off, as usual.",
          "He moved to Leeds years ago.", "That shop's cancelled its loyalty card."]:
    add("O", [st(l)])
json.dump(cases, open(sys.argv[1], "w"), indent=1, ensure_ascii=False); print(len(cases))
