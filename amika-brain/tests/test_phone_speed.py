"""tools/phone_speed.py, tools/template_check.py and tools/llama_release.py: made-up servers and archives, no model."""
from __future__ import annotations

import io
import json
import sys
import zipfile
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import llama_release  # noqa: E402
import phone_speed  # noqa: E402
import template_check  # noqa: E402


def test_her_prompt_is_her_persona_examples_a_conversation_and_his_newest_words():
    messages = phone_speed.her_messages(rounds=1)
    assert messages[0]["role"] == "system" and "Amika" in messages[0]["content"]
    assert messages[-1]["role"] == "user" and "[He says:]" in messages[-1]["content"]
    roles = [m["role"] for m in messages[1:]]
    assert all(a != b for a, b in zip(roles, roles[1:]))  # user and assistant alternate (Gemma's template insists)


def test_each_turn_is_the_same_prefix_and_a_different_new_part():
    prefix, parts = phone_speed.windows(list(range(3000)), 2219, 250, 4)
    assert prefix == list(range(2219)) and len(parts) == 4 and all(len(p) == 250 for p in parts)
    assert len({p[0] for p in parts}) == 4 and parts[-1][-1] == 2999
    with pytest.raises(SystemExit):
        phone_speed.windows(list(range(2400)), 2219, 250, 4)


def test_turns_restore_the_saved_prefix_and_count_the_restore_in_the_first_token():
    calls = []

    def turn(url, prompt, decode):
        calls.append(("turn", len(prompt), decode))
        return {"first_token_s": 1.0, "read_tokens": 250 if len(prompt) > 10 else 10, "decode_per_s": 9.0, "read_per_s": 50.0}

    def slots(url, action, name):
        calls.append((action, name))
        return 0.2

    result = phone_speed.run_turns("http://x", list(range(10)), [[1] * 250, [2] * 250], 32, turn=turn, slots=slots)
    assert calls == [("turn", 10, 1), ("save", "prefix.bin"), ("restore", "prefix.bin"), ("turn", 260, 32),
                     ("restore", "prefix.bin"), ("turn", 260, 32)]
    assert [t["turn_first_token_s"] for t in result["turns"]] == [1.2, 1.2]
    summary = phone_speed.summarize({**result, "new": 250})
    assert summary["first_token_s"] == 1.2 and summary["prefix_read_again"] == []
    assert summary["proxy_first_token_s"] == [0.71, 0.76] and summary["proxy_decode_per_s"] == [14.3, 15.3]


def test_a_turn_that_read_more_than_the_new_part_is_named():
    turns = [{"turn": 1, "turn_first_token_s": 3.0, "read_tokens": 2469, "decode_per_s": 5.0}]
    assert phone_speed.summarize({"turns": turns, "new": 250})["prefix_read_again"] == [1]


def test_one_turn_takes_the_first_streamed_token_and_the_servers_own_timings():
    def chunks(url, body):
        assert body["n_predict"] == 32 and body["cache_prompt"] and body["ignore_eos"]
        yield {"content": "Hi", "stop": False}
        yield {"content": "", "stop": True, "timings": {"prompt_n": 250, "prompt_ms": 4000.0, "prompt_per_second": 62.5,
                                                         "predicted_n": 32, "predicted_per_second": 11.0, "cache_n": 2219}}
    row = phone_speed.one_turn("http://x", [1, 2], 32, chunks=chunks)
    assert row["read_tokens"] == 250 and row["decode_per_s"] == 11.0 and row["cached"] == 2219 and row["first_token_s"] >= 0


def test_buffers_and_bench_rows_are_read_from_llama_cpps_own_words():
    log = ("load_tensors:   CPU_Mapped model buffer size =  2368.31 MiB\n"
           "llama_kv_cache:        CPU KV buffer size =   544.00 MiB\nllama_kv_cache:        CPU KV buffer size =    32.00 MiB\n"
           "llama_context:        CPU compute buffer size =   517.12 MiB\n")
    assert phone_speed.buffers(log) == {"model buffer (CPU_Mapped)": 2368.3, "KV buffer (CPU)": 576.0,
                                        "compute buffer (CPU)": 517.1}
    rows = [{"n_prompt": 250, "n_gen": 0, "n_depth": 2219, "avg_ts": 41.2, "stddev_ts": 0.5, "n_threads": 2, "build_commit": "a105b19"},
            {"n_prompt": 0, "n_gen": 32, "n_depth": 2219, "avg_ts": 8.1, "stddev_ts": 0.1, "n_threads": 2, "build_commit": "a105b19"}]
    assert phone_speed.bench_numbers(rows) == {"pp250@d2219": {"per_s": 41.2, "sd": 0.5, "threads": 2, "build": "a105b19"},
                                               "tg32@d2219": {"per_s": 8.1, "sd": 0.1, "threads": 2, "build": "a105b19"}}


def _result(label, first, decode):
    return {"label": label, "size_bytes": 2.5e9, "rss_mb": 3000, "buffers": {}, "bench": {},
            "summary": {"first_token_s": first, "decode_per_s": decode, "proxy_first_token_s": [1, 2],
                        "proxy_decode_per_s": [3, 4], "prefix_read_again": []}}


def test_a_challenger_is_faster_only_with_a_first_token_or_decode_at_least_25_percent_better():
    base = _result("gemma3", 4.0, 10.0)
    assert phone_speed.compare(base, _result("a", 3.0, 10.0))["speed_bar"] is True   # first token 25% lower
    assert phone_speed.compare(base, _result("b", 3.9, 12.5))["speed_bar"] is True   # decode 25% faster
    assert phone_speed.compare(base, _result("c", 3.2, 12.0))["speed_bar"] is False  # 20% and 20%
    assert "| gemma3 | 2.50 |" in phone_speed.table([base])


def test_the_template_check_tells_the_two_prompts_apart_by_ollamas_own_replies():
    sent = []

    def send(url, path, body):
        sent.append(path)
        if path == "/apply-template":
            return {"prompt": "<bos><start_of_turn>user\nhi<end_of_turn>\n<start_of_turn>model\n"}
        if path == "/tokenize":
            return {"tokens": list(range(12))}
        if path == "/api/show":
            return {"capabilities": ["completion"]}
        if path == "/api/chat":
            return {"message": {"content": "Hello."}, "prompt_eval_count": 14}
        if path == "/api/generate" and body.get("raw"):
            assert not body["prompt"].startswith("<bos>")
            return {"response": "Hi there.", "prompt_eval_count": 12}
        if path == "/completion":
            return {"content": "Hi there."}
        return {}

    out = template_check.check("http://o", "m", "http://l", [{"role": "user", "content": "hi"}], send=send)
    assert out["same_prompt"] is False and out["same_engine_reply"] is True
    assert out["ollama_chat_tokens"] == 14 and out["file_template_tokens"] == 12
    assert sent.count("/api/generate") == 4  # three unloads and the raw call: no cache reused between the ways
    assert "| m | 12 | 14 | 12 | NO | yes |" == template_check.row(out)


def test_the_release_is_the_pinned_tags_asset_for_this_platform_with_its_binaries(tmp_path, capsys):
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w") as z:
        for name in ("build/bin/llama-server", "build/bin/llama-bench", "build/bin/llama-completion", "build/bin/libllama.dylib"):
            z.writestr(name, "#!/bin/sh\n")
    release = {"tag_name": "b13004", "assets": [
        {"name": "llama-b13004-bin-macos-x64.zip", "browser_download_url": "https://x/x64.zip"},
        {"name": "llama-b13004-bin-macos-arm64.zip", "browser_download_url": "https://x/arm64.zip"}]}
    fetched = []

    def fetch(url, token=""):
        fetched.append(url)
        return json.dumps(release).encode() if "api.github.com" in url else archive.getvalue()

    assert llama_release.main(["--tag", "b13004", "--platform", "macos-arm64", "--dir", str(tmp_path / "l")], fetch=fetch) == 0
    assert fetched == [llama_release.API + "b13004", "https://x/arm64.zip"]
    env = dict(line.split("=", 1) for line in capsys.readouterr().out.splitlines())
    assert env["LLAMA_SERVER"].endswith("build/bin/llama-server") and env["LLAMA_COMPLETION"].endswith("llama-completion")
    with pytest.raises(SystemExit):
        llama_release.main(["--tag", "latest; id", "--platform", "macos-arm64", "--dir", str(tmp_path / "m")], fetch=fetch)
    with pytest.raises(SystemExit, match="no ubuntu-x64 build"):
        llama_release.main(["--tag", "b13004", "--platform", "ubuntu-x64", "--dir", str(tmp_path / "n")], fetch=fetch)
