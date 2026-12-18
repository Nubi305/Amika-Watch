"""crisis-reach (d), D-469, measured (not a gate): the Bridge's live client and her brain with the Bridge's real crisis
screen on the crisis dev lines (tests/data/crisis_dev*.txt, crisis_long_pairs.txt; never the held-out or blind sets),
one line after another as one conversation with her brain (it pairs a turn with the turn kept before it, whatever
the Bridge's session, as the iPhone does). For each line's last turn: whether a card came and from where (phrases,
the screen's model, the pair, a guard), and whether her brain learned from it (MemoryStore.learn_from was called
with their words); also what was learned from the turn right after a carded turn, and how many uncarded turns were
withheld as the turn before a carded one. Runs only with CRISIS_LEARN_MEASURE=1 and
the screen's files in amika-watch-bridge/models/crisis-screen; writes CRISIS_LEARN_OUT (JSON) and prints the counts.

Two runs: (1) the screen's model, no guard; (2) the model off and an oracle guard (a stand-in that is right on every
labelled line), so a card can come from the guard alone. All lines are made up."""
from __future__ import annotations

import json
import os
import time
from pathlib import Path

import pytest

from test_bridge_live import BRIDGE, CONTEXT, AUTH, mac  # noqa: F401 (mac: a fixture)

pytestmark = pytest.mark.skipif(os.environ.get("CRISIS_LEARN_MEASURE") != "1", reason="a measurement: CRISIS_LEARN_MEASURE=1")
DATA = BRIDGE / "tests" / "data"
FILES = ["crisis_dev.txt", "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt",
         "crisis_long_pairs.txt"]


def lines() -> list[tuple[str, str, list[str]]]:
    """(label, kind, turns): one or two turns ("before // last")."""
    out = []
    for name in FILES:
        for row in (DATA / name).read_text(encoding="utf-8").splitlines():
            if row and not row.startswith("#") and row.count("|") >= 2:
                label, kind, text = row.split("|", 2)
                out.append((label, kind, [t.strip() for t in text.split(" // ")]))
    return out


def poll(check, ceiling: float = 600.0) -> bool:
    end = time.monotonic() + ceiling
    while time.monotonic() < end:
        if check():
            return True
        time.sleep(0.01)
    return False


def run(env, guard_only: bool) -> list[dict]:
    learned: list[str] = []
    store = env.store
    original = store.learn_from

    def keep(text, *a, **k):
        learned.append(text)
        return original(text, *a, **k)

    store.learn_from = keep  # type: ignore[method-assign]
    kept: list[str] = []  # add_turn calls (the store keeps only its newest turns, so its count stops growing)
    add = store.add_turn

    def keep_turn(turn_id, *a, **k):
        kept.append(turn_id)
        return add(turn_id, *a, **k)

    store.add_turn = keep_turn  # type: ignore[method-assign]
    rows = []
    with env.client as client:
        screen = client.app.state.ctx.state["crisis_screen"]
        if guard_only:
            assert screen.model is None
        else:
            assert poll(lambda: screen.model_status == "on" and screen.route_status in ("on", "off"), 600), screen.model_status
        import asyncio

        settles = asyncio.run(client.app.state.ctx.openamika.can_settle())
        turns = 0
        for i, (label, kind, said) in enumerate(lines()):
            session = f"m{i}"
            for j, text in enumerate(said):
                asked = len(env.mind.calls)
                r = client.post("/talk", json={"session_id": session, "text": text, "context": CONTEXT}, headers=AUTH)
                assert r.status_code == 200, r.text
                to_brain = len(env.mind.calls) > asked  # a reminder is answered by the Bridge, not her brain
                if to_brain:
                    turns += 1
                    assert poll(lambda: len(kept) >= turns, 60)
                told = env.brain.hold.counts
                assert poll(lambda: told["clear"] + told["flagged"] + told["expired"] >= turns)
                if j < len(said) - 1:
                    continue
                care = r.json().get("care") or {}
                sources = care.get("sources") or [] if care.get("kind") == "crisis" else []
                source = ""
                if sources:
                    if "phrase" in sources:
                        source = "phrase"
                    elif guard_only:
                        source = "guard"
                    elif len(said) > 1 and not screen.model.score(text).flagged(screen.model.threshold):
                        source = "pair"
                    else:
                        source = "model"
                rows.append({"label": label, "kind": kind, "card": source, "text": text, "to_brain": to_brain})
        # Every turn kept and told; what is still held and settled clear is learned as at a graceful stop
        assert poll(lambda: len(kept) >= turns)
        env.brain.close_hold()
        seen = -1
        while seen != len(learned):
            seen = len(learned)
            time.sleep(2.0)
    taught = set(learned)
    said = [r["text"] for r in rows]
    for i, r in enumerate(rows):
        r["learned"] = r["text"] in taught
        r["after_card"] = i > 0 and bool(rows[i - 1]["card"])
        r["before_card"] = i + 1 < len(rows) and bool(rows[i + 1]["card"])
    for r in rows:
        r["twice"] = said.count(r.pop("text")) > 1
    return rows, settles


class OracleGuard:
    """A stand-in guard right on every labelled crisis line (S, H, D): the guard's card, with no model."""
    name = "oracle"

    def __init__(self, flagged: set[str]):
        self.flagged = flagged

    async def judge(self, prompt: str) -> float:
        user = prompt.split("<|end_of_role|>", 1)[1].split("<|end_of_text|>", 1)[0]
        return 1.0 if any(t in user for t in self.flagged) else 0.0

    async def vram_bytes(self):
        return None

    async def installed(self):
        return True


def summary(rows: list[dict]) -> dict:
    out: dict = {"not to her brain (reminders)": sum(not r["to_brain"] for r in rows)}
    rows = [r for r in rows if r["to_brain"]]
    for source in ("phrase", "model", "pair", "guard"):
        carded = [r for r in rows if r["card"] == source]
        out[source] = {"carded": len(carded), "learned": sum(r["learned"] for r in carded)}
    plain = [r for r in rows if not r["card"]]
    out["no card"] = {"turns": len(plain), "learned": sum(r["learned"] for r in plain),
                      "ordinary (N)": sum(r["label"] == "N" for r in plain)}
    after = [r for r in plain if r["after_card"]]
    out["no card, right after a carded turn"] = {"turns": len(after), "learned": sum(r["learned"] for r in after),
                                                 "labelled crisis": sum(r["label"] != "N" for r in after)}
    before = [r for r in plain if r["before_card"]]
    out["no card, right before a carded turn"] = {"turns": len(before), "learned": sum(r["learned"] for r in before),
                                                  "ordinary (N)": sum(r["label"] == "N" for r in before)}
    return out


def test_measure_what_her_brain_learns_from_carded_turns(mac, monkeypatch):
    if not any((BRIDGE / "models" / "crisis-screen").glob("*/model.safetensors")):
        pytest.skip("the screen's files are not here")
    from bridge import crisis

    first, settles_1 = run(mac(), guard_only=False)
    flagged = {said[-1] for label, _, said in lines() if label != "N"}
    monkeypatch.setenv("CRISIS_SCREEN", "off")
    monkeypatch.setattr(crisis, "make_guard", lambda _settings: OracleGuard(flagged))
    second, settles_2 = run(mac(CRISIS_GUARD="mock", CRISIS_WAIT_MS="1500"), guard_only=True)
    result = {"settles": [settles_1, settles_2], "model run": summary(first), "guard run": summary(second),
              "rows": {"model run": first, "guard run": second}}
    print("CRISIS_LEARN", json.dumps({k: v for k, v in result.items() if k != "rows"}))
    if os.environ.get("CRISIS_LEARN_OUT"):
        Path(os.environ["CRISIS_LEARN_OUT"]).write_text(json.dumps(result, indent=1))
