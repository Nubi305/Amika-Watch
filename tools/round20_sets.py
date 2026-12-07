"""Round 20's liking sets (lead, 2026-12-06, after learn-shapes line 10 filed "He likes Easter Island." from
"I'm from Easter Island."): a learned like or dislike does not file when his own words only state a plain fact (a closed
frame list) and carry no liking word from a closed list (memory.py `unliked`, MemoryRules.unliked). This records what
the learn call's path (learn_empty, about_him, learn_inferred onto a fresh store) gives for each line into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round20.json ("got"); amika-brain/tests/test_round20.py holds the counts and
MemoryRound20Tests.swift gives the same "got" in Swift. `--check` fails when a line's result changed and was not
re-recorded. Made-up text only.

  traps, blind_a, blind_b  Sides: drop (the learned like or dislike is not in his words), file (it is). traps were
        written before the rule; blind_a (tuned on) and blind_b (measured once, then "soft spot" and "had" tuned) each
        by a separate Fable agent that saw no code. The lead's ruling (B): only a plain-fact frame with no liking word
        drops, so most of "drop" still files (tracked, not gated); "file" must keep at least 39 of 40."""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R18 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R18)

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round20.json"


def got(item: dict) -> object:
    return R18.shape(item["said"], item["facts"])


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def build(traps: Path, a: Path, b: Path) -> dict:
    """The traps (written first) and the two blind sets as the Fable agents returned them (scratch JSON)."""
    out = {}
    for cls, path in (("traps", traps), ("blind_a", a), ("blind_b", b)):
        raw = json.loads(path.read_text())
        out[cls] = {side: [{"said": s, "facts": [f]} for s, f in raw[side]] for side in ("drop", "file")}
    return out


def main() -> int:
    if "--build" in sys.argv:
        i = sys.argv.index("--build")
        sets = build(*(Path(x) for x in sys.argv[i + 1:i + 4]))
    else:
        sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round20 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round20 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
