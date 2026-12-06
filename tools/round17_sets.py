"""Round 17's sets (lead, 2026-12-06): made-up lines of each class the rules and the learn call were fixed for, at least
30 true and 30 of talk that looks like them. This records what memory.py and about_him.py give for each line into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round17.json ("got"); amika-brain/tests/test_round17.py holds the counts and
MemoryRound17Tests.swift gives the same "got" in Swift. `--check` fails when a line's result changed and was not
re-recorded. Made-up text only.

  floor   the learn call's path (learn_empty, about_him, learn_inferred) keeps a fact whose one word is a name
  called  about_him: "called X" after his own I'm / I am / me is his name, not another person's
  places  facts_from: a compass or "central" word before a place; "Easter Island" is a place, "Easter Monday" is not
  onames  people_from: O' names after a relation
  keys    learn_from: a person typed with any apostrophe mark is one person, keyed straightened
  quotes  facts_from: what he quotes someone else saying is not his
  callme  facts_from: "Call me maybe" is not a name"""
from __future__ import annotations

import json
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "amika-brain"))
from amika_brain import memory as M  # noqa: E402
from amika_brain.about_him import about_him  # noqa: E402
from amika_brain.ollama import learn_empty  # noqa: E402

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round17.json"
AT = 1796032800


def _store() -> M.MemoryStore:
    return M.MemoryStore(os.path.join(tempfile.mkdtemp(), "m.db"), clock=lambda: AT)


def filed(said: str, fact: str) -> bool:
    if learn_empty(fact):
        return False
    his = about_him(fact, said)
    if his is None:
        return False
    store = _store()
    try:
        return store.learn_inferred([his], said=said) > 0
    finally:
        store.close()


def person_keys(said: str) -> list[str]:
    store = _store()
    try:
        store.learn_from(said, at=AT)
        return sorted(f.key for f in store.facts() if f.kind == "person")
    finally:
        store.close()


def got(cls: str, item: dict) -> object:
    said = item["said"]
    if cls == "floor":
        return filed(said, item["fact"])
    if cls == "called":
        return about_him(item["fact"], said)
    if cls == "onames":
        return [list(p) for p in M.people_from(said, {})]
    if cls == "keys":
        return person_keys(said)
    return {"facts": [list(f) for f in M.facts_from(said)], "name": M.stated_name(said)}


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(cls, item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def main() -> int:
    sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round17 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round17 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
