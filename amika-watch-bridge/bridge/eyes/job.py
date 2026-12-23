"""A web-act job: one request of the person's, a few steps on one site, through the tool host and nothing else
(docs/briefs/web-act.md). The runner has no door of its own: every step is a call on `Hands` with the person's
turn, so every floor (bridge/hands, bridge/eyes/act.py) holds for a job as for a single call.

A planner says the next step from the request and the last look (a scripted one in the tests; her free model
later): `{"tool": "web.type", "args": {...}}`, or `{"done": "words the page should show"}`, or None to stop.
What a planner asks for is never trusted: it may have read a planted page. A click the layer says needs a yes is
sent again as `web_submit`, which the host holds: the job stops there with the ask (`Job.status == "asks"`) and
goes on only with the person's own yes (`answer`).

The deed rule: a job is "done" only when the page was read after the last act and showed it: `web_check` saw the
planner's words, or the job's own `check` (given by whoever started it: a function of the look) passed. Steps
taken with neither are "unsure": she says what she did and that she can't say it worked.

The runner, not the planner, decides when a job is over. After an approved press has run the job's check runs, and
the job is done if it passes. When the planner gives no next step, or the same step twice running, the page is
read once more and the check decides between "done" and "unsure". A step that does not fit its tool's schema goes
back to the planner once, with what was wrong; a second one running ends the job the same way.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Callable, Optional

from .. import hands
from . import act as web

Planner = Callable[[str, dict, list], Optional[dict]]
TOOLS = {"web.look": "web_look", "web.click": "web_click", "web.type": "web_type", "web.pick": "web_pick",
         "web.back": "web_back", "web.submit": "web_submit", "web.check": "web_check"}
PLAN_MAX = 2 * web.STEP_MAX  # the planner's turns in one job, refused ones counted: no loop outlives it
UNSURE = "I did the steps, but I can't see on the page that it worked, so I won't say it's done."
STOPPED = "I've stopped there."


@dataclass
class Job:
    """Where a job stands. "done": the page showed it. "asks": a held call waits for the person's yes (`hold`,
    `digest`, `card`). "unsure": steps taken, not seen to work. "stopped": she could not go on (`said` says why)."""
    status: str
    said: str
    hold: Optional[str] = None
    digest: Optional[str] = None
    card: Optional[dict] = None
    history: list = field(default_factory=list)


Check = Callable[[dict], bool]  # the job's own check: the look after an act -> does the page show it is done


@dataclass
class _Run:
    planner: Planner
    request: str
    check: Optional[Check] = None
    history: list = field(default_factory=list)
    plans: int = 0
    last: Optional[dict] = None  # the args of the call an outcome answers, kept across a hold
    prev: Optional[dict] = None  # the step before this one: the same step twice running ends the job
    retried: bool = False  # the step before this one did not fit its schema and went back to the planner


class Runner:
    def __init__(self, host: hands.Hands):
        self.host = host
        self._jobs: dict[str, _Run] = {}  # per device: the job a hold paused

    def start(self, turn: hands.Turn, url: str, planner: Planner, check: Optional[Check] = None) -> Job:
        self._jobs.pop(turn.session, None)
        out = self.host.call("web_open", {"url": url}, turn)
        return self._go(turn, _Run(planner, turn.text, check), out)

    def answer(self, turn: hands.Turn, hold: Optional[str], digest: Optional[str]) -> Job:
        """The person's answer to a job's ask. Anything but their plain yes for that hold ends the job."""
        run = self._jobs.pop(turn.session, None)
        out = self.host.answer(turn, hold, digest)
        if run is None or out is None:
            return Job("stopped", hands.DROPPED)
        return self._go(turn, run, out)

    def _fits(self, step: dict) -> Optional[str]:
        """None when `step` fits its tool's schema, else what is wrong, in words for the planner (no value echoed)."""
        name, args = TOOLS.get(str(step.get("tool"))), step.get("args")
        tool = self.host.registry.get(name) if name else None
        if tool is None:
            return "That is not a step. Use web.click, web.type, web.pick, web.back or done."
        if not isinstance(args, dict):
            return "The step's arguments should be an object."
        wrong = hands.check_args(tool.input_schema, hands.clean(dict(args)))
        return None if wrong is None else f"That step does not fit: {wrong}."

    def _over(self, turn: hands.Turn, run: _Run) -> Job:
        """The runner's own end of a job: the page read once more, and the job's check, if it has one, decides."""
        acted = len(run.history) > 1
        if run.check is not None and any(h["status"] == "done" for h in run.history):
            out = self.host.call("web_look", {}, turn)
            run.history.append({"tool": out.tool, "status": out.status, "said": out.text})
            if out.status == "done" and isinstance(out.data, dict) and run.check(out.data):
                return Job("done", web.SEEN, history=run.history)
        return Job("unsure" if acted else "stopped", UNSURE if acted else STOPPED, history=run.history)

    def _go(self, turn: hands.Turn, run: _Run, out: hands.Outcome) -> Job:
        look: dict = {}
        history = run.history
        while True:
            if (out.tool == "web_click" and out.status == "error" and out.text == web.NEEDS_YES
                    and run.last is not None):
                out, run.last = self.host.call("web_submit", run.last, turn), None  # held for their yes, with the card
            history.append({"tool": out.tool, "status": out.status, "said": out.text})
            if out.status == "held":
                self._jobs[turn.session] = run
                data = out.data or {}
                return Job("asks", out.text or "", data.get("hold"), data.get("digest"), data.get("card"), history)
            if out.status == "done" and isinstance(out.data, dict):
                look = out.data
                if out.tool == "web_check":
                    seen = run.check(look) if run.check is not None else bool(look.get("seen"))
                    return Job("done" if seen else "unsure", out.text if seen else UNSURE, history=history)
                if out.tool == "web_submit" and run.check is not None and run.check(look):
                    return Job("done", web.SEEN, history=history)  # an approved press ran, and the page shows it
            elif out.status not in ("error", "invalid"):
                return Job("stopped", out.text or STOPPED, history=history)  # off, refused, care: not hers to retry
            elif out.text and out.text.startswith(f"That's {web.STEP_MAX} steps") or out.text in (
                    web.LOGIN, web.NO_PAGE, web.NOT_ON, web.NOT_PUBLIC, web.BAD_LINK, web.WENT_OFF):
                return Job("stopped", out.text, history=history)
            while True:  # the planner's next step; one that does not fit goes back to it once
                run.plans += 1
                step = run.planner(run.request, look, history) if run.plans <= PLAN_MAX else None
                if not isinstance(step, dict):
                    return self._over(turn, run)
                wrong = None if "done" in step else self._fits(step)
                if wrong is None:
                    run.retried = False
                    break
                history.append({"tool": str(step.get("tool")), "status": "invalid", "said": wrong})
                if run.retried:
                    return self._over(turn, run)
                run.retried = True
            if "done" in step:
                out, run.last = self.host.call("web_check", {"text": str(step["done"])}, turn), None
                continue
            if step == run.prev:
                return self._over(turn, run)  # the same step twice running: she has nothing new to do
            run.prev = step
            args = step["args"]
            out, run.last = self.host.call(TOOLS[str(step["tool"])], args, turn), dict(args)
