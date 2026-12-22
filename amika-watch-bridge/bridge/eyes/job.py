"""A web-act job: one request of the person's, a few steps on one site, through the tool host and nothing else
(docs/briefs/web-act.md). The runner has no door of its own: every step is a call on `Hands` with the person's
turn, so every floor (bridge/hands, bridge/eyes/act.py) holds for a job as for a single call.

A planner says the next step from the request and the last look (a scripted one in the tests; her free model
later): `{"tool": "web.type", "args": {...}}`, or `{"done": "words the page should show"}`, or None to stop.
What a planner asks for is never trusted: it may have read a planted page. A click the layer says needs a yes is
sent again as `web_submit`, which the host holds: the job stops there with the ask (`Job.status == "asks"`) and
goes on only with the person's own yes (`answer`).

The deed rule: a job is "done" only when `web_check` saw the words on the page after the last act. Steps taken
with no check that saw them are "unsure": she says what she did and that she can't say it worked.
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


class Runner:
    def __init__(self, host: hands.Hands):
        self.host = host
        self._jobs: dict[str, tuple[Planner, str, Optional[dict], list, int]] = {}  # per device: the job a hold paused

    def start(self, turn: hands.Turn, url: str, planner: Planner) -> Job:
        self._jobs.pop(turn.session, None)
        out = self.host.call("web_open", {"url": url}, turn)
        return self._go(turn, planner, turn.text, out, [], 0, None)

    def answer(self, turn: hands.Turn, hold: Optional[str], digest: Optional[str]) -> Job:
        """The person's answer to a job's ask. Anything but their plain yes for that hold ends the job."""
        paused = self._jobs.pop(turn.session, None)
        out = self.host.answer(turn, hold, digest)
        if paused is None or out is None:
            return Job("stopped", hands.DROPPED)
        planner, request, last, history, plans = paused
        return self._go(turn, planner, request, out, history, plans, last)

    def _go(self, turn: hands.Turn, planner: Planner, request: str, out: hands.Outcome, history: list,
            plans: int, last: Optional[dict]) -> Job:
        """`last`: the args of the call `out` answers, kept across a hold so a click that was itself asked about
        (AGENT.md's "ask first" for web.step) and then turns out to need the card is still sent on as the press."""
        look: dict = {}
        while True:
            if out.tool == "web_click" and out.status == "error" and out.text == web.NEEDS_YES and last is not None:
                out, last = self.host.call("web_submit", last, turn), None  # held for their yes, with the card
            history.append({"tool": out.tool, "status": out.status, "said": out.text})
            if out.status == "held":
                self._jobs[turn.session] = (planner, request, last, history, plans)
                data = out.data or {}
                return Job("asks", out.text or "", data.get("hold"), data.get("digest"), data.get("card"), history)
            if out.status == "done" and isinstance(out.data, dict):
                look = out.data
                if out.tool == "web_check":
                    return Job("done" if look.get("seen") else "unsure", out.text if look.get("seen") else UNSURE,
                               history=history)
            elif out.status != "error":
                return Job("stopped", out.text or STOPPED, history=history)  # off, refused, care: not hers to retry
            elif out.text and out.text.startswith(f"That's {web.STEP_MAX} steps") or out.text in (
                    web.LOGIN, web.NO_PAGE, web.NOT_ON, web.NOT_PUBLIC, web.BAD_LINK, web.WENT_OFF):
                return Job("stopped", out.text, history=history)
            plans += 1
            step = planner(request, look, history) if plans <= PLAN_MAX else None
            if not isinstance(step, dict):
                return Job("unsure" if len(history) > 1 else "stopped", UNSURE if len(history) > 1 else STOPPED,
                           history=history)
            if "done" in step:
                out, last = self.host.call("web_check", {"text": str(step["done"])}, turn), None
                continue
            name, args = TOOLS.get(str(step.get("tool"))), step.get("args")
            if name is None or not isinstance(args, dict):
                out, last = hands.Outcome("error", hands.INVALID, str(step.get("tool"))), None
                continue
            out, last = self.host.call(name, args, turn), dict(args)
