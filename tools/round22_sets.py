"""Round 22's groundedness traps (lead, 2026-12-07): a learned line is his only when it is grounded in his own words of
that exchange (round 22 had memory.py `ungrounded`; the lead took it out on 2026-12-13), and "He has no pets mentioned." / "No plans with a date
are mentioned." are not facts (LEARN_EMPTY). Written before the rule. This records what the learn call's path
(learn_empty, about_him, learn_inferred onto a fresh store) gives for each line into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round22.json ("got"); amika-brain/tests/test_round22.py holds the counts and
MemoryRound22Tests.swift gives the same "got" in Swift. `--check` fails when a line's result changed and was not
re-recorded. Made-up text only.

  traps   Sides: drop_invented_noshare (shares no word with his), drop_from_her (her suggestion, not his words),
          drop_echo_prompt (the prompt's own words), drop_known_hole_shares_one_word (one word his, the rest made up):
          none files. keep_exact, keep_morphology, keep_names_marks, keep_pure_frame: all file. lost_paraphrase and
          lost_count: his, said in other words or a count he did not say; the rule's known cost, they do not file.
  learn45 The free learn model's own facts (gemma-3-4b-it Q4_K_M, llama-cpp, the phone's JSON grammar) on 45 made-up
          lines (30 likes of his, 15 traps), as it proposed them: what files is recorded, for parity."""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R18 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R18)

FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/round22.json"
LOST = {"He has two children.": "lost_count"}


def got(item: dict) -> object:
    return R18.shape(item["said"], item["facts"])


def record(sets: dict) -> dict:
    return {cls: {side: [{**item, "got": got(item)} for item in items] for side, items in sides.items()}
            for cls, sides in sets.items()}


def build(traps: Path, learned: Path) -> dict:
    """The traps as written and the learn model's facts (scratch JSON)."""
    raw = json.loads(traps.read_text())
    out: dict[str, list] = {}
    for verdict, classes in ((v, raw[v]) for v in ("drop", "keep")):
        for cls, rows in classes.items():
            for said, _her, fact in rows:
                side = LOST.get(fact) or ("lost_paraphrase" if cls == "paraphrase_expected_loss" else f"{verdict}_{cls}")
                out.setdefault(side, []).append({"said": said, "facts": [fact]})
    rows = json.loads(learned.read_text())
    learn45: dict[str, list] = {}
    for r in rows:
        learn45.setdefault(f"{r['side']}_{r['class']}", []).append({"said": r["said"], "facts": [f["text"] for f in r["facts"]]})
    return {"traps": out, "learn45": learn45}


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
        print(f"round22 sets: {len(stale)} stale" + (f": {stale[:5]}" if stale else ""))
        return 1 if stale else 0
    FIXTURE.write_text(json.dumps(fresh, ensure_ascii=False, indent=1) + "\n")
    print(f"round22 sets: {sum(len(i) for s in fresh.values() for i in s.values())} lines recorded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
