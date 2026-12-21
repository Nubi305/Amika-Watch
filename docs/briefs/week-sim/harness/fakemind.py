"""A scripted stand-in for her model (no model runs here): Ollama's /api/chat for the Python brain and llama-server's
/v1/chat/completions for the Swift one. POST /script {"reply": "..."} sets the raw text of the next chat answers
(until changed); every chat request is logged to /log (GET) so the harness can read the prompt each brain sent."""
import json, sys, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

STATE = {"reply": '[casual_neutral]"Okay."', "log": []}
LOCK = threading.Lock()

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _send(self, obj, status=200):
        data = json.dumps(obj).encode()
        self.send_response(status); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def do_GET(self):
        if self.path == "/api/version": return self._send({"version": "fake-0"})
        if self.path == "/api/tags": return self._send({"models": [{"name": "fake", "model": "fake"}]})
        if self.path == "/api/ps": return self._send({"models": [{"name": "fake", "model": "fake"}]})
        if self.path == "/log":
            with LOCK:
                out = list(STATE["log"]); STATE["log"].clear()
            return self._send({"log": out})
        self._send({}, 404)
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length") or 0)) or b"{}")
        if self.path == "/script":
            with LOCK: STATE["reply"] = body["reply"]
            return self._send({})
        if self.path == "/api/show": return self._send({"capabilities": ["completion"]})
        if self.path == "/api/embed": return self._send({"error": "no embedding model"}, 404)
        msgs = body.get("messages") or []
        with LOCK:
            reply = STATE["reply"]
            STATE["log"].append({"path": self.path, "messages": msgs, "format": body.get("format")})
        if self.path == "/api/chat":
            if not msgs or body.get("format"):  # a load, or the learn call (JSON): nothing learned by a model here
                reply = "[]" if body.get("format") else ""
            self.send_response(200); self.send_header("Content-Type", "application/x-ndjson"); self.end_headers()
            if reply:
                self.wfile.write((json.dumps({"message": {"role": "assistant", "content": reply}, "done": False}) + "\n").encode())
            self.wfile.write((json.dumps({"message": {"role": "assistant", "content": ""}, "done": True, "eval_count": 5,
                                          "prompt_eval_count": 5, "eval_duration": 1, "prompt_eval_duration": 1}) + "\n").encode())
            return
        if self.path == "/v1/chat/completions":
            return self._send({"choices": [{"message": {"role": "assistant", "content": reply}}],
                               "usage": {"completion_tokens": 5, "prompt_tokens": 5}})
        self._send({}, 404)

if __name__ == "__main__":
    srv = ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H)
    print("ready", flush=True); srv.serve_forever()
