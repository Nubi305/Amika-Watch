"""Writes deed care's parity vectors (AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json) from deed_care.py: every
line of every set in amika-brain/tests/deed/ (sets.json, and any other *.json there with a "cases" list), each with
what the Python rule says. AmikaCore's DeedCareParityTests then say whether the Swift port says the same.
docs/briefs/true-word.md.

  python amika-brain/tools/deed_vectors.py            write the vectors
  python amika-brain/tools/deed_vectors.py --check    exit 1 when they are behind
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = ROOT.parent
sys.path.insert(0, str(ROOT))

from amika_brain import deed_care as d  # noqa: E402
from amika_brain.persona import Segment  # noqa: E402

SETS = ROOT / "tests" / "deed"
OUT = REPO / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "deed_care.json"


def cases() -> list[dict]:
    out = []
    for path in sorted(SETS.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        for case in data.get("cases", []):
            out.append({**case, "file": path.name})
    return out


def vector(case: dict, look_on: bool) -> dict:
    his, hers, context, acted = case["his"], case["hers"], case.get("context", ""), case.get("acted", "")
    segments = [Segment(hers, d.TONE)]
    out, fired = d.check(his, segments, context, acted, look_on)
    return {"id": case["id"], "file": case["file"], "his": his, "hers": hers, "context": context, "acted": acted,
            "look_on": look_on, "wants": d.wants(his), "topic": d.topic(his), "live": d.live(his, context),
            "claims": [d.claims(s) for s in d._SENTENCE.findall(d.normalise(hers))], "invents": d.invents(hers),
            "fired": fired, "out": [[s.text, s.tone] for s in out]}


def render() -> str:
    rows = [vector(c, look) for c in cases() for look in (False, True)]
    return json.dumps({"about": "deed_care.py on every set line (tools/deed_vectors.py); made-up text only.",
                       "vectors": rows}, indent=1, ensure_ascii=False) + "\n"


def main(argv: list[str]) -> int:
    text = render()
    if "--check" in argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print(f"{OUT.name} is behind: run python amika-brain/tools/deed_vectors.py")
            return 1
        print(f"{OUT.name} is current")
        return 0
    OUT.write_text(text, encoding="utf-8")
    print(f"wrote {OUT.relative_to(REPO)} ({text.count('\"id\"')} vectors)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
