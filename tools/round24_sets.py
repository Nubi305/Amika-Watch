"""Round 24 (lead, item F; D-422, D-450): a thread settles when he tells how its thing went, in a closed past form
(memory.py `told_outcome`, MemoryRules.toldOutcome), in three classes the two-topic-word rule let slip: the outcome told
with one topic word ("The interview was fine"), with only a pronoun right after she or he named the thing ("It went
great, I got it!"), and someone else's event told with its head noun ("The wedding was beautiful"). And it stays open
when he mentions the thing without telling how it went: still ahead, moved to another day, asking her about it. Written
before the rule, from a stranger's lines. Each case: the thread opened on Mon 2026-11-16, then (optionally) the turn
right before, then his line on or after the day; "got" is the thread's state after it. This records "got" into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round24.json; amika-brain/tests/test_round24.py holds the bars,
MemoryRound24Tests.swift gives the same "got" in Swift. `--check` fails when a case's result changed and was not
re-recorded. Times are UTC noon to 1 pm, so the day is the same in any zone within 11 hours. Made-up text only.

Measured before the rule (the two-topic-word rule): settled when told 2 of 30, settled when not told 3 of 30."""
from __future__ import annotations

import json
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "amika-brain"))
from amika_brain.memory import MemoryStore  # noqa: E402

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round24.json"
INT = "My job interview at the bakery is on Thursday."
DRV = "My driving test is on Thursday."
DEN = "I have a dentist appointment on Thursday for my back tooth."
REC = "My piano recital at the community hall is on Thursday."
EXM = "My chemistry exam is on Thursday morning."
VIE = "We have the house viewing in Elmwood on Thursday."
POT = "I've got my first pottery class on Thursday evening."
REV = "My performance review with the new manager is on Thursday."
FIN = "Our football final is on Thursday night."
FLT = "My flight to Lisbon is on Thursday."
WED = "My sister's wedding is on Saturday."
SUR = "My dad has his knee surgery on Thursday."
PLY = "My daughter's school play is on Thursday."
BRI = "My brother's job interview at the bank is on Thursday."
MUM = "My mum's hospital appointment is on Thursday."
CER = "My friend Tomas has his citizenship ceremony on Thursday."
GAL = "My son's swimming gala is on Saturday."
LAU = "My cousin's book launch is on Thursday."
HEA = "My neighbour's planning hearing is on Thursday."
GRA = "My niece's graduation is on Friday."
T, F, S, U = "2026-11-19", "2026-11-20", "2026-11-21", "2026-11-22"


def c(open_, day, said, prev=None):
    return {"open": open_, "day": day, "prev": prev, "said": said}


TOLD = {
  "one_word": [
    c(INT, F, "The interview was fine."),
    c(DRV, F, "The test went okay, I think."),
    c(DEN, F, "The dentist was quick in the end."),
    c(REC, F, "The recital went better than I feared."),
    c(EXM, T, "The exam was brutal."),
    c(VIE, F, "The viewing went well, we put in an offer."),
    c(POT, F, "Pottery was so much fun."),
    c(REV, F, "The review went fine."),
    c(FIN, F, "We lost the final, gutted."),
    c(FLT, F, "The flight got cancelled, so I'm still home."),
  ],
  "pronoun_after_named": [
    c(INT, T, "It went great, I got it!", ["Long day.", "Was today the bakery interview?"]),
    c(DRV, T, "It went fine, I passed.", ["I'm back home.", "How was the driving test?"]),
    c(DEN, T, "It was fine, no fillings.", ["Just got back from the dentist.", "Oh no, how was it?"]),
    c(REC, T, "It went really well!", ["The recital was tonight.", "And?"]),
    c(EXM, T, "It was easier than I expected.", ["The chemistry exam is done.", "How do you feel?"]),
    c(VIE, T, "It was lovely, we made an offer.", ["Hi.", "Did you see the house in Elmwood?"]),
    c(POT, F, "It was messy but fun.", ["Hey.", "How was the pottery class?"]),
    c(REV, T, "It went better than I thought.", ["Had my performance review today.", "How did they treat you?"]),
    c(FLT, F, "It got delayed two hours but fine.", ["Made it to Lisbon.", "How was the flight?"]),
    c(FIN, F, "We won it, two nil!", ["Big night last night.", "The football final! What happened?"]),
  ],
  "someone_else_head_noun": [
    c(WED, U, "The wedding was beautiful."),
    c(SUR, F, "The surgery went well, he's home."),
    c(PLY, F, "The play was adorable."),
    c(BRI, F, "The interview went well for him."),
    c(MUM, F, "The appointment was quick, all clear."),
    c(CER, F, "The ceremony was really moving."),
    c(GAL, U, "The gala went great, he got a ribbon."),
    c(LAU, F, "The launch was packed."),
    c(HEA, F, "The hearing went their way."),
    c(GRA, S, "The graduation was lovely, she cried."),
  ],
}

NOT_TOLD = {
  "still_ahead": [
    c(INT, T, "Still nervous about the interview."),
    c(DRV, T, "Can't stop thinking about the test."),
    c(DEN, T, "Really dreading the dentist."),
    c(REC, T, "Practising for the recital all morning."),
    c(WED, S, "Getting ready for the wedding now."),
    c(SUR, T, "Dad is nervous about the surgery."),
    c(PLY, T, "She's been rehearsing the play all week."),
    c(GAL, S, "The gala starts at ten."),
    c(EXM, T, "It's in an hour, wish me luck.", ["Morning.", "Is the chemistry exam today?"]),
    c(INT, T, "It is, I'm so nervous.", ["Hi.", "Is the bakery interview today?"]),
  ],
  "moved": [
    c(INT, T, "The interview got moved to next Tuesday."),
    c(DRV, T, "The test was moved to Friday."),
    c(REC, T, "The recital got pushed back to next month."),
    c(REV, T, "The review was moved to Monday."),
    c(BRI, T, "His interview got moved to next week."),
    c(MUM, T, "The appointment was moved to the 3rd of December."),
    c(LAU, T, "The launch got pushed to the spring."),
    c(HEA, T, "The hearing was moved to January."),
    c(POT, T, "It got moved to next Thursday.", ["Hey.", "Pottery tonight?"]),
    c(CER, T, "It was moved to Friday.", ["Hi.", "Is Tomas's ceremony today?"]),
  ],
  "asking_her": [
    c(INT, T, "What should I wear to the interview?"),
    c(DRV, T, "Any tips for the test?"),
    c(WED, S, "Do you think the wedding will run late?"),
    c(EXM, T, "Can you quiz me before the exam?"),
    c(VIE, T, "What should I ask at the viewing?"),
    c(FLT, T, "Should I get to the airport early for the flight?"),
    c(GRA, F, "What do you get someone for a graduation?"),
    c(SUR, T, "How long does knee surgery usually take?"),
    c(FIN, T, "Who do you think will win the final?"),
    c(PLY, T, "Was it okay to miss the dress rehearsal for the play?"),
  ],
}


def stamp(day: str, clock: str) -> float:
    return datetime.fromisoformat(f"{day}T{clock}+00:00").timestamp()


def timed(case: dict) -> dict:
    out = {"open": case["open"], "open_at": stamp("2026-11-16", "12:00"), "prev": case["prev"], "said": case["said"],
           "said_at": stamp(case["day"], "12:40")}
    if case["prev"]:
        out["prev_at"] = stamp(case["day"], "12:20")
    return out


def got(item: dict) -> str:
    """The thread's state after his line, on a fresh store; "no-thread" when the opening line opened none."""
    clock = {"now": item["open_at"]}
    with tempfile.TemporaryDirectory() as home:
        store = MemoryStore(Path(home) / "memory.sqlite3", clock=lambda: clock["now"])
        try:
            turns = [(item["open_at"], item["open"], "Mm.")]
            if item["prev"]:
                turns.append((item["prev_at"], item["prev"][0], item["prev"][1]))
            turns.append((item["said_at"], item["said"], "Mm."))
            for i, (at, his, hers) in enumerate(turns):
                clock["now"] = at
                store.add_turn(str(i), his, hers, hers)
                store.learn_from(his)
            threads = store.threads()
            return threads[0].state if threads else "no-thread"
        finally:
            store.close()


def record() -> dict:
    return {side: {cls: [{**timed(case), "got": None} for case in cases] for cls, cases in sets.items()}
            for side, sets in (("told", TOLD), ("not_told", NOT_TOLD))}


def main() -> int:
    sets = record()
    for classes in sets.values():
        for items in classes.values():
            for item in items:
                item["got"] = got(item)
    text = json.dumps(sets, indent=1, ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        if not FIXTURE.exists() or FIXTURE.read_text() != text:
            print(f"round24: {FIXTURE.name} is out of date: run python3 tools/round24_sets.py")
            return 1
        print(f"round24: {FIXTURE.name} is current")
        return 0
    FIXTURE.write_text(text)
    for side, classes in sets.items():
        print(side, {cls: sum(i["got"] == "settled" for i in items) for cls, items in classes.items()})
    return 0


if __name__ == "__main__":
    sys.exit(main())
