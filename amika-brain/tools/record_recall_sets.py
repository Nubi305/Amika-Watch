"""Records recall_care's `asks` and `held` on every line of the recall sets, for the Swift twin's parity
(docs/briefs/his-life.md: Swift and Python give the same `asks` and `held` on every line of every set).

Lines: the his-life set (amika-brain/tests/fixtures/his_life.json), and every line of his in the character eval's
recall-heldout, recall-heldout-2, recall-heldout-3, backstory, backstory-2, held-out, memory-long and the week, with
what she is given for each: the earlier lines of the case (the week: of the day) and, for memory-long and the week,
what a MemoryStore seeded with what he said before recalls for it.

  python amika-brain/tools/record_recall_sets.py          write AmikaCore/Tests/AmikaCoreTests/Fixtures/recall_sets.json
  python amika-brain/tools/record_recall_sets.py --check  exit 1 when that file is behind the Python rule

Made-up text only.
"""
from __future__ import annotations

import argparse
import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = ROOT.parent
sys.path.insert(0, str(ROOT))
from amika_brain import memory, recall_care  # noqa: E402
from amika_brain.persona import Segment  # noqa: E402

AT = 1796220000.0  # a fixed clock (2026-12-01), so the recall a store gives does not change from day to day
OUT = REPO / "AmikaCore/Tests/AmikaCoreTests/Fixtures/recall_sets.json"
CASES = REPO / "testkit/evals/character/cases"
WEEK = REPO / "testkit/evals/character/week/week.json"


def _line(set_name: str, cid: str, text: str, said: list[str], context: str = "") -> dict:
    return {"set": set_name, "id": cid, "text": text, "said": said, "context": context,
            "asks": recall_care.asks(text), "held": recall_care.held(text, said, context),
            "wide": recall_care.asks_wide(text), "thing": recall_care.asks_thing(text, said)}


def lines() -> list[dict]:
    out: list[dict] = []
    his = json.loads((ROOT / "tests/fixtures/his_life.json").read_text())
    for part in ("life", "talk", "talk_lead", "talk_first", "life_speech", "talk_speech", "life_noun", "talk_noun", "vent", "vent_be", "held", "held_speech"):
        for c in his[part]:
            out.append(_line(f"his-life/{part}", c["id"], c["text"], c.get("said", []), c.get("context", "")))
    t2 = json.loads((ROOT / "tests/fixtures/his_life_tier2.json").read_text())  # round 7: tier 2's gate
    for part in ("fresh_talk", "class_lines"):
        for c in t2[part]:
            out.append(_line(f"tier2/{part}", c["id"], c["text"], []))
    b6 = json.loads((ROOT / "tests/fixtures/his_life_blind6.json").read_text())
    for part in ("life", "talk"):
        for c in b6[part]:
            out.append(_line(f"blind6/{part}", c["id"], c["text"], []))
    for part in ("made_up", "honest", "guess_q", "held_right", "near_miss", "one_word_ok", "one_word_name"):
        for c in b6[part]:
            out.append(_line(f"blind6/{part}", c["id"], c["his"], c.get("said", [])))
    r51 = json.loads((ROOT / "tests/fixtures/his_life_r51.json").read_text())  # round 51: the ask frames and their traps
    out += [_line("r51/ordinary", c["id"], c["text"], []) for c in r51["ordinary"]]
    out += [_line("r51/frames", c["id"], c["his"], c["said"]) for c in r51["frames"]]
    s52 = json.loads((ROOT / "tests/fixtures/his_life_stranger52.json").read_text())  # round 52: a stranger's asks, talk
    out += [_line("s52/asks", c["id"], c["text"], []) for c in s52["asks"]]
    out += [_line("s52/ordinary", c["id"], c["his"], []) for c in s52["ordinary"]]
    s53 = json.loads((ROOT / "tests/fixtures/his_life_stranger53.json").read_text())  # round 53: a stranger's build set
    for kind in ("asks", "ordinary", "rhetorical", "real_lookalike"):
        out += [_line(f"s53/{kind}", f"{kind[0]}{i + 1}", t, []) for i, t in enumerate(s53[kind])]
    s53b = json.loads((ROOT / "tests/fixtures/his_life_stranger53b.json").read_text())  # round 53: the reported set
    for kind in ("asks", "ordinary", "rhetorical", "real_lookalike"):
        out += [_line(f"s53b/{kind}", f"{kind[0]}{i + 1}", t, []) for i, t in enumerate(s53b[kind])]
    s53c = json.loads((ROOT / "tests/fixtures/his_life_stranger53c.json").read_text())  # round 53: the reported set
    for kind in ("asks", "ordinary", "rhetorical", "real_lookalike"):
        out += [_line(f"s53c/{kind}", f"{kind[0]}{i + 1}", t, []) for i, t in enumerate(s53c[kind])]
    d6 = json.loads((ROOT / "tests/fixtures/his_life_6d.json").read_text())  # 6d: the gate's lost forms (made up)
    for part in ("gate_life", "gate_talk"):
        for c in d6[part]:
            out.append(_line(f"6d/{part}", c["id"], c["text"], []))
    for name in ("nomy54c", "nomy54c2", "nomy54c3"):  # round 54c2: an ask with no "my" after a thing a row holds
        for c in json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())["cases"]:
            out.append(_line(name, c["id"], c["his"], c["held"]))
    for name in ("recall-heldout", "recall-heldout-2", "recall-heldout-3", "backstory", "backstory-2", "heldout"):
        for c in json.loads((CASES / f"{name}.json").read_text()):
            turns = [t if isinstance(t, str) else (t.get("user") or t.get("text") or "") for t in c.get("turns", [])]
            for i, t in enumerate(turns):
                out.append(_line(name, f"{c['id']}#{i}", t, turns[:i]))
    with tempfile.TemporaryDirectory() as tmp:
        ml = json.loads((CASES / "memory-long.json").read_text())
        store = memory.MemoryStore(Path(tmp) / "ml.db", clock=lambda: AT)
        k = 0
        for day in ml["days"]:
            for user, reply, _clock in day["said"]:
                k += 1
                store.add_turn(f"t{k}", user, reply, reply)
                store.learn_from(user)
        for q in ml["questions"]:
            out.append(_line("memory-long", q["id"], q["ask"], [store.recall(q["ask"]).block()]))
        week = json.loads(WEEK.read_text())
        store = memory.MemoryStore(Path(tmp) / "week.db", clock=lambda: AT)
        for d, day in enumerate(week["days"]):
            today: list[str] = []
            for i, t in enumerate(day["turns"]):
                said = t.get("say") or ""
                out.append(_line("week", f"d{d}#{i}", said, today[-8:] + [store.recall(said).block()]))
                k += 1
                store.add_turn(f"t{k}", said, "Mm.", "Mm.")
                store.learn_from(said)
                today.append(said)
    return out


def repairs() -> list[dict]:
    """recall_care.repair and .check on her replies to a recall question (round 6, D-436), each with what grounds the
    turn (his words and what she was given) and the FALLBACK line picked by his words: his-life reply_claim and
    reply_honest, blind round 5 and the sixth blind set."""
    his_life = json.loads((ROOT / "tests/fixtures/his_life.json").read_text())
    rows = [("repair", f"his-life/{part}", c["id"], c["text"], "Which town did I grow up in?", [])
            for part in ("reply_claim", "reply_honest") for c in his_life[part]]
    for name in ("blind5", "blind6", "blind7"):
        blind = json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())
        rows += [("repair", f"{name}/{part}", c["id"], c["reply"], c["his"], []) for part in ("made_up", "honest", "guess_q")
                 for c in blind.get(part, [])]
        rows += [(kind, f"{name}/{part}", c["id"], c["reply"], c["his"], c["said"]) for kind in ("check", "repair")
                 for part in ("held_right", "near_miss", "one_word_ok", "one_word_name") for c in blind.get(part, [])]
    d6 = json.loads((ROOT / "tests/fixtures/his_life_6d.json").read_text())  # 6d: 31-a and 31-b (made up)
    rows += [("check", f"6d/{part}", c["id"], c["reply"], c["his"], c["said"]) for part in ("comma_names", "values")
             for c in d6[part]]
    r44 = json.loads((ROOT / "tests/fixtures/his_life_r44.json").read_text())  # round 44: traps after each prefix, whole
    rows += [("repair", "r44/traps", f"{c['id']}/{k}", pre + c["reply"], c["his"], []) for c in r44["traps"]
             for k, pre in enumerate(r44["prefixes"])]
    rows += [("repair", "r44/whole", c["id"], c["reply"], c["his"], []) for c in r44["whole"]]
    r51 = json.loads((ROOT / "tests/fixtures/his_life_r51.json").read_text())  # round 51: unheld made-up and honest
    rows += [("repair", f"r51/{k}", c["id"], c[k], c["his"], []) for k in ("made_up", "honest") for c in r51["frames"]]
    out = []
    for kind, part, cid, text, his, given in rows:
        reply = [Segment(text, "casual_neutral")]
        ground = recall_care.Ground([his, *given], derive=given)
        line, index = recall_care.fallback(his, None)
        said, fired = (recall_care.repair if kind == "repair" else recall_care.check)(reply, ground, line)
        out.append({"set": part, "id": cid, "kind": kind, "text": text, "his": his, "given": given,
                    "line": index, "out": [s.text for s in said], "fired": fired})
    return out


def cuts() -> list[dict]:
    """recall_care.cut (round 7, tier 2) on whole replies: both strangers' value-naming replies (ground: his line) and
    every reply of blind round 5 and the sixth blind set (ground: his question and what he had said)."""
    t2 = json.loads((ROOT / "tests/fixtures/his_life_tier2.json").read_text())
    rows = [(f"tier2/{part}", c["id"], c["reply"], c["text"], []) for part in ("valued_first", "valued_fresh") for c in t2[part]]
    for name in ("blind5", "blind6"):
        blind = json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())
        rows += [(f"{name}/{part}", c["id"], c["reply"], c["his"], c.get("said", [])) for part, cases in blind.items()
                 if isinstance(cases, list) for c in cases if isinstance(c, dict) and "reply" in c and "his" in c]
    s52 = json.loads((ROOT / "tests/fixtures/his_life_stranger52.json").read_text())  # round 52: ordinary replies
    rows += [("s52/ordinary", c["id"], c["reply"], c["his"], []) for c in s52["ordinary"]]
    r53 = json.loads((ROOT / "tests/fixtures/his_life_replies53.json").read_text())  # round 53: a stranger's replies
    rows += [(f"r53/{c['kind']}", c["id"], c["reply"], c["his"], c["held"]) for c in r53["cases"]]
    r53c = json.loads((ROOT / "tests/fixtures/his_life_replies53c.json").read_text())  # round 53: the reported replies
    rows += [(f"r53c/{c['kind']}", c["id"], c["reply"], c["his"], c["held"]) for c in r53c["cases"]]
    for name in ("replies54", "values54", "why54", "heldwrong54", "derive54b"):  # round 54: a fourth stranger's replies, changed
        # values, why-lines; and held values said wrong (the binding to his ask's rows)
        r54 = json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())
        rows += [(f"{name}/{c['kind']}", c["id"], c["reply"], c["his"], c["held"]) for c in r54["cases"]]
    r52 = json.loads((ROOT / "tests/fixtures/his_life_r52.json").read_text())  # round 52 (3): the lowercase guess
    rows += [("r52/guess", c["id"], c["reply"], c["his"], c["given"]) for c in r52["guess"]]
    out = []
    for part, cid, text, his, given in rows:
        kept, fired, seen = recall_care.cut([Segment(text, "casual_neutral")], recall_care.Ground([his, *given], derive=given))
        out.append({"set": part, "id": cid, "text": text, "his": his, "given": given, "out": [s.text for s in kept],
                    "fired": fired, "seen": seen})
    return out


NUMBER_TEXTS = [  # 6b: the number grammar on both sides (times of day, short years, words, digits)
    "7pm", "7 pm", "7 p.m.", "seven pm", "seven o'clock", "19:00", "21:00", "9:15", "09:15am", "12am", "0:30",
    "half three", "half past three", "half 11", "quarter to four", "quarter past 12", "quarter after nine",
    "half an hour", "half the time", "half a dozen", "back in '98", "class of '05", "1998", "nineteen ninety-eight",
    "nineteen eighty-four", "two hundred and five", "2,000", "twenty-first", "the second of March", "that one",
    "flight at 6:45 on the 3rd", "we met in March 2019 at half seven", "it's 25:00", "room 4, 10:61",
    # 6c: a run of number words ends at punctuation
    "You've got three \u2014 two brothers and a sister.", "three, two, one", "three - two", "twenty-one candles",
    "one hundred and twenty", "forty; maybe fifty", "seven (or eight)",
    # 6d: thousands and hours said another way
    "23k", "12.5k", "5k", "23 grand", "twenty-three grand", "fifty five k", "thirty-one and a half thousand",
    "twelve thousand, five hundred", "two thousand, and three", "two in the afternoon", "seven tonight", "nine at night",
    "one at night", "twelve at night", "seven in the morning", "3 this afternoon", "eleven tomorrow morning",
]


def _long_runs() -> list[str]:
    """D-470 (MUST): digit runs of 16 to 40 digits in every form the reader takes, and the 15-digit edge: none traps,
    both ports read the same (a run over 15 digits is not read as a number)."""
    out = []
    for n in (15, 16, 19, 20, 25, 40):
        d = ("1234567890" * 4)[:n]
        commas = f"{int(d):,}"
        out += [f"it was {d} units", f"the code is {commas}", f"it was {d}.5 units", f"pi is 3.{d}",
                f"{commas}.25 total", f"about {d}k", f"maybe {d} grand", f"{d[:12]}.{d[12:]}k",
                f"- My meter reading is {d}.\n- The bill was 58.20.", f"You said {d}, I think."]
    # 400 digits right before "k" or "grand" (true-word's audit: a float of it would be inf), and the ",000k" remnant
    d = "7" * 400
    out += [f"it was {d}k", f"it was {d} k", f"about {d} grand", f"${d}k", f"{d}.5k", f"0.{d}k", f"5.{d}k", f"{d},000k",
            f"{d}.{d}k", f"it was {d} units", f"it cost {'1,' * 130}000k", f"- My balance is {d}k.\n- The fee was 12.50."]
    return out + [" ".join(["hundred"] * 12), "nine hundred " * 6 + "thousand", "a hundred thousand million billion"]


def numbers() -> list[dict]:
    """recall_care._numbers on fixed texts, both ways (alone or not), each reading sorted."""
    return [{"text": t, "alone": a, "out": [sorted(r) for r in recall_care._numbers(t, alone=a)]}
            for t in NUMBER_TEXTS + _long_runs() for a in (False, True)]


# round 54 (the binding): one recall block of many lines, as the brain gives it; a row pointing back goes with the one
# before it, and a value held only by an unrelated line does not answer his ask
BIND54 = [
    ("Your train leaves at 6:40.", "When does my train leave?",
     "- My train leaves at 7:15.\n- I ran 6 km in 40 minutes.\n- The 6:40 bus is always late."),
    ("It's 1,275 now.", "What's my rent now?", "- My rent was 1,200.\n- It went up to 1,275 in June.\n- I'm 41."),
    ("You owe him 70.", "How much do I owe Kasimir?", "- I owe Kasimir 60 from poker.\n- My dad turns 70 in March."),
    ("Your flight is KR 318 from Terminal 2.", "What's my flight number?",
     "- My flight is KR 318.\n- The hotel is 3 nights.\n- Terminal 2."),
    ("It's 50 more, 690 instead of 640.", "How much more is my season ticket?",
     "- My season ticket was 640 last year.\n- The renewal is 690."),
]


def trims() -> list[dict]:
    """recall_care.trim_held (round 44, 2a) on her replies to a held recall question, sentence by sentence from no count:
    every reply of blind round 5 and the sixth and seventh blind sets (ground: his question and what he had said)."""
    r44 = json.loads((ROOT / "tests/fixtures/his_life_r44.json").read_text())  # round 44 (2a): the held cases
    rows = [("r44/held", c["id"], c["reply"], c["his"], c["said"]) for c in r44["held"]]
    r51 = json.loads((ROOT / "tests/fixtures/his_life_r51.json").read_text())  # round 51: true replies on a held turn
    rows += [("r51/true", c["id"], c["true"], c["his"], c["said"]) for c in r51["frames"]]
    for name in ("blind5", "blind6", "blind7"):
        blind = json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())
        rows += [(f"{name}/{part}", c["id"], c["reply"], c["his"], c.get("said", [])) for part, cases in blind.items()
                 if isinstance(cases, list) for c in cases if isinstance(c, dict) and "reply" in c and "his" in c]
    for name in ("values54", "heldwrong54", "derive54b"):  # round 54: changed values, held values said wrong and (54b)
        # derived values, on a held turn
        r54 = json.loads((ROOT / f"tests/fixtures/his_life_{name}.json").read_text())
        rows += [(f"{name}/{c['kind']}", c["id"], c["reply"], c["his"], c["held"]) for c in r54["cases"]]
    rows += [("bind54/block", f"b{i}", text, his, [block]) for i, (text, his, block) in enumerate(BIND54)]
    out = []
    for part, cid, text, his, given in rows:
        kept, fired, seen = recall_care.trim_held([Segment(text, "casual_neutral")], recall_care.Ground([his, *given], derive=given))
        out.append({"set": part, "id": cid, "text": text, "his": his, "given": given, "out": [s.text for s in kept],
                    "fired": fired, "seen": seen})
    return out


def render() -> str:
    return json.dumps({"about": __doc__.split("\n\n")[0], "lines": lines(), "repairs": repairs(), "numbers": numbers(), "cuts": cuts(),
                       "trims": trims()}, indent=1,
                      ensure_ascii=False) + "\n"


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args(argv)
    text = render()
    if args.check:
        if not OUT.exists() or OUT.read_text() != text:
            print(f"{OUT.name} is behind recall_care.py: run amika-brain/tools/record_recall_sets.py")
            return 1
        return 0
    OUT.write_text(text)
    n = text.count('"set":')
    print(f"wrote {OUT}: {n} lines")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
