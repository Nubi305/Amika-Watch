"""Round 21's liking traps (lead, 2026-12-07): a liking word counts as his only in his own frame (memory.py
`liked_by_another`, MemoryRules.likedByAnother), so a learned like or dislike whose words carry liking words that are
all someone else's ("My wife loves gardening.", "I don't hate my boss", "my dad always said 'I love a good western'")
does not file, and is not moved onto anyone. Written before the rule. This records what the learn call's path
(learn_empty, about_him, learn_inferred onto a fresh store) gives for each line into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round21.json ("got"); amika-brain/tests/test_round21.py holds the counts and
MemoryRound21Tests.swift gives the same "got" in Swift. `--check` fails when a line's result changed and was not
re-recorded. Made-up text only.

  traps  Sides: drop_other (another person's liking word), drop_not_his (his own liking word, negated, supposed,
         reported or hedged), drop_we (we / they / the kids, said of others): none files as his. keep (his own
         liking word, near the same words), keep_we ("me and the wife", "us lot"): all file. Then, after
         fable-review-core's blind set on 1e4d4215, written before each widening: keep_two_verbs, keep_aside,
         keep_hedge, keep_quote, keep_never_praise, keep_belief_own, keep_used_to_now (all file) and
         drop_two_verbs_other, drop_hedge_report, drop_feel_like, drop_dropped, drop_denied, drop_belief, drop_wonder
         (none files as his)."""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R18 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R18)

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round21.json"


def got(item: dict) -> object:
    return R18.shape(item["said"], item["facts"])


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def build(traps: Path) -> dict:
    """The traps as written (scratch JSON)."""
    raw = json.loads(traps.read_text())
    return {"traps": {side: [{"said": s, "facts": [f]} for s, f in items] for side, items in raw.items()}}


def main() -> int:
    if "--build" in sys.argv:
        i = sys.argv.index("--build")
        sets = build(Path(sys.argv[i + 1]))
    else:
        sets = json.loads(FIXTURE.read_text())
    fresh = record(sets)
    if "--check" in sys.argv:
        stale = [(cls, side, a["said"]) for cls, sides in sets.items() for side, items in sides.items()
                 for a, b in zip(items, fresh[cls][side]) if a.get("got") != b["got"]]
        print(f"round21 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round21 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
