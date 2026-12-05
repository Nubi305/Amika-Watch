"""The iPhone's hands (AmikaCore Hands*.swift) are held to bridge/reminders.py and bridge/calendar_context.py by
vectors in AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json, written by tools/gen_hands_vectors.py. A change
to the Python that leaves the vectors behind fails here, so the Swift port can't drift unseen (docs/briefs/phone-hands.md)."""
import importlib.util
from pathlib import Path


def _tool():
    path = Path(__file__).resolve().parent.parent / "tools" / "gen_hands_vectors.py"
    spec = importlib.util.spec_from_file_location("gen_hands_vectors", path)
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    return tool


def test_the_iphones_hands_vectors_are_current():
    tool = _tool()
    assert tool.OUT.exists(), f"{tool.OUT} is missing: run python tools/gen_hands_vectors.py"
    assert tool.OUT.read_text(encoding="utf-8") == tool.render(), \
        "bridge/reminders.py or calendar_context.py changed: run python tools/gen_hands_vectors.py"
