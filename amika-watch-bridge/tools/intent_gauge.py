"""The intent dev gauge in Python (F-intent-1702): the same counts AmikaCore's IntentDevGaugeTests prints.

    python tools/intent_gauge.py VERDICTS.json

VERDICTS.json is what IntentDevGaugeTests writes when INTENT_DEV_GAUGE_VERDICTS names a file: per dev line, whether
Hands.intent and MacNeed.of take it (the rules are Swift; this reads their verdicts). RULE AUTHORS (phone-hands,
phone-turn): DO NOT OPEN AmikaCore/Tests/AmikaCoreTests/Fixtures/intent_dev_gauge.json; read these counts. Counts
and line numbers only, never a line's text.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
FIXTURE = ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "intent_dev_gauge.json"


def labels() -> list[str]:
    return [line["label"] for line in json.loads(FIXTURE.read_text(encoding="utf-8"))["lines"]]


def count(labels: list[str], verdicts: list[dict]) -> dict:
    if len(labels) != len(verdicts):
        raise ValueError("the verdicts are not for the gauge's lines")
    c = {"talk": 0, "talk_by_hands": 0, "talk_by_mac": 0, "talk_taken": 0, "talk_taken_lines": []}
    for fam in ("hands", "mac"):
        c.update({fam: 0, f"{fam}_right": 0, f"{fam}_wrong": 0, f"{fam}_nobody": 0})
    for n, (label, v) in enumerate(zip(labels, verdicts), 1):
        hands, mac = bool(v["hands"]), bool(v["mac"])
        if label == "talk":
            c["talk"] += 1
            c["talk_by_hands"] += hands
            c["talk_by_mac"] += mac
            if hands or mac:
                c["talk_taken"] += 1
                c["talk_taken_lines"].append(n)
        else:
            right, wrong = (hands, mac) if label == "hands" else (mac, hands)
            c[label] += 1
            c[f"{label}_right" if right else f"{label}_wrong" if wrong else f"{label}_nobody"] += 1
    return c


def report(c: dict) -> list[str]:
    return [f"INTENT_DEV_GAUGE talk taken {c['talk_taken']} of {c['talk']} (by Hands.intent {c['talk_by_hands']}, "
            f"by MacNeed.of {c['talk_by_mac']}); lines {','.join(map(str, c['talk_taken_lines']))}",
            *(f"INTENT_DEV_GAUGE {fam} requests {c[fam]}: right family {c[f'{fam}_right']}, wrong family "
              f"{c[f'{fam}_wrong']}, nobody {c[f'{fam}_nobody']}" for fam in ("hands", "mac"))]


def main() -> None:
    verdicts = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    print("\n".join(report(count(labels(), verdicts))))


if __name__ == "__main__":
    main()
