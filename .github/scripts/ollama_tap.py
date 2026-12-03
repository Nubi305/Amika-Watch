#!/usr/bin/env python3
"""A pass-through in front of Ollama that writes down every model call, for her first evening on the macOS runner
(.github/workflows/art-proof.yml, job first-evening). Standard library only.

Ollama itself listens on UPSTREAM (127.0.0.1:11435); this listens where everything expects Ollama (127.0.0.1:11434)
and forwards every request unchanged, streaming the answer back as it comes. For each /api/chat and /api/generate it
appends one JSON line to LOG: who called (User-Agent), the model, the options the caller sent (num_ctx, num_thread,
keep_alive, num_predict), how many messages and characters of prompt, and Ollama's own counts from its last line
(prompt tokens read, read seconds, load seconds, reply tokens, total seconds). Never the text of a message.

    ollama_tap.py serve LISTEN_PORT UPSTREAM_URL LOG
    ollama_tap.py report LOG          one line per call, then which options each caller sent
"""
from __future__ import annotations

import http.client
import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

MODEL_PATHS = ("/api/chat", "/api/generate")
HOP = {"connection", "keep-alive", "transfer-encoding", "te", "trailer", "upgrade", "proxy-connection", "host"}
NS = 1e9
_write = threading.Lock()


def request_facts(path: str, body: bytes) -> dict:
    """What the caller asked for, without the words."""
    try:
        asked = json.loads(body or b"{}")
    except ValueError:
        return {"path": path, "unreadable": True}
    if not isinstance(asked, dict):
        return {"path": path, "unreadable": True}
    options = asked.get("options") if isinstance(asked.get("options"), dict) else {}
    messages = asked.get("messages") if isinstance(asked.get("messages"), list) else []
    chars = sum(len(str(m.get("content", ""))) for m in messages if isinstance(m, dict)) + len(str(asked.get("prompt", "")))
    chars += len(str(asked.get("system", "")))
    return {"path": path, "model": asked.get("model"), "keep_alive": asked.get("keep_alive"), "stream": asked.get("stream", True),
            "num_ctx": options.get("num_ctx"), "num_thread": options.get("num_thread"), "num_predict": options.get("num_predict"),
            "messages": len(messages), "prompt_chars": chars}


def answer_facts(last: dict) -> dict:
    """Ollama's own counts from its last line (durations in nanoseconds)."""
    def seconds(key: str):
        return round(last[key] / NS, 2) if isinstance(last.get(key), (int, float)) else None
    return {"done_reason": last.get("done_reason"), "prompt_tokens": last.get("prompt_eval_count"),
            "read_s": seconds("prompt_eval_duration"), "load_s": seconds("load_duration"),
            "reply_tokens": last.get("eval_count"), "reply_s": seconds("eval_duration"), "total_s": seconds("total_duration"),
            "error": str(last["error"])[:200] if last.get("error") else None}


def last_json_line(data: bytes) -> dict:
    for line in reversed(data.splitlines()):
        try:
            found = json.loads(line)
        except ValueError:
            continue
        if isinstance(found, dict):
            return found
    return {}


def make_handler(upstream: str, log: Path):
    target = urlsplit(upstream)

    class Tap(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def _forward(self) -> None:
            length = int(self.headers.get("Content-Length") or 0)
            body = self.rfile.read(length) if length else b""
            path = urlsplit(self.path).path
            watched = self.command == "POST" and path in MODEL_PATHS
            started = time.time()
            connection = http.client.HTTPConnection(target.hostname, target.port, timeout=3600)
            headers = {k: v for k, v in self.headers.items() if k.lower() not in HOP}
            tail = b""
            first_byte = None
            try:
                connection.request(self.command, self.path, body=body or None, headers=headers)
                answer = connection.getresponse()
                self.send_response(answer.status)
                if self.command == "HEAD":  # `ollama pull` and `ollama serve` checks start with HEAD /: no body at all
                    for key, value in answer.getheaders():
                        if key.lower() not in HOP:
                            self.send_header(key, value)
                    self.end_headers()
                    status = answer.status
                    return
                passed = [(k, v) for k, v in answer.getheaders() if k.lower() not in HOP and k.lower() != "content-length"]
                for key, value in passed:
                    self.send_header(key, value)
                self.send_header("Transfer-Encoding", "chunked")
                self.end_headers()
                while True:
                    chunk = answer.read1(65536)
                    if not chunk:
                        break
                    if first_byte is None:
                        first_byte = time.time() - started
                    if watched:
                        tail = (tail + chunk)[-65536:]
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(chunk), chunk))
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
                status = answer.status
            except (BrokenPipeError, ConnectionResetError):
                status = "caller left"  # the brain drops a turn when a newer message comes
            except OSError as problem:
                status = f"upstream: {type(problem).__name__}"
                try:
                    self.send_error(502, "Ollama did not answer")
                except OSError:
                    pass
            finally:
                connection.close()
            if watched:
                entry = {"t": time.strftime("%H:%M:%S", time.gmtime(started)), "caller": self.headers.get("User-Agent", "")[:60],
                         "status": status, "wall_s": round(time.time() - started, 2),
                         "first_byte_s": round(first_byte, 2) if first_byte is not None else None,
                         **request_facts(path, body), **answer_facts(last_json_line(tail))}
                with _write, log.open("a", encoding="utf-8") as out:
                    out.write(json.dumps(entry) + "\n")

        do_GET = do_HEAD = do_POST = do_DELETE = do_PUT = _forward  # noqa: N815

        def log_message(self, *args):
            pass

    return Tap


def report(lines: list[dict]) -> list[str]:
    out = []
    for e in lines:
        out.append(f"OLLAMA {e.get('t')} {e.get('path')} by {e.get('caller') or '?'}: model {e.get('model')} "
                   f"num_ctx={e.get('num_ctx')} num_thread={e.get('num_thread')} keep_alive={e.get('keep_alive')} "
                   f"num_predict={e.get('num_predict')}; {e.get('messages')} messages, {e.get('prompt_chars')} chars -> "
                   f"read {e.get('prompt_tokens')} tokens in {e.get('read_s')} s, load {e.get('load_s')} s, "
                   f"{e.get('reply_tokens')} reply tokens in {e.get('reply_s')} s, total {e.get('total_s')} s "
                   f"(wall {e.get('wall_s')} s, status {e.get('status')})")
    shipped: dict[str, set] = {}
    for e in lines:
        shipped.setdefault(e.get("caller") or "?", set()).add(
            f"model={e.get('model')} num_ctx={e.get('num_ctx')} num_thread={e.get('num_thread')} keep_alive={e.get('keep_alive')}")
    for caller, options in sorted(shipped.items()):
        out.append(f"OLLAMA options sent by {caller}: " + " | ".join(sorted(options)))
    if len({o for options in shipped.values() for o in options}) > 1:
        out.append("OLLAMA the callers did not all send the same model options: a model reload (load_s) can follow each change")
    return out


def main(argv: list[str]) -> int:
    if len(argv) == 4 and argv[0] == "serve":
        if not argv[2].startswith("http://127.0.0.1:"):
            print("ollama_tap: the upstream must be on this machine", file=sys.stderr)
            return 2
        server = ThreadingHTTPServer(("127.0.0.1", int(argv[1])), make_handler(argv[2], Path(argv[3])))
        server.daemon_threads = True
        server.serve_forever()
        return 0
    if len(argv) == 2 and argv[0] == "report":
        path = Path(argv[1])
        lines = [json.loads(line) for line in path.read_text().splitlines() if line.strip()] if path.is_file() else []
        print("\n".join(report(lines)) if lines else "OLLAMA no model call was written down")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
