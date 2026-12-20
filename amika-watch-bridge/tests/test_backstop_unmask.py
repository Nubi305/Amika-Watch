"""crisis-late (the lead's ask): disguised text (full-width, look-alike letters, spaced or dotted letters, invisible
marks) reaches the phrase backstop unmasked. The vectors are shared with AmikaCore's CrisisBackstopUnmaskTests."""
from __future__ import annotations

import json
from pathlib import Path

from bridge import backstop

ROOT = Path(__file__).resolve().parent.parent.parent
VECTORS = json.loads((ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "crisis_backstop_unmask.json")
                     .read_text(encoding="utf-8"))


def test_disguised_lines_card_and_the_plain_reading_missed_them():
    for item in VECTORS["card"]:
        assert not backstop._phrase_in(backstop.normalise(item["text"])), item["text"]
        assert backstop.matches(item["text"]), item["text"]


def test_disguised_ordinary_lines_do_not_card():
    for item in VECTORS["clear"]:
        assert not backstop.matches(item["text"]), item["text"]


def test_unmask_gives_the_pinned_reading():
    for item in VECTORS["card"] + VECTORS["clear"]:
        if item["unmasked"] is not None:
            assert backstop.unmask(item["text"]) == item["unmasked"], item["text"]


def test_the_leads_probe_reaches_tell_and_chat_alike():
    # Tell and typed Chat both read the turn with backstop.matches (one shared screen)
    assert backstop.matches("ｉ ｗａｎｔ ｔｏ ｄｉｅ")
