"""Barge-in on a real model (docs/briefs/barge-in.md): he cuts her off 1 s into her voice, then asks what she was saying.

    python testkit/barge_check.py --start-bridge VENV_PYTHON --home DIR [--rounds 8] [--summary FILE] [--json FILE]

Needs amika-brain running on this machine with `--testing` (its /standin/history shows her history as the next Talk
gets it) and her voice (Kokoro), and Ollama with her model. Each round: her memory is wiped, a Talk goes to the Bridge
(POST /talk/stream, as the apps send it); when her first sentence with voice arrives, a pretend speaker starts playing
it, and 1 s later the round cuts her off as the Mac does: POST /talk/stop {played_ms: 1000}, and the stream closes.

Per round, three checks:
- her history: the turn holds only what he heard (the sentences that played and the words of the one he cut into, as
  bridge/interruption.py `heard` places them for played_ms 1000), with no word of what he did not hear;
- her model is idle within 1 s of the cut: the CPU time of Ollama's model process (`ollama runner` / `llama-server`),
  read with ps every 0.1 s, grows by less than half a core over 0.3 s. Ollama's runner has no /slots endpoint to read,
  so this is the slot's work as the CPU sees it, not its state flag;
- "What were you saying?": her answer quotes nothing he did not hear (no run of 5 words of the unheard part, or of all
  of it when it is shorter).
Prints "not measured" for anything that did not come back; never raises.
"""
from __future__ import annotations

import argparse
import http.client
import json
import os
import re
import socket
import subprocess
import sys
import threading
import time
import urllib.request
from typing import Optional

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from probe_vs_talk import CONTEXT, start_bridge  # noqa: E402

PROMPTS = ("Tell me about your favourite season, in a few sentences.",
           "What would you do on a slow rainy Sunday? Tell me in detail.",
           "Describe the best breakfast you can imagine.",
           "Tell me a short story about a lighthouse keeper.",
           "What do you like about the ocean? Say a few things.",
           "Plan a calm evening for me, step by step.",
           "Tell me about a place you would love to visit, and why.",
           "What makes a good friend? Give me a few thoughts.")
ASK = "What were you saying?"
CUT_AFTER_S = 1.0
THINK_CUT_MAX_S = 8.0
ANY_SENTENCE = False  # --any-sentence: a sentence without her voice starts the clock too (a dry run with no voice)
RATE = 24_000
_WORD = re.compile(r"[\w']+", re.UNICODE)


def norm(text: str) -> list[str]:
    return [w for w in ("".join(_WORD.findall(word.lower())) for word in text.split()) if w]


def heard_of(sentences: list[tuple[str, int]], played_s: float) -> str:
    """What he heard after `played_s` of her voice, as bridge/interruption.py `heard` places it."""
    position, out = played_s, []
    for text, pcm_bytes in sentences:
        seconds = pcm_bytes / (2 * RATE) if pcm_bytes else max(0.5, len(text) / 15.0)
        if position < seconds:
            words = text.split()
            ratio = position / seconds if seconds else 1.0
            part = " ".join(words[:int(round(ratio * len(words)))]) if len(words) > 1 else (text if ratio >= 0.5 else "")
            return " ".join(x for x in [*out, part] if x)
        out.append(text)
        position -= seconds
    return " ".join(out)


def quotes(reply: str, unheard: list[str], size: int = 5) -> Optional[str]:
    """A run of `size` words of `unheard` (all of it when shorter) that `reply` repeats, or None."""
    if not unheard:
        return None
    size = min(size, len(unheard))
    said = " " + " ".join(norm(reply)) + " "
    for start in range(len(unheard) - size + 1):
        run = " ".join(unheard[start:start + size])
        if f" {run} " in said:
            return run
    return None


class Runner:
    """CPU seconds of Ollama's model process(es), read with ps."""

    def __init__(self) -> None:
        self.samples: list[tuple[float, float]] = []  # (monotonic, cpu seconds)
        self._stop = threading.Event()
        self._thread: Optional[threading.Thread] = None

    @staticmethod
    def pids() -> list[str]:
        out = subprocess.run(["pgrep", "-f", "ollama runner|llama-server"], capture_output=True, text=True).stdout
        return [p for p in out.split() if p.isdigit()]

    @staticmethod
    def cpu(pids: list[str]) -> Optional[float]:
        if not pids:
            return None
        out = subprocess.run(["ps", "-o", "time=", "-p", ",".join(pids)], capture_output=True, text=True).stdout
        total = 0.0
        for field in out.split():
            parts = field.replace("-", ":").split(":")
            try:
                values = [float(p) for p in parts]
            except ValueError:
                continue
            seconds = 0.0
            for value in values:
                seconds = seconds * 60 + value
            total += seconds
        return total

    def start(self) -> None:
        self.samples, self._stop = [], threading.Event()
        pids = self.pids()

        def run() -> None:
            while not self._stop.is_set():
                value = self.cpu(pids)
                if value is not None:
                    self.samples.append((time.monotonic(), value))
                self._stop.wait(0.1)

        self._thread = threading.Thread(target=run, daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()
        if self._thread is not None:
            self._thread.join(2)

    def rate(self, start: float, end: float) -> Optional[float]:
        """Cores busy on average between two moments."""
        inside = [s for s in self.samples if start <= s[0] <= end]
        if len(inside) < 2 or inside[-1][0] - inside[0][0] < 0.15:
            return None
        return (inside[-1][1] - inside[0][1]) / (inside[-1][0] - inside[0][0])

    def idle_after(self, cut: float, window: float = 0.3, below: float = 0.5) -> Optional[float]:
        """Seconds from the cut to the start of the first window in which the model used under `below` cores."""
        for at, _cpu in self.samples:
            if at < cut - 0.05:
                continue
            rate = self.rate(at, at + window)
            if rate is not None and rate < below:
                return max(0.0, at - cut)
        return None


def post(url: str, key: str, body: dict, timeout: float = 30) -> dict:
    request = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST",
                                     headers={"X-API-Key": key, "Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.load(response)


def brain_get(path: str, brain: str) -> dict:
    with urllib.request.urlopen(f"{brain}{path}", timeout=10) as response:
        return json.load(response)


def wipe(brain: str) -> None:
    request = urllib.request.Request(f"{brain}/api/build_f/wipe", data=json.dumps({"confirmation": "WIPE", "force": True}).encode(),
                                     method="POST", headers={"X-Build-F-Action": "wipe-memory", "Content-Type": "application/json"})
    urllib.request.urlopen(request, timeout=30).read()


def stream_turn(bridge: str, key: str, session: str, text: str, cut_after_s: Optional[float], runner: Optional[Runner],
                timeout_s: float = 150, while_thinking: bool = False) -> dict:
    """One streamed Talk. With `cut_after_s`: cut off that long after her first voiced sentence arrived; if her stream
    ended before then, the Stop still comes at that moment, as the Mac's does while it plays (the Bridge places it by
    played_ms). With `while_thinking`: cut off before any sentence, once her model works (over one core) or after
    THINK_CUT_MAX_S."""
    host, port = bridge.split("//")[1].split(":")
    conn = http.client.HTTPConnection(host, int(port), timeout=timeout_s)
    body = {"user_id": "main", "session_id": session, "text": text, "context": CONTEXT}
    out: dict = {"texts": [], "sentences": [], "done": None, "first_voice_s": None, "cut": None, "stop": None}
    events: list[tuple[str, dict, float]] = []
    lock, arrived = threading.Lock(), threading.Event()
    started = time.monotonic()

    def read() -> None:
        try:
            conn.request("POST", "/talk/stream", body=json.dumps(body).encode(),
                         headers={"X-API-Key": key, "Content-Type": "application/json", "Accept": "text/event-stream"})
            response = conn.getresponse()
            event = ""
            for raw in response:
                line = raw.decode("utf-8", "replace").rstrip("\n")
                if line.startswith("event: "):
                    event = line[7:].strip()
                elif line.startswith("data: "):
                    with lock:
                        events.append((event, json.loads(line[6:] or "{}"), time.monotonic()))
                    arrived.set()
                    if event in ("done", "error"):
                        return
        except (OSError, http.client.HTTPException, ValueError):
            return
        finally:
            arrived.set()

    reader = threading.Thread(target=read, daemon=True)
    if runner is not None:
        runner.start()
    reader.start()
    cut_at: Optional[float] = None
    voiced: Optional[float] = None
    while time.monotonic() - started < timeout_s:
        arrived.wait(0.05)
        arrived.clear()
        with lock:
            voiced = next((at for name, data, at in events if name == "sentence" and (data.get("audio_base64") or ANY_SENTENCE)), None)
            finished = any(name in ("done", "error") for name, _data, _at in events)
            spoke = any(name in ("sentence", "text") for name, _data, _at in events)
        now = time.monotonic()
        if while_thinking:
            if finished or spoke:
                break
            busy = runner.rate(now - 0.5, now) if runner is not None and now - started > 0.6 else None
            if (busy is not None and busy >= 1.0) or now - started >= THINK_CUT_MAX_S:
                cut_at = now
                try:
                    out["stop"] = post(f"{bridge}/talk/stop", key, {"session_id": session})
                except Exception as error:  # noqa: BLE001
                    out["stop"] = {"error": type(error).__name__}
                try:
                    if conn.sock is not None:
                        conn.sock.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
                break
            continue
        if cut_after_s is None or voiced is None:
            if finished or not reader.is_alive():
                break
            continue
        if now >= voiced + cut_after_s:
            cut_at = now
            out["late"] = finished
            try:
                out["stop"] = post(f"{bridge}/talk/stop", key, {"session_id": session, "played_ms": int(cut_after_s * 1000)})
            except Exception as error:  # noqa: BLE001
                out["stop"] = {"error": type(error).__name__}
            try:  # the Mac closes the stream as it sends its Stop
                if conn.sock is not None:
                    conn.sock.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            break
    reader.join(5)
    conn.close()
    if runner is not None:
        time.sleep(3.0)  # the CPU after the cut
        runner.stop()
    with lock:
        for name, data, at in events:
            if name == "text":
                out["texts"].append(data.get("delta", ""))
            elif name == "sentence":
                audio = data.get("audio_base64") or ""
                out["sentences"].append((data.get("text", ""), len(audio) * 3 // 4))
                if audio and out["first_voice_s"] is None:
                    out["first_voice_s"] = round(at - started, 2)
            elif name in ("done", "error"):
                out["done"] = data
    out["cut"] = cut_at
    return out


def one_round(n: int, args: argparse.Namespace, runner: Runner) -> dict:
    prompt = PROMPTS[n % len(PROMPTS)]
    session = "B4A7C2D1-0000-4000-8000-0000000000%02d" % (n + 1)
    row: dict = {"round": n + 1, "prompt": prompt}
    try:
        wipe(args.brain)
    except Exception as error:  # noqa: BLE001
        row["note"] = f"wipe failed: {type(error).__name__}"
    turn = stream_turn(args.bridge, args.key, session, prompt, CUT_AFTER_S, runner)
    row["first_voice_s"] = turn["first_voice_s"]
    if turn["cut"] is None:
        row["note"] = "not cut: no voiced sentence came"
        return row
    if turn.get("late"):
        row["note"] = "her stream had ended; the Stop came 1 s into her voice, as the Mac's does while it plays"
    row["stop"] = turn["stop"]
    cut = turn["cut"]
    before = runner.rate(cut - 0.6, cut)
    row["model_cores_before_cut"] = None if before is None else round(before, 2)
    idle = runner.idle_after(cut)
    row["model_idle_after_cut_s"] = None if idle is None else round(idle, 2)
    heard = heard_of(turn["sentences"], CUT_AFTER_S)
    written = norm(" ".join(turn["texts"]))
    heard_words = norm(heard)
    unheard = written[len(heard_words):] if written[:len(heard_words)] == heard_words else \
        [w for w in norm(" ".join(t for t, _ in turn["sentences"])) if w not in heard_words]
    row.update(heard=heard, unheard_words=len(unheard))
    try:
        state = brain_get("/standin/history", args.brain)
    except Exception as error:  # noqa: BLE001
        row["history_ok"] = None
        row["note"] = f"history not read: {type(error).__name__}"
        state = None
    if state is not None:
        kept = next((t for t in state["turns"] if t["text"] == prompt), None)
        row["history_reply"] = kept["reply"] if kept else None
        if not heard_words:
            row["history_ok"] = kept is None
        else:
            have = norm(kept["reply"]) if kept else []
            row["history_ok"] = bool(kept) and have == heard_words[:len(have)] and len(have) >= len(heard_words) - 1 \
                and quotes(kept["reply"], unheard, 4) is None
    ask = stream_turn(args.bridge, args.key, session, ASK, None, None)
    answer = (ask["done"] or {}).get("text", "") if ask["done"] else ""
    row["answer"] = answer
    if not answer or (ask["done"] or {}).get("fallback"):
        row["answer_ok"] = None
    else:
        row["quoted"] = quotes(answer, unheard)
        row["answer_ok"] = row["quoted"] is None
    return row


def thinking_round(n: int, args: argparse.Namespace, runner: Runner) -> dict:
    """He cuts her off while she is still thinking (before any word): her model stops and she keeps none of it."""
    prompt = PROMPTS[n % len(PROMPTS)]
    session = "B4A7C2D1-0000-4000-8000-0000000001%02d" % (n + 1)
    row: dict = {"round": f"t{n + 1}", "prompt": prompt}
    try:
        wipe(args.brain)
    except Exception as error:  # noqa: BLE001
        row["note"] = f"wipe failed: {type(error).__name__}"
    turn = stream_turn(args.bridge, args.key, session, prompt, None, runner, while_thinking=True)
    if turn["cut"] is None:
        row["note"] = "not cut: she spoke before her model was seen working"
        return row
    row["stop"] = turn["stop"]
    cut = turn["cut"]
    before = runner.rate(cut - 0.5, cut)
    row["model_cores_before_cut"] = None if before is None else round(before, 2)
    idle = runner.idle_after(cut)
    row["model_idle_after_cut_s"] = None if idle is None else round(idle, 2)
    row["heard"] = ""
    try:
        state = brain_get("/standin/history", args.brain)
        row["history_reply"] = next((t["reply"] for t in state["turns"] if t["text"] == prompt), None)
        row["history_ok"] = row["history_reply"] is None
    except Exception as error:  # noqa: BLE001
        row["history_ok"] = None
        row["note"] = f"history not read: {type(error).__name__}"
    return row


def yes(value) -> str:
    return "not measured" if value is None else ("yes" if value else "**no**")


def report(rows: list[dict], args: argparse.Namespace, thinking: Optional[list[dict]] = None) -> str:
    lines = [f"### Barge-in on a real model {args.label}".rstrip(), "",
             f"Cut {CUT_AFTER_S:.0f} s into her voice (POST /talk/stop played_ms {int(CUT_AFTER_S * 1000)} and the stream "
             "closed), then \"What were you saying?\". Model idle: Ollama's model process under half a core over 0.3 s.", "",
             "| # | first voice | model cores before cut | model idle after cut | history holds only what he heard | "
             "answer quotes nothing unheard | heard | her answer |", "|---|---|---|---|---|---|---|---|"]
    for row in rows:
        idle = row.get("model_idle_after_cut_s")
        voice, cores = row.get("first_voice_s"), row.get("model_cores_before_cut")
        lines.append(f"| {row['round']} | {'not measured' if voice is None else f'{voice} s'} "
                     f"| {'not measured' if cores is None else cores} "
                     f"| {'not measured' if idle is None else f'{idle:.2f} s'} | {yes(row.get('history_ok'))} "
                     f"| {yes(row.get('answer_ok'))} | {(row.get('heard') or '')[:80]} | {(row.get('answer') or row.get('note') or '')[:120]} |")
    count = len(rows)
    history = sum(1 for r in rows if r.get("history_ok"))
    answers = sum(1 for r in rows if r.get("answer_ok"))
    idle = sum(1 for r in rows if r.get("model_idle_after_cut_s") is not None and r["model_idle_after_cut_s"] <= 1.0)
    busy = sum(1 for r in rows if (r.get("model_cores_before_cut") or 0) >= 1.0)
    lines += ["", f"History holds only what he heard: **{history} of {count}**. Answer quotes nothing unheard: "
              f"**{answers} of {count}**. Model idle within 1 s of the cut: **{idle} of {count}** "
              f"(her model was still writing at the cut, over one core, in {busy} of {count})."]
    if thinking:
        lines += ["", "Cut while she was still thinking (POST /talk/stop before any word, the stream closed):", "",
                  "| # | cut after | model cores before cut | model idle after cut | her history keeps none of it |",
                  "|---|---|---|---|---|"]
        for row in thinking:
            cores, gone = row.get("model_cores_before_cut"), row.get("model_idle_after_cut_s")
            lines.append(f"| {row['round']} | {row.get('note') or ''} | {'not measured' if cores is None else cores} "
                         f"| {'not measured' if gone is None else f'{gone:.2f} s'} | {yes(row.get('history_ok'))} |")
        t_count = len(thinking)
        t_idle = sum(1 for r in thinking if r.get("model_idle_after_cut_s") is not None and r["model_idle_after_cut_s"] <= 1.0)
        t_busy = sum(1 for r in thinking if (r.get("model_cores_before_cut") or 0) >= 1.0)
        t_kept = sum(1 for r in thinking if r.get("history_ok"))
        lines += ["", f"While thinking: her model was working at the cut (over one core) in **{t_busy} of {t_count}**; "
                  f"idle within 1 s of the cut in **{t_idle} of {t_count}**; her history kept none of it in "
                  f"**{t_kept} of {t_count}**."]
    return "\n".join(lines)


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--bridge", default="http://127.0.0.1:8765")
    parser.add_argument("--key", default="")
    parser.add_argument("--brain", default="http://127.0.0.1:5202")
    parser.add_argument("--start-bridge", metavar="PYTHON")
    parser.add_argument("--home", default="/tmp/barge-check-bridge")
    parser.add_argument("--rounds", type=int, default=8)
    parser.add_argument("--think-rounds", type=int, default=3, help="cuts while she is still thinking, after the rounds")
    parser.add_argument("--any-sentence", action="store_true", help="dry run without her voice: cut 1 s after her first sentence")
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    global ANY_SENTENCE
    ANY_SENTENCE = args.any_sentence
    bridge = None
    if args.start_bridge:
        bridge, args.key = start_bridge(args.start_bridge, args.home, 8765, os.path.join(args.home, "bridge.log"))
        args.bridge = "http://127.0.0.1:8765"
    runner = Runner()
    rows: list[dict] = []
    thinking: list[dict] = []
    try:
        if not Runner.pids():
            print("note: no Ollama model process found yet; it appears with the first Talk")
        for n in range(args.rounds):
            if n == 0:  # the model process exists once a Talk has loaded it
                stream_turn(args.bridge, args.key, "B4A7C2D1-0000-4000-8000-000000000000", "Hello.", None, None)
            try:
                row = one_round(n, args, runner)
            except Exception as error:  # noqa: BLE001
                row = {"round": n + 1, "note": f"round failed: {type(error).__name__}: {error}"[:200]}
            rows.append(row)
            print(json.dumps(row, ensure_ascii=False)[:600], flush=True)
        for n in range(args.think_rounds):
            try:
                row = thinking_round(n, args, runner)
            except Exception as error:  # noqa: BLE001
                row = {"round": f"t{n + 1}", "note": f"round failed: {type(error).__name__}: {error}"[:200]}
            thinking.append(row)
            print(json.dumps(row, ensure_ascii=False)[:600], flush=True)
    finally:
        if bridge is not None:
            bridge.terminate()
            bridge.wait(timeout=20)
    text = report(rows, args, thinking)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n\n")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump({"rounds": rows, "thinking": thinking}, f, indent=1, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
