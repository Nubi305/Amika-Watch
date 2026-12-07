"""fable-review-core, true-word round 2i (stream): the event names of each turn, to see which turns are held until whole. Each case one whole turn through brain.py (`_run`, by the socket the Bridge
uses), a scripted mind, her memory empty. Copy into <worktree>/amika-brain/tests/ as test_mine_2g.py and run
  AMIKA_2G_DIR=<out dir> AMIKA_2G_OUT=py-<sha>.jsonl python3 -m pytest -q -p no:cacheprovider tests/test_mine_2g.py
One line per case: words, tones, the rules' counts."""
import json, os, pathlib
from datetime import datetime
import pytest
from test_brain_protocol import StubMind, start  # noqa: F401  (start is a fixture)

DIR = pathlib.Path(os.environ.get("AMIKA_2G_DIR", "."))
CASES = json.loads((DIR / "cases.json").read_text()) if (DIR / "cases.json").exists() else []


class Mind(StubMind):
    def __init__(self, answer):
        super().__init__(answer)
        self.clock = lambda: datetime(2026, 12, 3, 18, 0)

    def can_see(self) -> bool:
        return True

    def reply(self, history, text, context, stop, **_extra) -> str:
        return super().reply(history, text, context, stop)


@pytest.mark.parametrize("case", CASES, ids=lambda c: c["id"])
def test_turn(start, clients, case):
    brain, url, _store = start(Mind(case["reply"]))
    client = clients(url)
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
    fired = {k: getattr(brain, k + "_fired") for k in ("deed", "honesty", "crisis", "recall", "story", "canon", "day", "name")}
    with open(DIR / os.environ["AMIKA_2G_OUT"], "a") as f:
        f.write(json.dumps({"id": case["id"], "events": [n for n, _ in list(client.events)], "first": next((d.get("mode", "") for n, d in list(client.events) if n == "surface_done"), None), "words": words, "fired": fired}, ensure_ascii=False) + "\n")
