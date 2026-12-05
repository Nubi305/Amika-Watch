"""Record the messages her brain sends Ollama in the character eval, for phone-mind's token parity (docs/briefs/phone-mind.md).

A stand-in Ollama on loopback answers every /api/chat with a short made-up line and keeps each request body her
brain sent for a reply of hers (num_predict 220, not the warm-up or the fact finder). The eval harness drives her
brain on the held-out set exactly as character.yml does (`--no-judge`), so the messages are the real prompt her
brain builds: persona, examples, context line, history. Only the replies she "gave" are made up.

    amika-watch-bridge/.venv/bin/python tools/mind/record_turns.py --turns 50 \
        --out AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/eval_turns.json

Output: {"source", "model", "prefix": [messages every call starts with], "turns": [{"call", "seed", "tail", "options"}]};
a turn's messages are prefix + tail. No Ollama, no network, no model.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Made-up replies, cycled: short, in her register, with the emotion tags her parser reads.
REPLIES = [
    "[happy] Hey, you. Long day?",
    "[thinking] Hmm. Tell me the part that bugged you most.",
    "[neutral] Okay. Water first, then we talk.",
    "[sad] That sounds heavy. I'm here.",
    "[happy] Ha! You did not.",
    "[neutral] Mm. What happened after that?",
]


def make_handler(recorded: list[dict], model: str):
    counter = {"n": 0}

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args) -> None:  # quiet
            pass

        def _json(self, payload: dict) -> None:
            data = json.dumps(payload).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self) -> None:
            if self.path == "/api/version":
                self._json({"version": "0.0.0-standin"})
            elif self.path == "/api/tags":
                self._json({"models": [{"name": model, "model": model}]})
            elif self.path == "/api/ps":
                self._json({"models": [{"name": model, "model": model}]})
            else:
                self._json({})

        def do_POST(self) -> None:
            length = int(self.headers.get("Content-Length") or 0)
            body = json.loads(self.rfile.read(length) or b"{}")
            if self.path == "/api/show":
                self._json({"capabilities": ["completion"]})
                return
            if self.path != "/api/chat":
                self._json({})
                return
            options = body.get("options") or {}
            messages = body.get("messages") or []
            reply = ""
            if messages and options.get("num_predict") == 220 and body.get("format") is None:
                recorded.append({"messages": messages, "options": options})
                reply = REPLIES[counter["n"] % len(REPLIES)]
                counter["n"] += 1
            elif messages and body.get("format") is not None:
                reply = "{}"
            self.send_response(200)
            self.send_header("Content-Type", "application/x-ndjson")
            self.end_headers()
            chunks = [{"message": {"role": "assistant", "content": reply}, "done": False}] if reply else []
            chunks.append({"message": {"role": "assistant", "content": ""}, "done": True, "done_reason": "stop",
                           "prompt_eval_count": 1, "eval_count": 1})
            for chunk in chunks:
                self.wfile.write((json.dumps(chunk) + "\n").encode())
                self.wfile.flush()

    return Handler


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--turns", type=int, default=50)
    parser.add_argument("--set", default="heldout")
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--out", required=True)
    args = parser.parse_args(argv)
    recorded: list[dict] = []
    server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(recorded, args.model))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{server.server_address[1]}"
    with tempfile.TemporaryDirectory(prefix="mind-record-") as work:
        cmd = [sys.executable, "-m", "amika_evals.character", "run", "--set", args.set, "--variant", "shipped",
               "--seed", str(args.seed), "--no-judge", "--model", args.model, "--ollama-url", url, "--out", work]
        env_path = f"{ROOT / 'amika-brain'}"
        proc = subprocess.run(cmd, cwd=ROOT / "testkit/evals", capture_output=True, text=True,
                              env={**__import__("os").environ, "PYTHONPATH": env_path,
                                   "AMIKA_BRAIN_HOME": str(Path(work) / "home")})
        if proc.returncode != 0:
            print(proc.stdout[-2000:], proc.stderr[-4000:], sep="\n")
            return 1
    server.shutdown()
    # Spread over every reply call (later turns carry longer histories), not only the first ones.
    count = min(args.turns, len(recorded))
    picked = [(i, recorded[i]) for i in sorted({(k * len(recorded)) // count for k in range(count)})]
    # Her fixed prefix (persona, examples) is the same in every call: kept once, and each turn keeps the rest.
    shared = 0
    first = picked[0][1]["messages"] if picked else []
    while shared < len(first) and all(len(r["messages"]) > shared + 1 and r["messages"][shared] == first[shared]
                                      for _, r in picked):
        shared += 1
    turns = [{"call": i, "seed": row["options"].get("seed"), "tail": row["messages"][shared:], "options": row["options"]}
             for i, row in picked]
    out = {"source": f"tools/mind/record_turns.py: character eval set {args.set}, variant shipped, seed {args.seed}, "
                     "her brain against a stand-in Ollama (her replies made up)", "model": args.model,
           "prefix": first[:shared], "turns": turns}
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.out).write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
    print(f"recorded {len(recorded)} reply calls, kept {len(turns)} -> {args.out}")
    return 0 if len(turns) >= args.turns else 1


if __name__ == "__main__":
    raise SystemExit(main())
