"""Helper jobs (docs/V15_DESIGN.md section 3; steal list #9, #10, #25 stop/steer, #32, #8 helpers row).

    GET  /jobs                               -> {jobs: [Job], helpers: [Helper], openamika}
    POST /jobs/{server}/{job}/stop           -> {ok, result}
    POST /jobs/{server}/{job}/answer {text}  -> {ok, result}
    POST /jobs/stop   {server, job}          -> {ok, result}   (names in the body: any "/" or "%" in them survives)
    POST /jobs/answer {server, job, text}    -> {ok, result}

`server` may be the name as /jobs shows it (cleaned, cut to 40): the Bridge maps it back to the brain's exact name
before it acts, since OpenAmika matches server names exactly (review N7).

OpenAmika's job states (brain/f_tools.py: running, waiting_approval, waiting_question, done, failed, stopped) map
onto four: running, waiting (with needs_you), done, failed. `stopped` is shown as failed with error "Stopped." A job
with a `pending` entry is always waiting and needs_you. Task, step, result and error are helper text: cleaned as untrusted.
"""
from __future__ import annotations

from datetime import datetime

from fastapi.responses import JSONResponse

from . import agent_gate
from .features import AppContext
from .logging_setup import log_event
from .openamika_tools import BrainRejected, BrainTools, BrainUnavailable
from .sanitize import clean_untrusted
from .schemas import ActionResult, Helper, Job, JobAction, JobAnswer, JobsResponse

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
    return Job(id=str(raw["job"]), server=shown_server(str(raw["server"])), task=clean_untrusted(str(raw.get("task") or ""), TEXT_MAX),
               state=state, step=clean_untrusted(str(raw.get("step") or ""), TEXT_MAX), started=_iso(raw.get("started"), tz),
               updated=_iso(raw.get("updated"), tz),
               result=clean_untrusted(_result_text(result), RESULT_MAX) or None,
               error=clean_untrusted(str(error), RESULT_MAX) if error else None,
               needs_you=bool(pending) or state == "waiting", question=question)


def _result_text(result) -> str | None:
    """Text or a number only: a dict or list is never str()-ed through, it could hold the brain's config (RT-07)."""
    if isinstance(result, str):
        return result
    if isinstance(result, (int, float)) and not isinstance(result, bool):
        return str(result)
    return None


def shown_server(name: str) -> str:
    return clean_untrusted(name, 40)


def _brain_error(exc: Exception) -> tuple[int, ActionResult]:
    if isinstance(exc, BrainRejected):
        if exc.status == 400 and "unknown" in exc.error.lower():  # 'Unknown job.'; other 400s are not "gone" (review N4)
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

    async def exact_server(server: str, job: str) -> str:
        """The brain's own server name for this job: exact if it matches, else the one shown cleaned (review N7)."""
        try:
            jobs = (await brain().status())["jobs"]
        except BrainUnavailable:
            return server
        if any(str(j["server"]) == server and str(j["job"]) == job for j in jobs):
            return server
        shown = [str(j["server"]) for j in jobs if str(j["job"]) == job and shown_server(str(j["server"])) == server]
        return shown[0] if len(shown) == 1 else server

    async def act(server: str, job: str, action: str, text: str = ""):
        if action == "answer" and agent_gate.gate(ctx.state, "openamika.jobs") == "refuse":
            # AGENT.md: helper jobs off, an answer moves no job on (stopping one stays possible)
            return JSONResponse(ActionResult(ok=False, error=agent_gate.TOOL_OFF).model_dump(), status_code=403)
        if action == "answer" and not text.strip():
            result = ActionResult(ok=False, error="empty_answer")  # review N4: say so, not "unknown_job"
            log_event(ctx.logger, "job action", event="job", action=action, status=422, error_kind=result.error)
            return JSONResponse(result.model_dump(), status_code=422)
        try:
            server = await exact_server(server, job)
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

    # Names in the body (review N8): Starlette decodes %2F before routing, so a "/" in a path segment never arrives.
    @app.post("/jobs/stop", response_model=ActionResult, dependencies=ctx.authed)
    async def stop_by_body(body: JobAction):
        return await act(body.server, body.job, "stop")

    @app.post("/jobs/answer", response_model=ActionResult, dependencies=ctx.authed)
    async def answer_by_body(body: JobAction):
        return await act(body.server, body.job, "answer", body.text.strip())
