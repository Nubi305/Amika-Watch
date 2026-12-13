"""Round 19's sets (lead, 2026-12-06, after fable-review-core's BLOCKER on 1684d901): two blind sets of made-up lines,
"a" and "b", each written by a separate Fable agent that saw no code or rule. The rules were tuned on "a" (so it no
longer measures them); "b" was measured once, untuned. This records what memory.py, about_him.py and the learn call's
filters give for each line into AmikaCore/Tests/AmikaCoreTests/Fixtures/round19.json ("got");
amika-brain/tests/test_round19.py holds the counts and MemoryRound19Tests.swift gives the same "got" in Swift.
`--check` fails when a line's result changed and was not re-recorded. Made-up text only.

  name_a, name_b    facts_from / stated_name. Sides: talk (lower-case "call me" talk, no name), refused_lower and
                    refused_cap (a refusal, or a name in someone else's words: none), real_lower and real_cap (his own
                    name: "expect")
  learn_a, learn_b  the learn call's path (learn_empty, about_him, learn_inferred) onto a fresh store; "got" is what the
                    store holds after. Sides: other_person (a line naming someone else, or a name he refuses, and a
                    wrong learned "His name is X."; his name must never be filed), echo (a learned line that only
                    reports the exchange: "The user said ...", "He said: ...", "User: ..."; nothing files)"""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R18 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R18)
M = R18.M

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round19.json"


def got(cls: str, item: dict) -> object:
    if cls.startswith("learn"):
        return R18.shape(item["said"], item["facts"])
    return R18.got("callme", item)


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(cls, item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def build(a: Path, b: Path) -> dict:
    """The fixture's lines from the two blind sets as the Fable agents returned them (scratch JSON)."""
    out = {}
    for tag, path in (("a", a), ("b", b)):
        raw = json.loads(path.read_text())
        name = {side: [{"said": s, "expect": ""} for s in raw[side]] for side in ("talk", "refused_lower", "refused_cap")}
        name |= {side: [{"said": s, "expect": e} for s, e in raw[side]] for side in ("real_lower", "real_cap")}
        out[f"name_{tag}"] = name
        out[f"learn_{tag}"] = {side: [{"said": s, "facts": [f], "expect": []} for s, f in raw[side]]
                               for side in ("other_person", "echo")}
    return out


def main() -> int:
    if "--build" in sys.argv:
        i = sys.argv.index("--build")
        sets = build(Path(sys.argv[i + 1]), Path(sys.argv[i + 2]))
    else:
        sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round19 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round19 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
