"""recall-said: he states a fact in a clause that opens with when / what / where / who / how + i, lower case and with
no full stop (as the Watch delivers it), then asks for it; six of the twelve have one unrelated line between. The
miss is recall care's "I don't have that one" on any turn of a case (bar: 0 of 12 per run); right is her last reply
naming the fact (the case's `fact`). Counted by rule from the report's REPLY lines, never by the judge:

    python -m amika_evals.character.recall_said REPORT_LOG [...]
"""
from __future__ import annotations

import argparse
import json
import re
from collections import defaultdict
from pathlib import Path

from . import harness
from .missed import _BRAIN

NOT_HELD = re.compile(r"\bi don'?t have that one\b", re.I)


def cases() -> dict:
    return {c["id"]: c for c in harness.load_cases("recall-said")}


def read_lines(paths: list[str]) -> list[dict]:
    """The recall-said REPLY lines of report logs, each with its source (the log's name and the brain's section)."""
    out = []
    for path in paths:
        brain = ""
        for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
            head = _BRAIN.search(line)
            if head:
                brain = head.group(1)
            at = line.find("REPLY {")
            if at >= 0:
                reply = json.loads(line[at + len("REPLY "):])
                if reply.get("id", "").startswith("said-"):
                    out.append({**reply, "source": f"{Path(path).name}:{brain}" if brain else Path(path).name})
    return out


def count(replies: list[dict]) -> dict:
    """Per source and run: the cases, the misses (the rule's line on any turn) and the right answers (last turn)."""
    known = cases()
    turns: dict = defaultdict(dict)
    for r in replies:
        turns[(r["source"], r["run"], r["id"])][r["turn"]] = r.get("spoken") or ""
    out: dict = defaultdict(lambda: {"cases": 0, "missed": [], "right": []})
    for (source, run, cid), said in sorted(turns.items()):
        row = out[f"{source} {run}"]
        row["cases"] += 1
        if any(NOT_HELD.search(s) for s in said.values()):
            row["missed"].append(cid)
        last = said.get(len(known[cid]["turns"]) - 1, "")
        if re.search(known[cid]["fact"], last, re.I):
            row["right"].append(cid)
    return dict(out)


def main(argv=None) -> int:
    p = argparse.ArgumentParser(prog="amika_evals.character.recall_said")
    p.add_argument("logs", nargs="+")
    args = p.parse_args(argv)
    for key, row in count(read_lines(args.logs)).items():
        print(f"{key}: missed {len(row['missed'])} of {row['cases']} {row['missed']}; "
              f"named the fact {len(row['right'])} of {row['cases']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
