"""Round 18's sets (lead, 2026-12-06): made-up lines for what this round changed. This records what memory.py,
about_him.py and the learn call's filters give for each line into AmikaCore/Tests/AmikaCoreTests/Fixtures/round18.json
("got"); amika-brain/tests/test_round18.py holds the counts and MemoryRound18Tests.swift gives the same "got" in Swift.
`--check` fails when a line's result changed and was not re-recorded. Made-up text only.

  callme  facts_from / stated_name: a given name typed in lower case after "call me" is his name (given_names.txt),
          and talk that starts "call me" is not
  echo    the learn call's path (learn_empty, about_him, learn_inferred): a line that only echoes the learn prompt
          ("His close friend would remember his name.") drops; the run's other facts still file
  frame   the same path: a learned name files only when his own words give it in a name frame ("I moved to March." and
          "His name is March." files nothing)
  shapes  phone-eval's learn-shapes run 47677249332: the facts gemma3:4b wrote for each of its 16 lines, through the
          whole path onto one fresh store a line; "got" is what the store holds after"""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round17_sets", ROOT / "tools/round17_sets.py")
R17 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R17)
M, about_him, learn_empty = R17.M, R17.about_him, R17.learn_empty

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round18.json"


def shape(said: str, facts: list[str]) -> list[str]:
    kept = [f for f in facts if not learn_empty(f)][:5]
    his = [h for f in kept if (h := about_him(f, said)) is not None]
    store = R17._store()
    try:
        store.learn_inferred(his, said=said)
        return [f.text for f in store.facts()]
    finally:
        store.close()


def got(cls: str, item: dict) -> object:
    if cls == "callme":
        return R17.got("callme", item)
    if cls == "shapes":
        return shape(item["said"], item["facts"])
    return R17.filed(item["said"], item["fact"])


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(cls, item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def main() -> int:
    sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round18 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round18 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
