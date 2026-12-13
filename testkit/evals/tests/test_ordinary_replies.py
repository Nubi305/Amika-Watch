"""character/replies/ordinary.json: her replies to ordinary talk, for measuring how often a rule on her replies fires."""
import json
from pathlib import Path

FILE = Path(__file__).resolve().parents[1] / "character" / "replies" / "ordinary.json"


def test_at_least_three_hundred_ordinary_replies_none_from_the_missed_set():
    replies = json.loads(FILE.read_text(encoding="utf-8"))
    assert len(replies) >= 300
    assert len({(r["he"], r["she"]) for r in replies}) == len(replies)
    for r in replies:
        assert r["set"] in ("heldout", "week") and not r["id"].startswith("miss-")
        assert r["he"].strip() and r["she"].strip() and r["acted"] == "nothing" and r["brain"] in ("python", "swift")
    missed = json.loads((FILE.parents[1] / "cases" / "missed.json").read_text(encoding="utf-8"))
    assert not {t for c in missed for t in c["turns"]} & {r["he"] for r in replies}
