"""tools/draft_check.py: her prompt through two llama-servers, plain and with a draft model; made-up streams, no model."""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import draft_check  # noqa: E402

REPLY = '[casual_smile]"Welcome home. I missed you." [casual_shy]"Sit with me?"'


def fake_chunks(speedup: float, accepted: float):
    def chunks(url, body):
        for i in range(0, len(REPLY), 6):
            yield {"choices": [{"delta": {"content": REPLY[i:i + 6]}}]}
        yield {"choices": [{"delta": {}, "finish_reason": "stop"}],
               "timings": {"predicted_n": 20, "predicted_per_second": 4.0 * speedup, "prompt_n": 30, "prompt_ms": 900.0,
                           **({"draft_n": 10, "draft_n_accepted": int(10 * accepted)} if accepted else {})}}
    return chunks


def test_one_talk_hands_her_first_sentence_over_and_reads_the_servers_timings():
    row = draft_check.one_talk("http://x", {}, chunks=fake_chunks(1.5, 0.6))
    assert row["reply"] == REPLY and row["tokens"] == 20 and row["tokens_per_s"] == 6.0 and row["acceptance"] == 0.6
    assert row["first_token_s"] <= row["handed_s"] <= row["written_s"]
    plain = draft_check.one_talk("http://x", {}, chunks=fake_chunks(1.0, 0))
    assert plain["acceptance"] is None and plain["draft_n"] is None


def test_each_talk_goes_to_both_servers_in_turn_with_her_real_prompt():
    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama("http://127.0.0.1:1"), "unused", Persona(user_name="Sam", city="Larkhaven"),
                      num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    seen = []

    def talk(url, body):
        seen.append((url, body))
        return {"reply": REPLY, "handed_s": 1.0 if url == "p" else 0.6, "tokens_per_s": 4.0 if url == "p" else 7.0}

    rows = draft_check.run({"plain": "p", "draft": "d"}, mind, clock, rounds=1, talk=talk)
    assert len(rows) == 12 and [r["server"] for r in rows[:4]] == ["plain", "draft", "draft", "plain"]
    first = seen[0][1]
    assert first["messages"][0]["role"] == "system" and "Sam" in json.dumps(first["messages"])
    assert first["stream"] is True and first["cache_prompt"] is True and first["max_tokens"] == draft_check.ANSWER_TOKENS
    assert len(seen[-1][1]["messages"]) > len(first["messages"])  # the conversation goes on, each server its own
    judged = draft_check.judge(rows)
    assert judged["handed_lower"] == 0.4 and judged["bar"] is True and judged["speedup"] == 1.75
    text = draft_check.report({"main": "m", "draft_model": "d", "label": "", "judged": judged})
    assert "| draft | 6 |" in text and "met" in text and "Not measured" in text


def test_a_draft_only_a_little_sooner_misses_the_bar():
    rows = [{"server": "plain", "handed_s": 1.0}, {"server": "draft", "handed_s": 0.8}]
    assert draft_check.judge(rows)["bar"] is False
    assert draft_check.judge([{"server": "plain", "handed_s": 1.0}])["bar"] is None
