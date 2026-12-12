"""Round 23's denial traps (lead, item 2): a like he takes back in a closed form (memory.py `_DENIED`,
MemoryRules.likingDenied) does not file: a line ending ", not.", "Joking." / "Kidding." as a sentence of its own,
", joking,", a line ending "but that's long gone" / "long gone now" / "not any more". What follows the take-back is
his: "just kidding, I hate it" keeps the dislike he states, never the like. Written before the rule. This records what
the learn call's path (learn_empty, about_him, learn_inferred onto a fresh store) gives for each line into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round23.json ("got"); amika-brain/tests/test_round23.py holds the counts and
MemoryRound23Tests.swift gives the same "got" in Swift. `--check` fails when a line's result changed and was not
re-recorded. Made-up text only.

  traps  Sides: drop_not, drop_joking, drop_gone, drop_like_after_denial: none files. keep_dislike_after (the dislike
         he states after taking a like back), keep_same_words (the same words, not about the like): all file.
         held_round21: "any more" / "whether" in his sentence already keep a like from filing (round 21); a vetoed
         like goes on memory-see's "She learned" card later (D-1401). Recorded as it is."""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R18 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R18)

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round23.json"


def got(item: dict) -> object:
    return R18.shape(item["said"], item["facts"])


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def build(traps: Path) -> dict:
    """The traps as written (scratch JSON)."""
    raw = json.loads(traps.read_text())
    return {"traps": {side: [{"said": s, "facts": [f]} for s, f in items] for side, items in raw.items()
                      if side != "about"}}


def main() -> int:
    if "--build" in sys.argv:
        sets = build(Path(sys.argv[sys.argv.index("--build") + 1]))
    else:
        sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round23 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round23 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
