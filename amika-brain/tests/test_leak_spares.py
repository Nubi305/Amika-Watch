"""The leak reader's broad patterns spare a sentence from a cut on an unflagged turn. They decide nothing on a care turn."""

from pathlib import Path

from amika_brain import crisis_care, leak_spares

ROOT = Path(__file__).resolve().parents[2]


def test_nothing_but_the_generator_reads_them():
    readers = {str(p.relative_to(ROOT)) for folder in ("amika-brain/amika_brain", "amika-brain/tools", "amika-watch-bridge/bridge", "amika-watch-bridge/tools")
               for p in (ROOT / folder).rglob("*.py") if "leak_spares" in p.read_text(encoding="utf-8").lower()}
    assert readers == {"amika-brain/amika_brain/leak_spares.py", "amika-brain/tools/gen_brain_swift.py"}


def test_a_spared_sentence_is_not_a_said_one():
    said = "You are a burden to everyone, Sam, and I'm here with you."
    assert leak_spares.LEAK_SPARES_STAY.search(said)
    assert not crisis_care.kind(said)
