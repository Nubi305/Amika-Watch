"""Tests for ollama_tap.py: it passes Ollama's answers through unchanged and writes down each model call's options
and counts, never the words."""
from __future__ import annotations

import http.client
import json
import sys
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

import ollama_tap  # noqa: E402

LINES = [{"message": {"content": "Hi"}, "done": False},
         {"message": {"content": " there"}, "done": False},
         {"done": True, "done_reason": "stop", "prompt_eval_count": 1200, "prompt_eval_duration": 30_500_000_000,
          "load_duration": 2_000_000_000, "eval_count": 40, "eval_duration": 4_000_000_000, "total_duration": 36_600_000_000}]


class FakeOllama(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):  # noqa: N802
        body = b'{"version": "0.0.0"}'
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_HEAD(self):  # noqa: N802  # as Ollama: HEAD / says it is running, with a length and no body
        self.send_response(200)
        self.send_header("Content-Length", "17")
        self.end_headers()

    def do_POST(self):  # noqa: N802
        self.rfile.read(int(self.headers["Content-Length"]))
        self.send_response(200)
        self.send_header("Content-Type", "application/x-ndjson")
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        for line in LINES:
            data = (json.dumps(line) + "\n").encode()
            self.wfile.write(b"%x\r\n%s\r\n" % (len(data), data))
        self.wfile.write(b"0\r\n\r\n")

    def log_message(self, *args):
        pass


def serve(server):
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://127.0.0.1:{server.server_port}"


def test_answers_pass_through_and_each_call_is_written_down(tmp_path):
    upstream = ThreadingHTTPServer(("127.0.0.1", 0), FakeOllama)
    log = tmp_path / "calls.jsonl"
    tap = ThreadingHTTPServer(("127.0.0.1", 0), ollama_tap.make_handler(serve(upstream), log))
    url = serve(tap)
    try:
        with urllib.request.urlopen(url + "/api/version", timeout=5) as answer:
            assert json.load(answer) == {"version": "0.0.0"}
        secret = "a made-up private sentence"
        asked = {"model": "gemma3:4b", "keep_alive": "30m", "options": {"num_ctx": 4096, "num_predict": 300},
                 "messages": [{"role": "system", "content": "persona " * 100}, {"role": "user", "content": secret}]}
        request = urllib.request.Request(url + "/api/chat", data=json.dumps(asked).encode(),
                                         headers={"Content-Type": "application/json", "User-Agent": "amika-brain-test"})
        with urllib.request.urlopen(request, timeout=5) as answer:
            got = [json.loads(line) for line in answer.read().splitlines()]
        assert got == LINES
    finally:
        tap.shutdown()
        upstream.shutdown()
    text = log.read_text()
    assert secret not in text and "persona" not in text
    [entry] = [json.loads(line) for line in text.splitlines()]
    assert entry["caller"] == "amika-brain-test" and entry["model"] == "gemma3:4b" and entry["num_ctx"] == 4096
    assert entry["keep_alive"] == "30m" and entry["num_thread"] is None and entry["messages"] == 2
    assert (entry["prompt_tokens"], entry["read_s"], entry["load_s"], entry["total_s"]) == (1200, 30.5, 2.0, 36.6)
    assert entry["status"] == 200


def test_the_report_names_different_options_per_caller(tmp_path, capsys):
    log = tmp_path / "calls.jsonl"
    rows = [{"t": "02:00:01", "path": "/api/chat", "caller": "brain", "model": "gemma3:4b", "num_ctx": 4096, "keep_alive": "30m",
             "prompt_tokens": 1200, "read_s": 30.5, "load_s": 2.0, "total_s": 36.6},
            {"t": "02:01:01", "path": "/api/chat", "caller": "bridge", "model": "gemma3:4b", "num_ctx": 2048, "keep_alive": "5m"}]
    log.write_text("".join(json.dumps(r) + "\n" for r in rows))
    assert ollama_tap.main(["report", str(log)]) == 0
    out = capsys.readouterr().out
    assert "read 1200 tokens in 30.5 s, load 2.0 s" in out
    assert "options sent by brain: model=gemma3:4b num_ctx=4096" in out and "did not all send the same" in out
    assert ollama_tap.main(["report", str(tmp_path / "none")]) == 0
    assert ollama_tap.main(["serve", "1", "http://example.com:11435", str(log)]) == 2


def test_the_first_evening_job_runs_ollama_behind_the_tap():
    job = yaml.safe_load((ROOT / ".github/workflows/art-proof.yml").read_text())["jobs"]["first-evening"]
    steps = "\n".join(step.get("run", "") for step in job["steps"])
    assert "OLLAMA_HOST=127.0.0.1:11435 ollama serve" in steps
    assert "ollama_tap.py serve 11434 http://127.0.0.1:11435" in steps
    assert steps.index("ollama_tap.py serve") < steps.index("./setup-mac.sh --yes")
    assert "ollama_tap.py report" in steps


def test_head_passes_through_with_no_body(tmp_path):
    # Run 47029648006: `ollama pull` starts with HEAD /; the tap answered 501 and the pull stopped with
    # "something went wrong". A HEAD answer has no body, so the next request on the same connection must still work.
    upstream = ThreadingHTTPServer(("127.0.0.1", 0), FakeOllama)
    tap = ThreadingHTTPServer(("127.0.0.1", 0), ollama_tap.make_handler(serve(upstream), tmp_path / "calls.jsonl"))
    serve(tap)
    connection = http.client.HTTPConnection("127.0.0.1", tap.server_port, timeout=10)
    connection.request("HEAD", "/")
    head = connection.getresponse()
    assert head.status == 200 and head.read() == b""
    connection.request("GET", "/api/version")
    again = connection.getresponse()
    assert again.status == 200 and json.loads(again.read()) == {"version": "0.0.0"}
    connection.close()
    assert not (tmp_path / "calls.jsonl").exists()


def test_the_brain_tier_line_runs_where_amika_brain_can_be_imported():
    # Run 47033987450: the tier line ran from the repository root and said "No module named 'amika_brain'".
    import re
    import subprocess
    text = (ROOT / ".github/workflows/art-proof.yml").read_text()
    line = next(l for l in text.splitlines() if "EVENING brain tier" in l)
    assert line.strip().startswith("(cd amika-brain && .venv/bin/python -c ")
    code = re.search(r'-c "(.*)"\) \|\| true$', line.strip()).group(1)
    out = subprocess.run([sys.executable, "-c", code], cwd=ROOT / "amika-brain", capture_output=True, text=True, timeout=60)
    assert out.returncode == 0, out.stderr[-500:]
    told = json.loads(out.stdout.split("EVENING brain tier ", 1)[1])
    assert {"tier", "route", "num_ctx", "num_thread", "keep_alive", "learn"} <= told.keys()


def test_the_first_evening_logs_ollamas_prompt_cache_and_memory():
    # mac-brain, after run 47033987450: whether a Talk re-read her persona because the prompt cache was dropped or
    # llama-server restarted shows only with OLLAMA_DEBUG=1, next to llama-server's resident memory.
    text = (ROOT / ".github/workflows/art-proof.yml").read_text()
    assert "OLLAMA_DEBUG=1 OLLAMA_HOST=127.0.0.1:11435 ollama serve" in text
    assert "ollama-rss.log" in text and "prompt cache restore|prompt_save|cache state|selected slot|starting llama-server" in text
