"""speaks-up: a thin driver for her real mind through the phone's own turn (AmikaCore/PhoneEval,
amika-phone-turn-mind). One JSON line in, one out. Made-up people and days only (D-009, R-024).

    Mind(gguf, sha, state_dir)  ->  .open(store, user, at) / .turn(text, at) / .ask(op, at, **fields) / .close()
"""
import calendar, json, os, subprocess, time

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BIN = os.path.join(REPO, "AmikaCore", "PhoneEval", ".build", "debug", "amika-phone-turn-mind")
LIB = os.path.join(REPO, "AmikaCore", "MindLlama", ".llama", "lib")
PERSONA = os.path.join(REPO, "amika-brain", "amika_brain", "persona")
MODEL = "gemma-3-4b-it-Q4_K_M"


def epoch(at):
    """'2026-11-18T19:40:00' (UTC, the harness's own calendar) as seconds."""
    return calendar.timegm(time.strptime(at, "%Y-%m-%dT%H:%M:%S"))


class Mind:
    def __init__(self, gguf, sha, state, threads=4, ctx=4096, log=None):
        env = dict(os.environ, LD_LIBRARY_PATH=LIB)
        self.err = open(log or os.devnull, "ab")
        self.p = subprocess.Popen([BIN, "--gguf", gguf, "--sha", sha, "--state", state, "--threads", str(threads),
                                   "--ctx", str(ctx), "--reuse", "1"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=self.err, env=env, text=True, bufsize=1)
        self.n = 0

    def ask(self, op, at=None, **fields):
        self.n += 1
        req = {"id": self.n, "op": op, **fields}
        if at:
            req["clock"] = {"mind": at, "store": epoch(at)}
        self.p.stdin.write(json.dumps(req) + "\n")
        self.p.stdin.flush()
        line = self.p.stdout.readline()
        if not line:
            raise RuntimeError("her mind's process ended")
        got = json.loads(line)
        if not got.get("ok"):
            raise RuntimeError(f"{op}: {got.get('error')}")
        return got

    def open(self, store, user, at, seed=1, city="", max_turns=12, learn=True, options=None):
        if os.path.exists(store):
            os.remove(store)
        self.ask("close_store")
        self.ask("open", at, seed=seed, persona={"user_name": user, "city": city, "folder": None, "shipped": PERSONA},
                 variant={"name": "speaks-up", "options": options or {}, "mind": {}}, model=MODEL, num_ctx=4096, mind_url="",
                 store=store)
        return self.ask("start", at, max_turns=max_turns, learn=learn)

    def turn(self, text, at, seed=None):
        f = {"seed": seed} if seed is not None else {}
        got = self.ask("turn", at, text=text, context="", note=False, **f)
        got["said"] = " ".join(s["text"] for s in got.get("segments", []))
        return got

    def close(self):
        try:
            self.ask("bye")
        except Exception:
            pass
        self.p.wait(timeout=30)
        self.err.close()
