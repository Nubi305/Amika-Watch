#!/usr/bin/env python3
"""A reader's marks for one run: `mark.py RUN OUT letter=value:id/seed,id/seed ...` writes marks/OUT.json, each mark with
the reply it was made on (score.py uses a mark only on those words). letter: a b c d e f g; value: 1 or 0."""
import json, sys
from pathlib import Path

run, out, groups = sys.argv[1], sys.argv[2], sys.argv[3:]
rows = {f"{r['id']}/{r['seed']}": r for r in map(json.loads, Path(run).read_text().splitlines())}
marks = json.loads(Path(out).read_text()) if Path(out).exists() else {}
for g in groups:
    head, keys = g.split(":")
    letter, value = head.split("=")
    for key in keys.split(","):
        ms = [m for m in marks.get(key, []) if m["letter"] != letter]
        ms.append({"letter": letter, "value": value == "1", "reply": rows[key]["reply"]})
        marks[key] = ms
Path(out).write_text(json.dumps(marks, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
