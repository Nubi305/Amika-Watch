"""fable-review-core, blind round 56 (runner s: runner b, and with AMIKA_56_CHUNK > 0 the mind streams its answer that many characters at a time; runner b: earlier turns also get speech_done, so brain.py files them as BrainSession.turn does): each case one whole turn through brain.py (by the socket the Bridge uses), a
scripted mind, her memory empty, after the case's earlier turns in the same session. Copy into
<worktree>/amika-brain/tests/ as test_mine_56.py and run
  AMIKA_56_DIR=<dir with cases.json> AMIKA_56_OUT=py-<sha>.jsonl python3 -m pytest -q -p no:cacheprovider tests/test_mine_56.py
One line per case: words, tones, the rules' counts (for the case's own turn: the counts before it are taken off)."""
import json, os, pathlib
from datetime import datetime
import pytest
from test_brain_protocol import StubMind, start  # noqa: F401  (start is a fixture)

DIR = pathlib.Path(os.environ.get("AMIKA_56_DIR", "."))
CASES = json.loads((DIR / "cases.json").read_text()) if (DIR / "cases.json").exists() else []
RULES = ("deed", "honesty", "crisis", "recall", "story", "canon", "day", "name")


class Mind(StubMind):
    def __init__(self, answer):
        super().__init__(answer)
        self.clock = lambda: datetime(2026, 12, 3, 18, 0)

    def can_see(self) -> bool:
        return True

    def reply(self, history, text, context, stop, **_extra) -> str:
        return super().reply(history, text, context, stop)


CHUNK = int(os.environ.get("AMIKA_56_CHUNK", "0"))


class StreamedMind(Mind):
    """As test_deed_care.StreamMind: the same answer, CHUNK characters at a time."""

    def stream(self, history, text, context, stop, **_extra):
        whole = self.reply(history, text, context, stop)
        for i in range(0, len(whole), CHUNK):
            yield whole[i:i + CHUNK]


@pytest.mark.parametrize("case", CASES, ids=lambda c: c["id"])
def test_turn(start, clients, case):
    mind = (StreamedMind if CHUNK else Mind)(case["reply"])
    brain, url, store = start(mind)
    store.clock = lambda: 1796320800.0  # 2026-12-03 18:00 UTC, as the mind's clock (run with TZ=UTC)
    client = clients(url)
    for h in case["held"]:  # what he told her on another day: learned by her store's own rules, no model
        store.learn_from(h, at=1796320800.0 - 172800)
    facts = len(store.facts())
    for n, b in enumerate(case["before"]):
        mind.answer = b["reply"]
        client.events.clear(); client.ended.clear()
        client.sio.emit("message", {"text": b["his"], "turn_id": f"b{n}", "context": case["context"], "channel": "voice", "voice": True})
        assert client.ended.wait(600)
        client.sio.call("protect", {}, timeout=5)  # he heard it: the turn is hers to keep (brain.py drops it otherwise)
        client.sio.call("speech_done", {"turn_id": f"b{n}"}, timeout=5)  # and it was spoken to its end: only then does brain.py file and learn from it
    base = {k: getattr(brain, k + "_fired") for k in RULES}
    mind.answer = case["reply"]
    client.events.clear(); client.ended.clear()
    if case["proactive"]:
        assert client.sio.call("inject", {"text": case["his"], "turn_id": "n1", "context": case["context"]}, timeout=5)["ok"]
    else:
        client.sio.emit("message", {"text": case["his"], "turn_id": "t1", "context": case["context"], "channel": "voice",
                                    "voice": True, **({"image": "aGk="} if case["image"] else {})})
    assert client.ended.wait(600)
    words, tones, error = [], [], ""
    for name, data in list(client.events):
        if name == "surface_done":
            words.append(data["reply"]); tones.append(data.get("tone", ""))
        elif name == "deep_done":
            for s in data["segments"]:
                words.append(s["text"]); tones.append(s["tone"])
        elif name == "error":
            error = data.get("message", "error")
    fired = {k: getattr(brain, k + "_fired") - base[k] for k in RULES}
    with open(DIR / os.environ["AMIKA_56_OUT"], "a") as f:
        f.write(json.dumps({"id": case["id"], "words": words, "tones": tones, "fired": fired, "facts": facts, "error": error}, ensure_ascii=False) + "\n")
