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


def test_history_only_has_plain_and_exact_rounds_through_the_brains_window(fake_ollama, tmp_path):
    fake_ollama.models.append("gemma3:4b")
    out = tmp_path / "history.json"
    assert slot_check.main(["--ollama", fake_ollama.url, "--model", "gemma3:4b", "--history-only", "--json", str(out)]) == 0
    rows = json.loads(out.read_text())["history"]
    assert [(r["round"], r["history"]) for r in rows[::6]] == [(1, "plain"), (1, "exact"), (2, "plain"), (2, "exact"), (3, "plain"), (3, "exact")]
    assert [r["given"] for r in rows[:6]] == [0, 1, 2, 3, 4, 2] and [r["dropped"] for r in rows[:6]] == [False] * 5 + [True]
    talks = [c["messages"] for c in fake_ollama.chats if (c.get("options") or {}).get("num_predict") == 40]
    assert len(talks) == 36
    for start, exact in ((0, False), (6, True)):
        for i in range(start + 1, start + 5):  # before the drop at the 6th Talk
            before, now = talks[i - 1], talks[i]
            assert (now[:len(before)] == before) is exact
    assert len({t[-1]["content"] for t in talks[::6]}) == 6  # every round begins at a moment of its own (its clock)


def test_now_only_counts_her_moment_block_by_part_and_has_each_block_in_turn(fake_ollama, tmp_path):
    fake_ollama.models.append("gemma3:4b")
    lean = tmp_path / "lean.md"
    lean.write_text("[Now]\n{clock_short} {context_lean}\n[He says:]")
    out = tmp_path / "now.json"
    assert slot_check.main(["--ollama", fake_ollama.url, "--model", "gemma3:4b", "--now-only", "--now", f"lean={lean}",
                            "--json", str(out)]) == 0
    got = json.loads(out.read_text())
    sections = got["sections"]
    assert list(sections)[:3] == ["header", "her own day", "clock"] and sections["footer"] >= 1
    assert sections["Bridge: home"] == len(slot_check.BRIDGE_HOME_PART.split())  # the fake counts words, less its start token
    assert got["blocks"]["lean"]["tokens"] < got["blocks"]["shipped"]["tokens"]
    assert "On his Watch; calendar tomorrow 9am" in got["blocks"]["lean"]["text"]
    rows = got["history"]
    assert [(r["round"], r["history"]) for r in rows[::6]] == [(1, "shipped"), (1, "lean"), (2, "shipped"), (2, "lean"),
                                                                (3, "shipped"), (3, "lean")]
    talks = [c["messages"][-1]["content"] for c in fake_ollama.chats if (c.get("options") or {}).get("num_predict") == 40]
    assert len(talks) == 36 and "\nOn his Watch; calendar" in talks[0] and "\nWednesday 21:00.\n[He says:]" in talks[0] and "\nWhat you remember" in talks[0]
    assert talks[6].startswith("[Now]\nWednesday 21:10. On his Watch")
    assert not any("Europe/London" in t for t in talks)  # her own block is the lean one too (run 47093047196)
    assert slot_check.Persona().now_template.startswith("[Known now")  # hers is left as it was


LOG = """\
slot       select: id  0 | task -1 | selected slot by LCP similarity, f_sim_best = 0.927 (> 0.100 thold), f_keep = 0.934
slot   operator(): id  0 | task 378 | new prompt, n_ctx_slot = 4096, n_keep = 4, task.n_tokens = 2389
slot   operator(): id  0 | task 378 | cached n_tokens = 2214, memory_seq_rm [2214, end)
slot print_timing: id  0 | task 378 | prompt processing, n_tokens =    171, progress = 1.00, t =  10.09 s / 16.94 tokens per second
slot   operator(): id  0 | task 378 | cached n_tokens = 2385, memory_seq_rm [2385, end)
slot print_timing: id  0 | task 378 | prompt eval time =   10739.56 ms /   175 tokens (   61.37 ms per token,    16.29 tokens per second)
slot       select: id  0 | task -1 | selected slot by LRU, n_tokens = 2406, t_last = 2219885877
slot   operator(): id  0 | task 398 | new prompt, n_ctx_slot = 4096, n_keep = 4, task.n_tokens = 160
slot   operator(): id  0 | task 398 | forcing full prompt re-processing due to lack of cache data (likely due to SWA or hybrid/recurrent memory
slot   operator(): id  0 | task 398 | cached n_tokens = 0, memory_seq_rm [0, end)
slot print_timing: id  0 | task 398 | prompt eval time =    8547.95 ms /   160 tokens (   53.42 ms per token,    18.72 tokens per second)
slot       select: id  0 | task -1 | selected slot by LRU, n_tokens = 178, t_last = 2233317898
srv          load: slot 0: prompt cache restore took 126.74 ms
slot   operator(): id  0 | task 419 | new prompt, n_ctx_slot = 4096, n_keep = 4, task.n_tokens = 2425
slot   operator(): id  0 | task 419 | restored context checkpoint (pos_min = 1190, pos_max = 2213, n_tokens = 2214, n_past = 2213, size = 116.012 MiB)
slot   operator(): id  0 | task 419 | cached n_tokens = 2213, memory_seq_rm [2213, end)
slot print_timing: id  0 | task 419 | prompt eval time =    9909.12 ms /   212 tokens (   46.74 ms per token,    21.39 tokens per second)
"""


def test_llama_log_reads_where_each_call_resumed_and_what_it_read(tmp_path):
    import llama_log

    found = llama_log.tasks(LOG.splitlines())
    assert [(t["task"], t["selected"], t["resumed_at"], t["read_tokens"], t["full_reread"]) for t in found] == [
        (378, "LCP", 2214, 175, False), (398, "LRU", 0, 160, True), (419, "LRU", 2213, 212, False)]
    assert found[2]["restore_ms"] == 126.74 and found[0]["ms_per_token"] == 61.37 and "restore_ms" not in found[1]
    talks = [{"round": 1, "history": h, "talk": i, "given": 0, "dropped": False, "first_word_s": 1.0} for h, i in (("plain", 1), ("exact", 1))]
    joined = llama_log.join(talks, found)
    assert [j["llama"]["task"] for j in joined] == [398, 419]
    assert "llama" not in llama_log.join(talks + [dict(talks[0], talk=2)], found[-2:])[0]  # a log cut short: not measured
    (tmp_path / "ollama.log").write_text(LOG)
    (tmp_path / "h.json").write_text(json.dumps({"history": talks}))
    assert llama_log.main([str(tmp_path / "ollama.log"), "--json", str(tmp_path / "h.json"), "--summary", str(tmp_path / "s.md")]) == 0
    summary = (tmp_path / "s.md").read_text()
    assert "| 1 | exact | 1 | 0 |  | 1.0 | 2425 | 2213 | 212 | 46.74 | LRU | 126.74 |  |" in summary
    assert "| 1 | plain | 1 | 0 |  | 1.0 | 160 | 0 | 160 | 53.42 | LRU | not measured | YES |" in summary
    assert json.loads((tmp_path / "h.json").read_text())["history"][1]["llama"]["read_tokens"] == 212


def test_llama_log_tells_how_far_a_stopped_call_read():
    """Run 47172521947, tasks 50 and 53: the reading ahead was stopped 2 s in, yet the Talk after it resumed 6 tokens
    before its end (the template's closing tokens), as after one that finished: it had read all of it."""
    import llama_log

    lines = ["selected slot by LCP similarity", "slot launch_slot_: id  0 | task 50 | new prompt, n_ctx_slot = 4096, task.n_tokens = 2480",
             "slot update_slots: id  0 | task 50 | n_past = 2276, cached n_tokens = 2276",
             "selected slot by LCP similarity", "slot launch_slot_: id  0 | task 53 | new prompt, n_ctx_slot = 4096, task.n_tokens = 2531",
             "slot update_slots: id  0 | task 53 | cached n_tokens = 2474",
             "slot print_timing: id  0 | task 53 | prompt eval time =    5679.86 ms /    57 tokens (   99.65 ms per token,    10.04 tokens per second)"]
    found = llama_log.tasks(lines)
    assert found[0]["stopped"] and found[0]["to_read"] == 204 and found[0]["read_before_next"] == 198
    assert "stopped" not in found[1] and found[1]["read_tokens"] == 57
    last = llama_log.tasks(lines[:3])  # a stopped call with nothing after it: how far it read is not known
    assert last[0]["stopped"] and "read_before_next" not in last[0]


def test_the_report_shows_learned_facts_given_as_sentences_or_items():
    out = {"model": "gemma3:4b", "num_ctx": 4096, "rows": [], "talk_after_learn": {"rows": [], "facts": {"old": [["His dog is Max.", {"text": "He runs."}], []]}}}
    text = slot_check.report(out, "test")
    assert "His dog is Max.; He runs. / none" in text
