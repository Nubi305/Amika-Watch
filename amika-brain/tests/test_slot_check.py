"""tools/slot_check.py: Talk, the Bridge's mail sorting, Talk, its journal, Talk, against the fake Ollama; the Bridge's
bodies go through bridge/ollama_options.py (keep_alive -1, num_ctx 4096 on B-lite)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT.parent / "amika-watch-bridge"))
pytest.importorskip("fastapi")
pytest.importorskip("cryptography")

import slot_check  # noqa: E402


def test_slot_check_reports_each_call_and_sends_the_bridges_bodies(fake_ollama, tmp_path):
    fake_ollama.models.append("gemma3:4b")
    summary, out = tmp_path / "summary.md", tmp_path / "slots.json"
    assert slot_check.main(["--ollama", fake_ollama.url, "--model", "gemma3:4b", "--label", "OLLAMA_NUM_PARALLEL=1",
                            "--summary", str(summary), "--json", str(out)]) == 0
    data = json.loads(out.read_text())
    assert [r["call"] for r in data["rows"]] == ["Talk 1", "mail sorting (Bridge)", "Talk 2", "journal (Bridge)", "Talk 3"]
    assert data["persona_tokens"] == 880 and len(data["reread_after_bridge"]) == 2  # the fake reports no read time
    bridge = [c for c in fake_ollama.chats if c.get("format")]
    assert len(bridge) == 2 and all((c["keep_alive"], c["options"]["num_ctx"]) == (-1, 4096) for c in bridge)
    talks = [c for c in fake_ollama.chats if not c.get("format")]
    assert len(talks) == 3 and all(c["keep_alive"] == -1 and c["options"]["num_ctx"] == 4096 for c in talks)
    from amika_brain.hardware import physical_cores

    threads = physical_cores()
    assert fake_ollama.loads[0]["options"] == {"num_ctx": 4096, **({"num_thread": threads} if threads else {})}
    assert all(c["options"].get("num_thread") == threads for c in fake_ollama.chats)  # her Talks and the Bridge's: one runner
    text = summary.read_text()
    assert "(OLLAMA_NUM_PARALLEL=1)" in text and "| mail sorting (Bridge) | 900 | not measured | not measured |" in text


def test_a_talk_during_mail_sorting_is_timed_without_and_with_talk_first(fake_ollama, tmp_path):
    """The Intel measurement's shape (the fake answers mail sorting before the Talk is sent, so nothing is cancelled
    here; tests/test_talk_first.py in the Bridge covers the cancelling)."""
    fake_ollama.models.append("gemma3:4b")
    summary, out = tmp_path / "summary.md", tmp_path / "slots.json"
    assert slot_check.main(["--ollama", fake_ollama.url, "--model", "gemma3:4b", "--talk-during-sorting",
                            "--summary", str(summary), "--json", str(out)]) == 0
    rows = json.loads(out.read_text())["talk_during_sorting"]
    assert [r["gate"] for r in rows] == [False, True] and all(r["talk_whole_s"] >= 0 and r["sorting_done_s"] >= 2 for r in rows)
    assert all(r["talk_first_word_s"] is not None and r["sorting_cancelled"] == 0 for r in rows)
    assert "| Talk first (bridge/talk_first.py) | her first word (s) |" in summary.read_text()


def test_her_talk_after_a_learn_call_is_timed_with_the_old_and_the_new_body(fake_ollama, tmp_path):
    fake_ollama.models.append("gemma3:4b")
    fake_ollama.facts = lambda body: ["He has a dog called Max."]
    summary, out = tmp_path / "summary.md", tmp_path / "slots.json"
    assert slot_check.main(["--ollama", fake_ollama.url, "--model", "gemma3:4b", "--after-learn",
                            "--summary", str(summary), "--json", str(out)]) == 0
    data = json.loads(out.read_text())["talk_after_learn"]
    assert [r["after"] for r in data["rows"]] == ["a Talk", "learn, old body", "learn, persona first"] * 3
    learns = [c for c in fake_ollama.chats if c.get("format") == "json"]
    assert [m["role"] for m in learns[0]["messages"]] == ["user"] 
    talks = [c for c in fake_ollama.chats if c.get("format") != "json" and (c.get("options") or {}).get("num_predict") != 1]
    stable = learns[1]["messages"][:-1]  # her character and the persona's examples, as at the start of every Talk
    assert stable[0]["role"] == "system" and learns[1]["messages"][-1]["role"] == "user" and talks[-1]["messages"][:len(stable)] == stable
    assert data["facts"]["persona first"] == [["He has a dog called Max."]] * 3
    assert "| 1 | learn, persona first |" in summary.read_text()
