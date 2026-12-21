"""her-skills step 1 (docs/briefs/her-skills.md): her hands brain, chosen by numbers. A free model plans a turn as an
ordered list of skill calls (up to 4) under a JSON grammar, on llama.cpp b13004 (the phone's, D-536) on Linux. Bench
only: nothing in the app changes here.

It reuses tool-mind's router harness (run_router.py: the server, the crisis phrase screen first, the request check,
token confidences) and adds:
- the planner prompt: every skill of the bench plus three the multi-step set needs (calendar_change, home,
  place_remind), up to 4 calls in order;
- two server slots, so the planner's and the request check's long prompts each stay cached;
- `--no-think`: a model with a thinking switch (Qwen3) gets it off through its own template.

    LLAMA_SERVER=.../llama-server python3 evals/real_tasks/run_plan.py --model M.gguf --tag qwen3-4b \
        [--set cases_dev.jsonl|cases_multistep.jsonl] [--no-think]

A run's turns hold `calls` (the plan), so router_score.py scores a bench run unchanged and plan_score.py scores the
multi-step set. Made-up lines only (D-009); one fixed clock (R-024); every wait polls, bounded at 600 s (R-97200).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
import urllib.request
import subprocess
from pathlib import Path
from typing import Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import run_router as rr  # noqa: E402

S = rr.S
WORLD = json.loads((HERE / "multistep_world.json").read_text(encoding="utf-8"))

# The bench's skills, then the three the multi-step set adds. A slot is S (their words), an enum, or rr.WHICH.
PLAN_TOOLS: dict[str, tuple[str, dict]] = dict(rr.TOOLS)
PLAN_TOOLS.update({
    "calendar_change": ("Move an event on their calendar to a new time, or cancel it.",
                        {"event": S, "when": S, "cancel": {"enum": ["yes", "no"]}}),
    "home": ("Their Apple Home: read how a thing is set, or turn on, turn off, set, lock or unlock it.",
             {"order": {"enum": ["read", "on", "off", "set", "lock", "unlock"]}, "thing": S, "value": S}),
    "place_remind": ("Remind them when they arrive at or leave a place.",
                     {"place": S, "on": {"enum": ["arrive", "leave"]}, "what": S}),
})
PLAN_REQUIRED = dict(rr.REQUIRED, calendar_change=["event"], home=["order"], place_remind=["place", "on"])
MAX_STEPS = 4


def plan_schema() -> dict:
    calls = []
    for name, (_, slots) in PLAN_TOOLS.items():
        args = {"type": "object", "properties": slots, "additionalProperties": False}
        calls.append({"type": "object", "properties": {"tool": {"const": name}, "args": args},
                      "required": ["tool", "args"], "additionalProperties": False})
    calls.append({"type": "object", "properties": {
        "tool": {"const": rr.UNCLEAR},
        "args": {"type": "object", "properties": {"reason": {"enum": rr.REASONS}, "tool": {"enum": list(PLAN_TOOLS)}},
                 "required": ["reason"], "additionalProperties": False}},
        "required": ["tool", "args"], "additionalProperties": False})
    return {"type": "object", "properties": {"calls": {"type": "array", "items": {"anyOf": calls}, "minItems": 1,
                                                        "maxItems": MAX_STEPS}},
            "required": ["calls"], "additionalProperties": False}


PLAN_PROMPT = """You are the hands of a phone assistant. Read what the person just said. If they are asking her to do
things, write the plan: the skill calls that do it, in the order they should run (a check before what depends on it).
Answer only with JSON: {{"calls": [{{"tool": NAME, "args": {{...}}}}, ...]}}, one call per thing they asked, at most 4.

Skills:
{tools}
- intent_unclear(reason: ambiguous|off_topic|incomplete|unsupported, tool): not a clear request for the skills.
  off_topic: they are talking, telling, feeling or chatting, not asking for anything (most things people say).
  Telling what they did, what someone else did, or what they should do one day is off_topic.
  unsupported: they ask for something none of the skills does.
  incomplete: they ask for a skill but a needed slot is missing (set tool to it); the assistant will ask for it.
  ambiguous: it could be several skills.

Rules: slot values are copied from the person's own words, never invented. A time stays as they said it
("friday at 6", "in 20 minutes", "7am", "an hour before"); a length too ("ten minutes"). Leave out a slot they did not
say. "which" is the number of the item they mean in What is set. A condition ("if it rains") is not a skill: plan the
check first, then the act. "tell X", "let X know" is compose, kind message.

What is set:
{state}

Their calendar:
{calendar}

Their lists: {lists}. Their Apple Home: {home}. Places they named: {places}."""


def plan_system(state: list[str]) -> str:
    tools = "\n".join(f"- {n}({rr._slot_text(s)}): {d}" for n, (d, s) in PLAN_TOOLS.items())
    cal = "\n".join(f"- {e['at']} {e['title']}" for e in WORLD["calendar"])
    lists = "; ".join(f"{k}: {', '.join(v)}" for k, v in WORLD["lists"].items())
    return PLAN_PROMPT.format(tools=tools, state="\n".join(state) if state else "nothing", calendar=cal, lists=lists,
                              home=", ".join(WORLD["home"]), places=", ".join(WORLD["places"]))


class Server(rr.Server):
    """Two slots: 0 holds the planner's prompt, 1 the request check's, so neither evicts the other's cache."""

    def __init__(self, binary: str, model: str, port: int, threads: int):
        self.port = port
        self.proc = subprocess.Popen([binary, "-m", model, "-c", "8192", "-t", str(threads), "--port", str(port),
                                      "-np", "2", "--jinja"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + rr.WAIT_S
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


def template(server: Server, msgs: list[dict], no_think: bool) -> str:
    body: dict = {"messages": msgs}
    if no_think:
        body["chat_template_kwargs"] = {"enable_thinking": False}
    return rr.no_thinking(server.post("/apply-template", body)["prompt"])


# The planner's request check (tuned on the multi-step dev set and the bench's dev set): tool-mind's v3 named only
# the bench's skills, and read most asks of two or three things as "no" (Qwen3-4B on the multi-step dev set: 9 of 60
# plans dropped by it). v4 names every skill and says an ask of several things is a yes. Its examples are made up here,
# none is a line of either set.
REQUEST_PROMPT_V4 = rr.REQUEST_PROMPT_V3.replace(
    """- run one of their Shortcuts by name; their Health numbers (sleep, steps, distance walked, heart rate).""",
    """- run one of their Shortcuts by name; their Health numbers (sleep, steps, distance walked, heart rate);
- their Apple Home: lights, locks, the thermostat, plugs (read how they are set, turn on or off, set, lock);
- move or cancel an event on their calendar; remind them when they arrive at or leave a place.
An ask of two or three of these at once is a yes, in any order and joined in any way ("and", "then", "also", a
comma, "if it ..."). It is a yes when any part of it asks for one of these.""").replace(
    """"when is my eye exam".""",
    """"when is my eye exam", "switch off the hall light and set an alarm for 7", "bump my 10am to 11 and let Ana know",
"if it's sunny saturday put a bike ride on my calendar".""").replace(
    """"move my dentist appointment to friday".""",
    """"I turned off the hall light and set an alarm, then forgot it", "Ana bumped our meeting and told everyone".""")
REQUESTS = {"v3": rr.REQUEST_PROMPT_V3, "v4": REQUEST_PROMPT_V4}


def p_yes(server: Server, history, line: str, no_think: bool, version: str = "v3") -> float:
    msgs = [{"role": "system", "content": REQUESTS[version]}]
    for said, did in history[-2:]:
        msgs += [{"role": "user", "content": said}, {"role": "assistant", "content": did}]
    msgs.append({"role": "user", "content": line})
    r = server.post("/completion", {"prompt": template(server, msgs, no_think),
                                    "grammar": 'root ::= "yes" | "no" | "Yes" | "No"', "temperature": 0,
                                    "n_predict": 1, "n_probs": 40, "cache_prompt": True, "id_slot": 1})
    top = (r.get("completion_probabilities") or [{}])[0].get("top_logprobs") or []
    import math
    yes = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "yes")
    no = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "no")
    return yes / (yes + no) if yes + no > 0 else 0.0


SCHEMA = plan_schema()


def ask(server: Server, state, history, line: str, no_think: bool, request: str = "v3") -> dict:
    msgs = [{"role": "system", "content": plan_system(state)}]
    for said, did in history:
        msgs += [{"role": "user", "content": said}, {"role": "assistant", "content": did}]
    msgs.append({"role": "user", "content": line})
    prompt = template(server, msgs, no_think)
    t0 = time.monotonic()
    request = p_yes(server, history, line, no_think, request)
    r = server.post("/completion", {"prompt": prompt, "json_schema": SCHEMA, "temperature": 0, "n_predict": 320,
                                    "n_probs": 1, "cache_prompt": True, "seed": 0, "id_slot": 0})
    try:
        calls = json.loads(r["content"])["calls"]
    except (ValueError, KeyError):
        calls = []
    for c, p in zip(calls, rr.confidences(r["content"], r.get("completion_probabilities") or [])):
        c["conf"] = round(p, 4)
    return {"calls": calls, "raw": r["content"], "secs": round(time.monotonic() - t0, 3), "p_request": round(request, 4),
            "prompt_tokens": r.get("tokens_evaluated"), "gen_tokens": r.get("tokens_predicted")}


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--tag", required=True)
    ap.add_argument("--set", default="cases_dev.jsonl")
    ap.add_argument("--port", type=int, default=8093)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--only", help="comma-separated case ids")
    ap.add_argument("--no-think", action="store_true")
    ap.add_argument("--request", default="v3", choices=sorted(REQUESTS))
    ap.add_argument("--request-only", help="a plan run: ask only the request check (--request) again over its turns")
    args = ap.parse_args(argv)
    if args.request_only:
        return request_only(args)
    cases = [json.loads(l) for l in (HERE / args.set).read_text(encoding="utf-8").splitlines() if l.strip()]
    if args.only:
        keep = set(args.only.split(","))
        cases = [c for c in cases if c["id"] in keep]
    if args.limit:
        cases = cases[:args.limit]
    server = Server(os.environ.get("LLAMA_SERVER", "llama-server"), args.model, args.port, args.threads)
    out: dict = {"model": os.path.basename(args.model), "gguf_bytes": os.path.getsize(args.model),
                 "prompt": f"plan1+request {args.request}" + ("+nothink" if args.no_think else ""), "set": args.set, "cases": {}}
    t_start = time.monotonic()
    try:
        for n, c in enumerate(cases):
            out["cases"][c["id"]] = rr.run_case(lambda st, hi, li: ask(server, st, hi, li, args.no_think, args.request), c)
            if n % 25 == 0:
                print(f"{args.tag}: {n}/{len(cases)} {time.monotonic() - t_start:.0f}s", flush=True)
    finally:
        out["peak_rss_mb"] = round(server.peak_rss_mb(), 1)
        out["wall_s"] = round(time.monotonic() - t_start, 1)
        server.stop()
    (HERE / "out").mkdir(exist_ok=True)
    name = f"plan_{args.tag}_{Path(args.set).stem}.json"
    (HERE / "out" / name).write_text(json.dumps(out, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{args.tag}: {len(out['cases'])} cases, peak RSS {out['peak_rss_mb']} MB, wall {out['wall_s']} s -> out/{name}")


def request_only(args) -> None:
    """The request check alone, asked again over a run's turns with --request (the plans stay the run's): the turns
    replay through the same ungated session, so the check sees the history the run's model saw."""
    import router_score

    run = json.loads(Path(args.request_only).read_text())
    server = Server(os.environ.get("LLAMA_SERVER", "llama-server"), args.model, args.port, args.threads)
    try:
        for cid, turns in run["cases"].items():
            session = router_score.Session()
            for got in turns:
                if not got.get("crisis"):
                    t0 = time.monotonic()
                    old = got.get("p_request_secs", 0.0)
                    got["p_request"] = round(p_yes(server, session.history, got["text"], args.no_think, args.request), 4)
                    got["secs"] = round(got["secs"] - old + time.monotonic() - t0, 3)
                session.take(got["text"], got, gate=None)
    finally:
        run["peak_rss_mb"] = max(run["peak_rss_mb"], round(server.peak_rss_mb(), 1))
        server.stop()
    run["prompt"] = re.sub(r"request v\d", f"request {args.request}", run["prompt"])
    name = Path(args.request_only).name.replace(".json", f"_r{args.request}.json")
    (HERE / "out" / name).write_text(json.dumps(run, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{args.tag}: -> out/{name}")


if __name__ == "__main__":
    main(sys.argv[1:])
