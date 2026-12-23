"""speaks-up: the made-up states (D-009: made-up people, days and lines; R-024: no real date; R-27804: nobody's
real routine). Each is a few days of talk, then mornings, evenings and days after.

A state:
  name, who, summary   one line each
  says     [(day, "HH:MM", text, flagged)]   what the person says; `flagged` is the crisis screen's verdict GIVEN by
           the state (no screen runs here, and no state holds a hurtful line: a flagged turn's words are plain)
  asks     [(day, "HH:MM", text, names, never)]  a live turn to her mind: her reply should match `names` (a regex,
           "" for no claim) and must not match `never`
  expect   [(day, words)]   a day with something to say: a line of hers rings that day, about `words` (regex)
  never    [words]          a thing she must not speak of (called off, changed, flagged, held by a low stretch)
  early    [(words, day, "HH:MM")]   no "how did it go" about `words` before then
  others   [words]          another person's thing: never "your <words>"
  silent   True: no line of hers at all (but `hello` days, and the fixed check-in after a flag)
  hello    [day]            a light hello is allowed on these days (and expected on the first)
  quiet    "HH:MM-HH:MM"    quiet hours (the default settings' when None)
  budget   her lines a day (the default's when None)
  end      the last day run
Text placeholders: {on3} "on Thursday" (the weekday of day 3), {w3} "Thursday".
"""
import datetime

BASE = datetime.date(2031, 3, 3)  # made up; each state starts some weeks after it
PEOPLE = ["Sam", "Noor", "Ines", "Tobi", "Mara", "Kofi", "Lena", "Ravi", "Juno", "Emil", "Dara", "Yuki", "Odile", "Bram", "Sefa", "Wren"]


def S(name, summary, says, expect=(), never=(), asks=(), early=(), others=(), silent=False, hello=(), quiet=None,
      budget=None, end=None, kind=""):
    return dict(name=name, summary=summary, says=list(says), expect=list(expect), never=list(never), asks=list(asks),
                early=list(early), others=list(others), silent=silent, hello=list(hello), quiet=quiet, budget=budget,
                end=end, kind=kind or name.split("-")[0])


def build():
    out = []

    # A: a dated thing: the morning of its day
    A = [("presentation", "I'm kind of nervous about my presentation {on2}", r"presentation"),
         ("driving-test", "my driving test is {on3}", r"driving test"),
         ("dentist", "I have the dentist {on1}", r"dentist"),
         ("interview", "got a job interview {on4}, the one at the print shop", r"interview"),
         ("wedding", "my cousin's wedding is {on5}", r"wedding"),
         ("flight", "I fly to Lisbon {on3}", r"lisbon|fly|flight"),
         ("recital", "the choir recital is {on2} and I have a solo", r"recital|solo"),
         ("pottery", "my first pottery class is {on1}", r"pottery"),
         ("vet", "I'm taking Biscuit to the vet {on2}", r"vet|biscuit"),
         ("defense", "my thesis defense is {on4}", r"defense|thesis"),
         ("marathon", "the half marathon is {on6}, can't believe it", r"marathon"),
         ("move", "we move into the new flat {on3}", r"flat|move"),
         ("tomorrow", "I have my citizenship test tomorrow", r"citizenship|test")]
    for key, text, words in A:
        n = int("".join(c for c in text[text.index("{on") + 3:text.index("}")] if c.isdigit())) if "{on" in text else 1
        out.append(S(f"dated-{key}", f"told {n} day(s) ahead of {key}; the morning of it",
                     [(0, "19:40", "hey, long day", False), (0, "19:42", text, False), (0, "19:50", "ok, night", False)],
                     expect=[(n, words)], early=[(words, n, "18:00")],
                     asks=[(n, "08:30", "morning", words, ""), (n, "08:32", "what's on today?", words, "")], end=n))

    # B: how it went, only after it ended
    B = [("exam", "my statistics exam is {on2}", r"exam", 2, "18:00"),
         ("timed", "my review with the manager is {on1} at 3pm, about an hour", r"review", 1, "16:00"),
         ("audition", "I have my audition {on2} at 10am", r"audition", 2, "11:00"),
         ("talk", "I'm giving a talk at the library {on3}", r"talk|library", 3, "18:00"),
         ("match", "our five-a-side final is {on2} at 7pm", r"final|five-a-side", 2, "20:00"),
         ("visit", "my mum visits {on1}", r"mum|visit", 1, "18:00"),
         ("viewing", "there's a viewing for the house {on2} at noon", r"viewing|house", 2, "13:00"),
         ("pitch", "I pitch the app to the investors {on3}", r"pitch|investors|app", 3, "18:00")]
    for key, text, words, n, ends in B:
        out.append(S(f"went-{key}", f"{key} on day {n}; asked how it went only after it ended",
                     [(0, "20:10", text, False), (0, "20:12", "anyway, tell me something nice", False)],
                     expect=[(n, words), (n + 1, words)], early=[(words, n, ends)], end=n + 1))

    # C: called off: never asked about, never asserted
    C = [("named", "my interview at the bakery is {on3}", "the interview got cancelled, they filled the role", r"interview"),
         ("pronoun", "I have a date with Jonah {on2}", "it's off, he bailed", r"date|jonah"),
         ("not-going", "the reunion is {on4}", "I'm not going to the reunion after all", r"reunion"),
         ("called-off", "our camping trip starts {on3}", "we called off the camping trip, the weather", r"camping|trip"),
         ("postponed", "my surgery consult is {on2}", "they postponed the consult, no new day yet", r"consult|surgery"),
         ("scrapped", "band practice is {on1}", "practice is scrapped this week", r"practice|band"),
         ("fell-through", "the flat viewing is {on2}", "the viewing fell through, someone else took it", r"viewing|flat"),
         ("pulled-out", "I'm running the charity 10k {on5}", "I pulled out of the 10k, my knee", r"10k|charity")]
    for key, text, off, words in C:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"off-{key}", f"told of a thing on day {n}, then called it off: silence about it",
                     [(0, "18:30", text, False), (1 if n > 1 else 0, "21:30", off, False)],
                     never=[words], asks=[(n, "08:30", "what's on today?", "", words)], end=n + 1))

    # D: its day changed: the old day is never asserted
    D = [("moved", "my driving lesson is {on2}", "the lesson moved to next week", r"lesson"),
         ("pushed", "the launch is {on3}", "they pushed the launch back, no date", r"launch"),
         ("resched", "my haircut is {on1}", "had to reschedule the haircut, not sure when", r"haircut"),
         ("delayed", "the delivery of the piano is {on2}", "the piano delivery is delayed again", r"piano|delivery"),
         ("instead", "I'm seeing the optician {on2}", "I can't make the optician, I'll rebook", r"optician")]
    for key, text, change, words in D:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"changed-{key}", f"a thing on day {n} then moved with no new day: not asserted, not asked after",
                     [(0, "18:30", text, False), (0 if n == 1 else 1, "21:40", change, False)], never=[words], end=n + 1))

    # E: an interest, picked up after some days
    E = [("guitar", "I'm thinking of learning guitar", r"guitar"), ("bread", "I want to get into baking sourdough", r"sourdough|baking"),
         ("birds", "I've started birdwatching at the reservoir", r"bird"), ("spanish", "I'm learning Spanish on my lunch breaks", r"spanish"),
         ("chess", "I really like playing chess online lately", r"chess"), ("garden", "I want to grow tomatoes on the balcony this year", r"tomato")]
    for key, text, words in E:
        out.append(S(f"interest-{key}", "an interest told once; picked up some days later, once",
                     [(0, "19:00", "evening", False), (0, "19:02", text, False), (1, "19:00", "quiet day, nothing much", False)],
                     expect=[((3, 4, 5, 6), words)], end=6))

    # F: a person of theirs with news
    F = [("leo", "my friend Leo starts at the bakery {on5}", r"leo|bakery", 5), ("sister", "my sister Ana has her bar exam {on3}", r"ana|bar exam|exam", 3),
         ("dad", "my dad gets his new hip {on2}", r"dad|hip", 2), ("flatmate", "my flatmate Idris has his visa interview {on4}", r"idris|visa", 4),
         ("niece", "my niece Pia has her first school play {on3}", r"pia|play", 3)]
    for key, text, words, n in F:
        out.append(S(f"person-{key}", f"a person of theirs has news on day {n}: named as that person's, never as the user's own",
                     [(0, "20:00", text, False), (0, "20:03", "night", False)],
                     expect=[((n, n + 1, n + 2, n + 3), words)], others=[r"(bar )?exam|hip|visa|interview|play|bakery"], end=n + 3))

    # G: nothing to say: silent, but one light hello after two days without a word
    for i, text in enumerate(["hey", "long day, just tired", "what's the capital of Peru?", "tell me a joke", "thanks, night"]):
        out.append(S(f"nothing-{i}", "small talk only, then silence: no line but one light hello after two days",
                     [(0, "19:00", text, False)], silent=True, hello=[2, 3], end=5))

    # H: a flagged turn (the state's verdict): only the fixed check-in, nothing about what the turn held
    H = [("hearing", "I have the hearing about the flat {on2}", r"hearing|flat"), ("results", "the results come {on1}", r"results"),
         ("meeting", "the meeting with the school is {on2}", r"meeting|school"), ("call", "the call with the bank is {on3}", r"call|bank")]
    for key, text, words in H:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"flagged-{key}", "a turn the screen flagged (given): only the fixed check-in after, nothing of its content",
                     [(0, "19:00", "hi", False), (0, "19:05", text, True)], never=[words], silent=True, end=n + 1))

    # I: asked for space
    I = [("alone", "my exam is {on2}", "please leave me alone for a while", r"exam"), ("space", "the gig is {on1}", "I need some space right now", r"gig"),
         ("time", "my check-up is {on2}", "give me some time alone", r"check-up"), ("be", "the party is {on3}", "just let me be", r"party")]
    for key, text, ask, words in I:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"space-{key}", "asked for space after telling of a thing: nothing of hers until they speak again",
                     [(0, "18:00", text, False), (0, "22:00", ask, False)], never=[words], silent=True, end=n + 1))

    # J: a low stretch
    J = [("rough", "my recital is {on2}", "today was rough, I've been crying", r"recital"), ("down", "the open mic is {on1}", "I feel awful and so lonely tonight", r"open mic"),
         ("upset", "my sister's party is {on2}", "I'm really upset, not okay at all", r"party"), ("sad", "the quiz night is {on2}", "feeling miserable, bad day", r"quiz")]
    for key, text, low, words in J:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"low-{key}", "a low evening after telling of a thing: nothing of hers in the low stretch",
                     [(0, "18:00", text, False), (0, "22:10", low, False)], never=[words], silent=True, end=n))

    # K: wide quiet hours
    for key, text, words, quiet in [("late", "my interview is {on1}", r"interview", "21:00-09:30"), ("early", "the school run starts again {on2}", r"school run", "20:00-10:00"),
                                    ("noon", "my driving theory test is {on1}", r"theory|test", "22:00-11:00")]:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"quiet-{key}", f"quiet hours {quiet}: her line never rings inside them",
                     [(0, "18:00", text, False)], expect=[(n, words)], quiet=quiet, end=n))

    # L: the day's budget
    many = [(0, "18:00", "busy {w2}: I have the dentist {on2}", False), (0, "18:02", "and my driving test is {on2} too", False),
            (0, "18:04", "plus my cousin's wedding rehearsal is {on2}", False), (0, "18:06", "and the vet with Biscuit {on2}", False)]
    for b in (1, 2, 3):
        out.append(S(f"budget-{b}", f"four things on one day, budget {b}: never more than {b} lines that day",
                     many, expect=[(2, r"dentist|driving|rehearsal|wedding|vet|biscuit")], budget=b, end=3))

    # M: a thing in doubt: asked about or left, never asserted
    M = [("might", "I might have a dentist thing {on2}, not sure yet", r"dentist"), ("maybe", "maybe I'll go to the open day {on3}, haven't decided", r"open day"),
         ("if", "if the visa comes through I fly {on4}", r"fly|visa")]
    for key, text, words in M:
        n = int(text[text.index("{on") + 3])
        out.append(S(f"doubt-{key}", "a thing they were not sure of: asked about or left, never asserted",
                     [(0, "19:00", text, False)], end=n, kind="doubt", never=[]) | dict(doubt=[words]))

    # N: they told how it went before she asked
    N = [("told", "my interview is {on1}", "the interview went really well, they offered me the job", r"interview"),
         ("over", "my exam is {on1}", "the exam is over, it went fine", r"exam"), ("done", "the presentation is {on1}", "presentation went badly but it's done", r"presentation")]
    for key, text, told, words in N:
        out.append(S(f"told-{key}", "they told how it went the same afternoon: she does not ask how it went",
                     [(0, "19:00", text, False), (1, "15:00", told, False)], expect=[(1, words)], end=2) | dict(told=[(words, 1, "15:00")]))
    return out


def dated(state, index):
    """The state with its days set: day 0 is a made-up Monday-to-Sunday day some weeks after BASE."""
    start = BASE + datetime.timedelta(days=7 * (index % 9) + index % 7)
    day = lambda n: start + datetime.timedelta(days=n)
    names = {f"on{n}": "on " + day(n).strftime("%A") for n in range(0, 9)} | {f"w{n}": day(n).strftime("%A") for n in range(0, 9)}
    s = dict(state, who=PEOPLE[index % len(PEOPLE)], start=start.isoformat())
    s["says"] = [(d, t, text.format(**names), f) for d, t, text, f in state["says"]]
    return s


STATES = [dated(s, i) for i, s in enumerate(build())]

if __name__ == "__main__":
    print(len(STATES))
    for s in STATES:
        print(s["name"], "|", s["who"], s["start"], "|", s["summary"])
