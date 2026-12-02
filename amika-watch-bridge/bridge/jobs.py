"""Helper jobs (docs/V15_DESIGN.md section 3; steal list #9, #10, #25 stop/steer, #32, #8 helpers row).

    GET  /jobs                               -> {jobs: [Job], helpers: [Helper], openamika}
    POST /jobs/{server}/{job}/stop           -> {ok, result}
    POST /jobs/{server}/{job}/answer {text}  -> {ok, result}

OpenAmika's job states (brain/f_tools.py: running, waiting_approval, waiting_question, done, failed, stopped) map
onto four: running, waiting (with needs_you), done, failed. `stopped` is shown as failed with error "Stopped." A job
with a `pending` entry is always waiting and needs_you. Task, step, result and error are helper text: cleaned as untrusted.
"""
from __future__ import annotations

from datetime import datetime

from fastapi.responses import JSONResponse

from .features import AppContext
from .logging_setup import log_event
from .openamika_tools import BrainRejected, BrainTools, BrainUnavailable
from .sanitize import clean_untrusted
from .schemas import ActionResult, Helper, Job, JobAnswer, JobsResponse

TEXT_MAX = 160
RESULT_MAX = 500
STOPPED = "Stopped."


def _iso(ts, tz) -> str | None:
    try:
        return datetime.fromtimestamp(float(ts), tz).isoformat(timespec="seconds")
    except (TypeError, ValueError, OverflowError, OSError):
        return None


def map_state(state: str, has_pending: bool) -> str:
    if has_pending or state.startswith("waiting"):
        return "waiting"
    if state == "done":
        return "done"
    if state in ("failed", "stopped"):
        return "failed"
    return "running"


def to_job(raw: dict, tz) -> Job:
    pending = raw.get("pending") or None
    state = map_state(str(raw.get("state") or "running"), bool(pending))
    error = raw.get("error")
    if state == "failed" and not error and raw.get("state") == "stopped":
        error = STOPPED
    question = None
    if pending and pending.get("kind") != "approval":
        question = clean_untrusted(str(pending.get("text") or ""), TEXT_MAX) or None
    result = raw.get("result")
    return Job(id=str(raw["job"]), server=clean_untrusted(str(raw["server"]), 40), task=clean_untrusted(str(raw.get("task") or ""), TEXT_MAX),
               state=state, step=clean_untrusted(str(raw.get("step") or ""), TEXT_MAX), started=_iso(raw.get("started"), tz),
               updated=_iso(raw.get("updated"), tz),
               result=clean_untrusted(result if isinstance(result, str) else (None if result is None else str(result)), RESULT_MAX) or None,
               error=clean_untrusted(str(error), RESULT_MAX) if error else None,
               needs_you=bool(pending) or state == "waiting", question=question)


def _brain_error(exc: Exception) -> tuple[int, ActionResult]:
    if isinstance(exc, BrainRejected):
        if exc.status == 400:
            return 404, ActionResult(ok=False, error="unknown_job")
        return 502, ActionResult(ok=False, error="brain_refused")
    return 502, ActionResult(ok=False, error="openamika_down")


def register(app, ctx: AppContext) -> None:
    if "brain_tools" not in ctx.state:
        from .openamika_tools import make_brain_tools

        ctx.state["brain_tools"] = make_brain_tools(ctx.settings)

    def brain() -> BrainTools:
        return ctx.state["brain_tools"]

    @app.get("/jobs", response_model=JobsResponse, dependencies=ctx.authed)
    async def get_jobs():
        tz = ctx.now().tzinfo
        try:
            status = await brain().status()
        except BrainUnavailable:
            log_event(ctx.logger, "jobs", event="jobs", openamika="down")
            return JobsResponse(jobs=[], helpers=[], openamika="down")
        jobs = [to_job(j, tz) for j in status["jobs"]]
        helpers = [Helper(name=clean_untrusted(name, 40), enabled=s["enabled"], connected=s["connected"], kind=s["kind"])
                   for name, s in sorted(status["servers"].items()) if s["kind"] == "agent"]
        log_event(ctx.logger, "jobs", event="jobs", count=len(jobs))
        return JobsResponse(jobs=jobs, helpers=helpers, openamika="mock" if brain().mode == "mock" else "up")

    async def act(server: str, job: str, action: str, text: str = ""):
        try:
            doc = await brain().job_action(server, job, action, text)
            status, result = 200, ActionResult(ok=bool(doc.get("ok", True)), result=clean_untrusted(doc.get("result"), RESULT_MAX))
        except (BrainUnavailable, BrainRejected) as exc:
            status, result = _brain_error(exc)
        log_event(ctx.logger, "job action", event="job", action=action, status=status, error_kind=result.error or None)
        return JSONResponse(result.model_dump(), status_code=status)

    @app.post("/jobs/{server}/{job}/stop", response_model=ActionResult, dependencies=ctx.authed)
    async def stop(server: str, job: str):
        return await act(server, job, "stop")

    @app.post("/jobs/{server}/{job}/answer", response_model=ActionResult, dependencies=ctx.authed)
    async def answer(server: str, job: str, body: JobAnswer):
        return await act(server, job, "answer", body.text.strip())
