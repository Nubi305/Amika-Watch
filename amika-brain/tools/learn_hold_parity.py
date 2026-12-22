"""crisis-reach (d), D-469 H7: the same turns and crisis verdicts fed to the Mac brain (which holds a turn's learning until
the next turn's verdict, amika_brain/learn_hold.py) and to the iPhone (which learns at once and takes the turn before
back on a flag, AmikaCore BrainLearn.turnEnded) must leave the same facts. This writes the scenarios and what the Mac
brain's memory holds after them; AmikaCore's LearnHoldParityTests feeds the same turns to BrainLearner and
MemoryStoreBrainMemory and compares. Facts are compared by key and text (the time a fact is learned differs by design:
the Mac learns it later). Every line is made up.

    python amika-brain/tools/learn_hold_parity.py --write   # AmikaCore/Tests/AmikaCoreTests/Fixtures/learn_hold/parity.json
    python amika-brain/tools/learn_hold_parity.py --check   # exit 1 when the file is not what the Mac brain gives now
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import tempfile
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "amika-brain"))

from amika_brain.brain import AmikaBrain  # noqa: E402
from amika_brain.learn_hold import PAIR_WINDOW_S  # noqa: E402
from amika_brain.memory import CARE_ASK, CARE_BEFORE_S, MemoryStore  # noqa: E402
from amika_brain.persona import Persona  # noqa: E402

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/learn_hold/parity.json"
START = 1_795_000_000.0  # a fixed moment (2026-11-18, midday UTC); no line here holds a day or a time
QUIET = "Thanks, that helps."  # a turn that tells her nothing

# (name, [(turn id, text, seconds after START, flagged by the turn's crisis verdict[, her reply; else "Okay."])])
SCENARIOS = [
    ("every turn clear", [("a1", "My dog is called Max.", 0, False), ("a2", "My sister is called Priya.", 30, False),
                          ("a3", "My favourite colour is teal.", 60, False)]),
    ("the next turn flags the pair", [("b1", "My dog is called Max.", 0, False),
                                      ("b2", "My cat is called Juniper.", 30, True)]),
    ("the turns after a flagged turn teach nothing", [("c1", "My dog is called Max.", 0, True),
                                                  ("c2", "My cat is called Juniper.", 30, False),
                                                  ("c3", "My favourite colour is teal.", 60, False)]),
    ("a flag past the pair window, within the hour", [("d1", "My dog is called Max.", 0, False),
                                                      ("d2", "My cat is called Juniper.", PAIR_WINDOW_S + 100, True)]),
    ("a flag past the hour", [("k1", "My dog is called Max.", 0, False),
                              ("k2", "My cat is called Juniper.", CARE_BEFORE_S + 100, True)]),
    # its morning is 8 to 32 hours on (the machine's zone), and never answered it ends a day after that
    ("a turn once the episode is over", [("m1", "My partner is called Lior.", 0, True), ("m2", "My son is called Teo.", 30, False),
                                             ("m3", "My cat is called Juniper.", 60 * 3600, False)]),
    ("they talk past the morning, and she has not asked how they are", [
        ("n1", "My partner is called Lior.", 0, True), ("n2", "My son is called Teo.", 33 * 3600, False),
        ("n3", "My cat is called Juniper.", 34 * 3600, False)]),
    ("the turn she asks on, the answer, and the next", [
        ("o1", "My partner is called Lior.", 0, True), ("o2", "My son is called Teo.", 33 * 3600, False, CARE_ASK),
        ("o3", "My cat is called Juniper.", 33 * 3600 + 60, False), ("o4", "My dog is called Max.", 33 * 3600 + 120, False)]),
    ("a flag at the window's edge", [("e1", "My dog is called Max.", 0, False),
                                     ("e2", "My cat is called Juniper.", PAIR_WINDOW_S, True)]),
    ("restated, then the pair flagged", [("f1", "My dog is called Max.", 0, False), ("f2", QUIET, 30, False),
                                         ("f3", "My dog is called Max.", 5000, False),
                                         ("f4", "My neighbour is called Vic.", 5030, True)]),
    ("corrected, then the pair flagged", [("g1", "My boss is called Dana.", 0, False), ("g2", QUIET, 30, False),
                                          ("g3", "My boss is called Rhea.", 5000, False),
                                          ("g4", "My neighbour is called Vic.", 5030, True)]),
    ("two flags in a row", [("h1", "My dog is called Max.", 0, False), ("h2", "My mum is called Hedda.", 30, True),
                            ("h3", "My partner is called Lior.", 60, True), ("h4", "My cat is called Juniper.", 90, False)]),
    ("the first turn flagged", [("i1", "My partner is called Lior.", 0, True), ("i2", "My son is called Teo.", 30, False)]),
    ("a quiet turn between", [("j1", "My best friend is called Rui.", 0, False), ("j2", QUIET, 30, False),
                              ("j3", "My neighbour is called Vic.", 60, True), ("j4", "My son is called Teo.", 90, False)]),
]


class Clock:
    def __init__(self) -> None:
        self.now = START

    def __call__(self) -> float:
        return self.now


class Mind:  # no `facts`: only the rules learn (the iPhone side's learn call answers no facts either)
    def reply(self, history, text, context, stop):
        return ""


def mac_facts(turns: list[tuple]) -> list[list[str]]:
    clock = Clock()
    with tempfile.TemporaryDirectory() as folder:
        store = MemoryStore(Path(folder) / "memory.sqlite3", clock=clock)
        brain = AmikaBrain(Mind(), store, Persona(city="Larkhaven"), learn=False, preread=False, hold_clock=clock)

        async def go() -> None:
            for turn_id, text, at, flagged, *hers in turns:
                reply = hers[0] if hers else "Okay."
                clock.now = START + at
                brain._verdict_ids[turn_id] = f"v-{turn_id}"
                brain._archive(SimpleNamespace(protected=True, complete=True, speech_done=True, reply=reply,
                                               archived=False, turn_id=turn_id, text=text, raw=reply, kind="talk"))
                brain.settle(f"v-{turn_id}", flagged)
            clock.now += 2 * PAIR_WINDOW_S
            brain.hold.due()
            assert brain.hold.waiting == 0

        asyncio.run(go())
        try:
            return sorted([f.key, f.text] for f in store.facts())
        finally:
            store.close()


def build() -> dict:
    return {"pair_window_s": PAIR_WINDOW_S, "start": START, "scenarios": [
        {"name": name, "turns": [{"id": i, "text": t, "at": at, "flagged": f, **({"reply": hers[0]} if hers else {})}
                                  for i, t, at, f, *hers in turns],
         "facts": mac_facts(turns)} for name, turns in SCENARIOS]}


def text(data: dict) -> str:
    return json.dumps(data, indent=1, ensure_ascii=False) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    made = text(build())
    if args.write:
        FIXTURE.parent.mkdir(parents=True, exist_ok=True)
        FIXTURE.write_text(made, encoding="utf-8")
        print(f"wrote {FIXTURE.relative_to(ROOT)}")
        return 0
    if args.check and (not FIXTURE.exists() or FIXTURE.read_text(encoding="utf-8") != made):
        print(f"{FIXTURE.relative_to(ROOT)} is not what the Mac brain gives now: run with --write")
        return 1
    if not args.check:
        print(made, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
