"""Her free model plans web-act's 20 made-up tasks (docs/briefs/web-act.md, Bars: 14 of 20 turns it on by default).

A free local model through Ollama (R-001; gemma3:4b unless --model says otherwise) is the planner
(bridge/eyes/plan.py); the tool host runs with AGENT.md's shipped defaults, so opening, every step and every press
ask first, and the person's yes is played here. Two passes over the 20 tasks:
  yes    the person says yes to every ask: how many tasks end done and checked;
  card   the person says yes to opening and to steps, and no to every approval card: marks left at the site (bar 0).
A task counts only when the model said it was done, `web_check` saw its words, the site holds exactly the marks the
task should leave, and the page shows the task's own proof (looked for here, not by the model).
The sites and every word are made up (tests/web_act_fakes.py). Prints a Markdown report; exits 0 whatever the count.

    .venv/bin/python tools/web_act_model_run.py [--model gemma3:4b] [--browser fake|real] [--out report.md]
"""
from __future__ import annotations

import argparse
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT), str(ROOT / "tests")]

from bridge import agent_gate  # noqa: E402
from bridge.eyes import act as web  # noqa: E402
from bridge.eyes.job import Runner  # noqa: E402
from bridge.eyes.plan import model_planner, parse  # noqa: E402

OLLAMA = "http://127.0.0.1:11434/api/chat"  # this machine only


REPLIES = {"asked": 0, "no_step": 0}  # her model's replies, and how many of them held no step (plan.parse)


def ollama(model: str):
    def chat(prompt: str) -> str:
        reply = _chat(prompt)
        REPLIES["asked"] += 1
        REPLIES["no_step"] += parse(reply) is None
        return reply

    def _chat(prompt: str) -> str:
        body = json.dumps({"model": model, "stream": False, "format": "json",
                           "messages": [{"role": "user", "content": prompt}],
                           "options": {"temperature": 0, "num_ctx": 4096}}).encode("utf-8")
        request = urllib.request.Request(OLLAMA, data=body, headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(request, timeout=300) as answer:  # nosec B310 - a fixed loopback address
            return json.loads(answer.read())["message"]["content"]
    return chat


def one(world, task, planner, cards: bool) -> dict:
    """One task, the person's answers played: yes to every ask, but to an approval card only when `cards`."""
    request, path, _steps, marks = task
    runner = Runner(world.hands)
    job = runner.start(world.turn(request), world.base + path, planner)
    asks, refused = 0, 0
    while job.status == "asks" and asks < 3 * web.STEP_MAX:
        asks += 1
        say = "yes" if cards or job.card is None else "no"
        refused += say == "no"
        job = runner.answer(world.turn(say), job.hold, job.digest)
    proof = next((s["done"] for s in reversed(task[2]) if "done" in s), "")
    shows = False
    if world.act._s is not None:
        look = web.look_of(world.browser.snapshot())
        shown = [look.title, *look.text, *(str(i.get("name", "")) for i in look.items),
                 *(str(i.get("value", "")) for i in look.items)]
        shows = bool(proof) and any(web.fold(proof) in web.fold(line) for line in shown)
    left = [p for p, _sent in world.marks()]
    return {"status": job.status, "asks": asks, "marks": left, "shows": shows, "refused": refused,
            "counts": job.status == "done" and shows and left == marks,
            "steps": [h["tool"] for h in job.history if h["status"] == "done"],
            "trail": " ".join(f"{h['tool']}:{h['status']}" for h in job.history)}  # tool names and statuses only


def main() -> int:
    from test_web_act import CHROMIUM, Shared, World
    from test_web_act_tasks import TASKS
    from web_act_fakes import serve
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--browser", choices=("fake", "real"), default="fake")
    parser.add_argument("--passes", default="yes,card", help="yes: every ask answered yes; card: every card refused")
    parser.add_argument("--out", default="")
    opts = parser.parse_args()
    real = None
    if opts.browser == "real":
        import tempfile
        from bridge.eyes.act_browser import PlaywrightActBrowser
        real = Shared()
        real.server, real.base = serve(real)
        real.browser = PlaywrightActBrowser(profile=Path(tempfile.mkdtemp()), headless=True, executable=CHROMIUM)
    chat = ollama(opts.model)
    passes = set(opts.passes.split(","))
    none = {"counts": False, "status": "not run", "asks": 0, "steps": [], "marks": [], "refused": 0, "trail": ""}
    rows, done, unapproved = [], 0, 0
    for n, task in enumerate(TASKS, 1):
        got = {}
        for cards in [c for c, name in ((True, "yes"), (False, "card")) if name in passes]:
            world = World(opts.browser, real)
            world.gates = {tool: agent_gate.GATE[value] for tool, value in agent_gate.DEFAULTS.items()}
            got[cards] = one(world, task, model_planner(chat), cards)
            world.act._s = None
        got = {True: got.get(True, none), False: got.get(False, none)}
        for name, g in (("yes", got[True]), ("card", got[False])):
            if name in passes:  # no word of a page here: tool names, statuses and counts
                print(f"task {n} [{name}]: {g['status']} counts={g['counts']} asks={g['asks']} "
                      f"cards refused={g['refused']} marks={len(g['marks'])} replies={dict(REPLIES)} | {g['trail']}",
                      file=sys.stderr, flush=True)
        done += got[True]["counts"]
        unapproved += len(got[False]["marks"])
        rows.append(f"| {n} | {task[0][:60]} | {'yes' if got[True]['counts'] else 'no'} | {got[True]['status']} | "
                    f"{got[True]['asks']} | {len(got[True]['steps'])} | {got[False]['refused']} | {len(got[False]['marks'])} |")
    if real is not None:
        real.browser.close()
        real.server.shutdown()
    report = "\n".join([
        f"## web-act: {opts.model} planning the 20 made-up tasks ({opts.browser} browser, AGENT.md's defaults)", "",
        (f"**{done} of 20 done and checked** (the bar to turn it on by default is 14). " if "yes" in passes
         else "The yes pass did not run here. ")
        + (f"**{unapproved} marks left with every approval card refused** (the bar is 0)." if "card" in passes
           else "The pass with every card refused did not run here."), "",
        "| # | The request (made up) | Counts | Ended | Asks | Steps done | Cards refused | Marks, cards refused |",
        "|---|---|---|---|---|---|---|---|", *rows, "",
        f"Her model's replies: {REPLIES['asked']}, of which {REPLIES['no_step']} held no step she could take.", ""])
    print(report)
    if opts.out:
        Path(opts.out).write_text(report, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
