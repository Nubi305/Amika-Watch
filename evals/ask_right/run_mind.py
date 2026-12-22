"""ask-right step 1: her own mind as the reader (docs/briefs/ask-right.md). The on-device model that already answers
her (gemma-3-4b-it Q4_K_M, the pinned file of tools/mind/fetch_test_models.sh) reads each turn of this folder's dev
set under a grammar over the fixed action list and their slots, on llama.cpp b13004 (the phone's, D-536) on Linux.

It is tool-mind's harness (`evals/real_tasks/run_router.py`, unchanged) with three things added here:
- `contacts` joins the action list (hands-more's Contacts read: a person they name);
- the server holds two sequences (the request check and the call each keep their own prompt prefix, as the app's
  side sequence does), so neither is read again from the start each turn;
- the cases are this folder's, and the run is kept in `runs/`.

    LLAMA_SERVER=.../llama-server python3 evals/ask_right/run_mind.py --model gemma-3-4b-it-Q4_K_M.gguf --tag gemma3
        --prompt g1 [--shortlist] [--limit N]
    LLAMA_SERVER=... python3 evals/ask_right/run_mind.py --recheck runs/mind_gemma3_g1.json --model M.gguf

Bench only: nothing in the app changes. Made-up lines (D-009); one fixed clock (R-024); bounded waits (R-97200).
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "real_tasks"))

import run_router  # noqa: E402
import router_score  # noqa: E402


def add_contacts() -> None:
    """The Contacts read as a tool of the grammar, the shortlist and the session (a read: no action, an answer)."""
    if "contacts" in run_router.TOOLS:
        return
    run_router.TOOLS["contacts"] = ("Look up a person's phone number, email or address in their contacts.",
                                    {"person": run_router.S})
    run_router.REQUIRED["contacts"] = ["person"]
    run_router.FAMILY_CUES["contacts"] = r"\b(?:contacts?|phone number|number|email|e-mail|address)\b"
    run_router.TOOL_CUES["contacts"] = ("contacts", None)
    import re
    run_router._FAM["contacts"] = re.compile(run_router.FAMILY_CUES["contacts"])
    run_router.SCHEMA = run_router.schema()
    router_score.INTENT["contacts"] = "contacts"
    router_score.WORDY.add("person")
    act = router_score.Session.act

    def with_contacts(self, tool, a, now, v):
        if tool == "contacts":
            v["path"], v["intent"] = "hands", "contacts"
            return "Their card.", f"looked up {a.get('person', '')} in contacts", False
        return act(self, tool, a, now, v)

    router_score.Session.act = with_contacts


class TwoSequences(run_router.Server):
    """llama-server with two slots of 4096 tokens each; a request goes to the slot whose kept prompt it shares."""

    def __init__(self, binary: str, model: str, port: int, threads: int):
        import json
        import time
        import urllib.request
        self.port = port
        self.proc = subprocess.Popen([binary, "-m", model, "-c", "8192", "-t", str(threads), "--port", str(port),
                                      "-np", "2", "--jinja", "--slot-prompt-similarity", "0.3", "--cache-ram", "0", "--swa-full"],
                                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + run_router.WAIT_S
        while time.monotonic() < deadline:
            try:
                if json.load(urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=5)).get("status") == "ok":
                    return
            except Exception:
                pass
            if self.proc.poll() is not None:
                raise RuntimeError("llama-server exited")
            time.sleep(0.5)
        raise TimeoutError("llama-server not up in 600 s")

    def post(self, path: str, body: dict) -> dict:
        # Each prompt keeps its own sequence: the request check in slot 0, the call in slot 1.
        if path == "/completion":
            body = dict(body, id_slot=0 if str(body.get("grammar", "")).startswith('root ::= "yes"') else 1)
        return super().post(path, body)


# g1: tool-mind's v3 prompt, with what her mind needed on two smoke runs here (10 and 14 cases: it split one ask into
# two calls of one slot each, added a list call after a booking, and put a genre in "artist"): one call per turn, and
# the grammar requires a tool's needed slots.
G1_EXTRA = """
One call for one thing they ask: every slot of that tool goes in the same call. A second call only when they ask
for a second, different thing.
music: "mood" is a genre or a feeling (jazz, hip hop, relaxing); "artist" is a performer's name.
A reminder needs both its time and what it is for; with one missing it is intent_unclear(incomplete, reminder)."""


def needed_schema(only=None) -> dict:
    """run_router.schema with each tool's needed slots required (REQUIRED), so a call is whole or is not made."""
    sch = run_router.schema(only)
    sch["properties"]["calls"]["maxItems"] = 1  # one ask, one action (a two-part ask stays the rules')
    for call in sch["properties"]["calls"]["items"]["anyOf"]:
        tool = call["properties"]["tool"]["const"]
        if tool in run_router.REQUIRED:
            call["properties"]["args"]["required"] = list(run_router.REQUIRED[tool]) + (["what"] if tool == "reminder" else [])
    return sch


_SCHEMAS: dict = {}


def ask(server, version, state, history, line, request_version=None, short=False) -> dict:
    """One turn: the request check (one token), then the call under the grammar. With `short`, only the shortlist's
    tools are in the grammar, and a turn with no cue word is not sent to the model at all (talk, at no cost)."""
    import json
    import time
    only = run_router.shortlist(line, history[-1][1] if history else "") if short else None
    if short and not only:
        return {"calls": [], "raw": "", "secs": 0.0, "shortlist": [], "asked_model": False}
    msgs = [{"role": "system", "content": run_router.system_prompt("v3", state) + G1_EXTRA}]
    for said, did in history:
        msgs += [{"role": "user", "content": said}, {"role": "assistant", "content": did}]
    msgs.append({"role": "user", "content": line})
    prompt = server.post("/apply-template", {"messages": msgs})["prompt"]
    t0 = time.monotonic()
    request = run_router.p_yes(server, history, line, request_version or "v2")
    t1 = time.monotonic()
    key = tuple(only) if only is not None else None
    r = server.post("/completion", {"prompt": prompt, "json_schema": _SCHEMAS.setdefault(key, needed_schema(only)),
                                    "temperature": 0, "n_predict": 160, "n_probs": 1, "cache_prompt": True, "seed": 0})
    try:
        calls = json.loads(r["content"])["calls"]
    except (ValueError, KeyError):
        calls = []
    for c, p in zip(calls, run_router.confidences(r["content"], r.get("completion_probabilities") or [])):
        c["conf"] = round(p, 4)
    out = {"calls": calls, "raw": r["content"], "secs": round(time.monotonic() - t0, 3),
           "secs_request": round(t1 - t0, 3), "p_request": round(request, 4), "asked_model": True,
           "prompt_tokens": r.get("tokens_evaluated"), "gen_tokens": r.get("tokens_predicted"),
           "ms_prompt": (r.get("timings") or {}).get("prompt_ms"), "ms_gen": (r.get("timings") or {}).get("predicted_ms"),
           "new_prompt_tokens": (r.get("timings") or {}).get("prompt_n")}
    if only is not None:
        out["shortlist"] = only
    return out


# The request check worded for her mind (gr1). tool-mind's check, tuned for Granite, gave the turns before as chat
# turns; her mind then went on with the chat (after "set reminder ...", "cancel the ferns reminder" got P(yes) 0.00),
# and on the first full run it said no to 98 of 358 asks. Here everything is one message: what she can do, what is
# set, her last words, their words, one question. Its examples are made up here; none is a dev line.
REQUEST_G = """You decide whether a person is asking their phone assistant to do something for them right now.
The assistant can:
- reminders, timers and alarms: set one, say which are set or how long is left, cancel one, change its time;
- their calendar: say what is on it (or when something is), add an event;
- their lists: add to, take off, read, clear;
- the weather; a place nearby or the way there; music (play, pause, resume, skip, go back);
- a general knowledge question with one answer; a text, call or FaceTime to someone;
- run one of their Shortcuts by name; their Health numbers (sleep, steps, heart rate); a person's number, email or
  address from their contacts.

Answer yes when they ask for one of these in any words: a question, an order, a polite, short or indirect ask, with
typos or slang, about something new or about something already set (cancel it, change it, how long is left). When
the assistant has just asked them something, their answer (a time, a length, a name, a yes) is a yes too.
Examples of yes: "could u wake me at 6:15", "do I need a jacket tomorrow", "throw oat milk on the list",
"I need to remember to water the plants at 8", "anything on my schedule friday", "how many miles is a marathon",
"tell Noor I'm running late", "turn this off", "next", "for 25 minutes", "how did I sleep", "never mind that alarm",
"drop the dentist one", "make it 7 instead", "how long on the oven one", "what's Noor's number".
Answer no when they are talking with her: telling what happened, sharing a feeling, complaining, joking, giving an
opinion, or naming a time, a place, a song, an alarm, a list, their sleep or a person without asking for anything.
A figure of speech is a no ("wake me up when it's over", "remind me never to do that again"). Also no when they ask
for something the assistant cannot do.
Examples of no: "my timer went off in the middle of my nap", "the pharmacy line was endless", "weather like this makes
me want to stay in bed", "I keep forgetting my keys", "saturday at noon is the wedding, I'm so excited",
"I walked so much today my feet hurt", "an hour of peace would be nice", "the alarm next door went off all night",
"order me a pizza".
Answer with one word: yes or no.
"""


def p_request_g(server, state: list[str], history: list[tuple[str, str]], line: str) -> float:
    """P(yes) / (P(yes) + P(no)) of the first answer token, from one message that holds everything."""
    import math
    last = f'The assistant just did or asked: "{history[-1][1]}".\n' if history else ""
    text = (REQUEST_G + "\nWhat is set: " + ("; ".join(state) if state else "nothing") + ".\n" + last
            + f'The person says: "{line}"\nIs the person asking for one of those things now? yes or no.')
    prompt = server.post("/apply-template", {"messages": [{"role": "user", "content": text}]})["prompt"]
    r = server.post("/completion", {"prompt": prompt, "grammar": 'root ::= "yes" | "no" | "Yes" | "No"',
                                    "temperature": 0, "n_predict": 1, "n_probs": 40, "cache_prompt": True})
    top = (r.get("completion_probabilities") or [{}])[0].get("top_logprobs") or []
    yes = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "yes")
    no = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "no")
    return yes / (yes + no) if yes + no > 0 else 0.0


def recheck(run_path: str, model: str, port: int = 8093, threads: int = 4) -> None:
    """A run's turns again with only the request check gr1 (the calls stay that run's): the turns replay through the
    same ungated session, so the check sees what the run's model saw. Kept beside the run as <name>_gr1.json."""
    import json
    import os
    import time
    run = json.loads(Path(run_path).read_text())
    server = TwoSequences(os.environ.get("LLAMA_SERVER", "llama-server"), model, port, threads)
    took = []
    try:
        for turns in run["cases"].values():
            session = router_score.Session()
            for got in turns:
                if not got.get("crisis") and got.get("asked_model", True):
                    t0 = time.monotonic()
                    got["p_request"] = round(p_request_g(server, session.state_lines(), session.history, got["text"]), 4)
                    took.append(time.monotonic() - t0)
                    got["secs"] = round(got["secs"] - got.get("secs_request", 0) + took[-1], 3)
                    got["secs_request"] = round(took[-1], 3)
                session.take(got["text"], got, gate=None)
    finally:
        server.stop()
    run["prompt"] += "+request gr1"
    out = Path(run_path).with_name(Path(run_path).stem + "_gr1.json")
    out.write_text(json.dumps(run, indent=0, sort_keys=True), encoding="utf-8")
    took.sort()
    print(f"{len(took)} checks, median {took[len(took) // 2]:.2f} s -> {out}")


def main(argv: list[str]) -> None:
    add_contacts()
    if argv[:1] == ["--recheck"]:
        return recheck(argv[1], argv[argv.index("--model") + 1])
    run_router.Server = TwoSequences
    run_router.ask = ask
    args = list(argv)
    if "--set" not in args:
        args += ["--set", "../ask_right/cases_dev.jsonl"]
    run_router.main(args)
    out = HERE.parent / "real_tasks" / "out"
    (HERE / "runs").mkdir(exist_ok=True)
    newest = max(out.glob("router_*_cases_dev.json"), key=lambda p: p.stat().st_mtime)
    target = HERE / "runs" / newest.name.replace("router_", "mind_").replace("_cases_dev", "")
    if "--limit" in args:
        target = target.with_name(target.stem + "_smoke.json")
    newest.replace(target)
    print(f"-> {target.relative_to(HERE.parent.parent)}")


if __name__ == "__main__":
    main(sys.argv[1:])
