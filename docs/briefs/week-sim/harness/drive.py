"""The two brains behind the eval's own channel (brains.py PROTOCOL), one request at a time, with injected clocks."""
import json, os, subprocess, sys, time, urllib.request
from pathlib import Path

class Mind:
    """The scripted stand-in mind's process and its control calls."""
    def __init__(self, port):
        self.port, self.url = port, f"http://127.0.0.1:{port}"
        self.proc = subprocess.Popen([sys.executable, str(Path(__file__).with_name("fakemind.py")), str(port)],
                                     stdout=subprocess.PIPE, text=True)
        assert self.proc.stdout.readline().strip() == "ready"
    def script(self, reply):
        req = urllib.request.Request(self.url + "/script", json.dumps({"reply": reply}).encode(), {"Content-Type": "application/json"})
        urllib.request.urlopen(req).read()
    def log(self):
        return json.loads(urllib.request.urlopen(self.url + "/log").read())["log"]
    def close(self): self.proc.kill()

class Brain:
    def __init__(self, kind, tree, store, mind_url, user="Sam", city="Portland", mac=None):
        self.kind, self.tree, self.n = kind, Path(tree), 0
        env = dict(os.environ, TZ="UTC")
        if kind == "swift":
            cmd = [str(self.tree / "AmikaCore/.build/debug/amika-phone-turn")]
        else:
            env["PYTHONPATH"] = os.pathsep.join([str(self.tree / "testkit/evals"), str(self.tree / "amika-brain")])
            cmd = [sys.executable, "-m", "amika_evals.character.brains", "serve"]
        self.err = open(str(store) + ".stderr", "w")
        self.proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.err, text=True,
                                     encoding="utf-8", bufsize=1, env=env, cwd=str(self.tree / "testkit/evals"))
        self.mind, self.store_at, self.seed = "2027-03-01T07:00:00", 0.0, 1
        hello = self.call("hello")
        shipped = str(self.tree / "amika-brain/amika_brain/persona")
        variant = {"name": "shipped", "options": {}, "mind": ({"mac": mac} if mac and kind == "swift" else {})}
        self.opened = self.call("open", persona={"user_name": user, "city": city, "folder": None, "shipped": shipped},
                                variant=variant, model="fake", num_ctx=8192, mind_url=mind_url, store=str(store))
        self.started = self.call("start", max_turns=12, learn=False, learn_idle_s=20.0, preread=False, splice=False)
    def at(self, iso, epoch): self.mind, self.store_at = iso, epoch
    def call(self, op, **args):
        self.n += 1
        req = {"id": self.n, "op": op, "clock": {"mind": self.mind, "store": self.store_at}, "seed": self.seed, **args}
        self.proc.stdin.write(json.dumps(req, ensure_ascii=False) + "\n"); self.proc.stdin.flush()
        line = self.proc.stdout.readline()
        if not line: raise RuntimeError(f"{self.kind}: no answer to {op} (exit {self.proc.poll()})")
        got = json.loads(line)
        if not got.get("ok"): raise RuntimeError(f"{self.kind} {op}: {got.get('error')}")
        return got
    def close(self):
        try: self.call("bye")
        except Exception: pass
        try: self.proc.wait(10)
        except Exception: self.proc.kill()
