"""The brain's server-side control client: parked tool calls and helper jobs (docs/V15_DESIGN.md sections 0, 2, 3).

OpenAmika's control routes (`brain/f_tools.py`, commit eaf2a641) accept only server-side calls: no `Origin` header and
`X-Build-F-Action: <action>`. The Bridge calls the brain directly at OPENAMIKA_BRAIN_URL as a server, the way the speech
gateway does. It never fakes an `Origin`.

`GET /api/build_f/tools` also returns `config` (the raw tools.json, which holds helper API keys) and `log` (tool
arguments). `filter_status` keeps only `pending`, `jobs`, server names with `enabled`/`connected`/`kind`, and
`relay_queue`; everything else is dropped right here, before any other Bridge code sees the payload.
"""
from __future__ import annotations

import time
from typing import Any, Protocol

import httpx

from .features import AppContext

ACTION_HEADER = "X-Build-F-Action"
STATUS_PATH = "/api/build_f/tools"
APPROVE_PATH = "/api/build_f/tools/approve"
DISMISS_PATH = "/api/build_f/tools/dismiss"
JOB_PATH = "/api/build_f/tools/job"

_PENDING_KEYS = ("id", "ts", "server", "tool", "arguments")
_JOB_KEYS = ("server", "job", "task", "state", "step", "pending", "started", "updated", "result", "error")
_JOB_PENDING_KEYS = ("id", "kind", "text")


class BrainUnavailable(Exception):
    """The brain could not be reached, or answered with something that is not its control API."""


class BrainRejected(Exception):
    """The brain answered, and said no (unknown id, IoT statement not accepted, refused)."""

    def __init__(self, status: int, error: str):
        super().__init__(error)
        self.status = status
        self.error = error


def _list(value: Any) -> list:
    return value if isinstance(value, list) else []


def is_status_shaped(raw: Any) -> bool:
    """The brain's tools status, or something else answering at that URL (then the brain counts as down)."""
    return (isinstance(raw, dict) and isinstance(raw.get("pending", []), list) and isinstance(raw.get("jobs", []), list)
            and isinstance(raw.get("servers", {}), dict))


def _pick(doc: Any, keys: tuple[str, ...]) -> dict:
    return {k: doc.get(k) for k in keys} if isinstance(doc, dict) else {}


def filter_status(raw: Any) -> dict:
    """The only parts of the brain's status the Bridge keeps. `config`, `log`, `dialogue`, server targets, env and
    everything else are dropped (they hold helper API keys and tool arguments)."""
    raw = raw if isinstance(raw, dict) else {}
    pending = [_pick(p, _PENDING_KEYS) for p in _list(raw.get("pending")) if isinstance(p, dict) and p.get("id")]
    jobs = []
    for job in _list(raw.get("jobs")):
        if not isinstance(job, dict) or not job.get("job") or not job.get("server"):
            continue
        kept = _pick(job, _JOB_KEYS)
        kept["pending"] = _pick(job.get("pending"), _JOB_PENDING_KEYS) or None
        jobs.append(kept)
    servers = {}
    for name, server in (raw.get("servers") if isinstance(raw.get("servers"), dict) else {}).items():
        if isinstance(server, dict):
            servers[str(name)] = {"enabled": bool(server.get("enabled")), "connected": bool(server.get("connected")),
                                  "kind": "agent" if server.get("kind") == "agent" else "mcp"}
    queue = raw.get("relay_queue")
    return {"pending": pending, "jobs": jobs, "servers": servers, "relay_queue": queue if isinstance(queue, int) else 0}


class BrainTools(Protocol):
    mode: str

    async def status(self) -> dict:
        """filter_status(...) of the brain's tools status. Raises BrainUnavailable."""
        ...

    async def approve_call(self, pending_id: str) -> dict: ...

    async def dismiss_call(self, pending_id: str) -> dict: ...

    async def answer_job_approval(self, server: str, job: str, approved: bool, text: str = "") -> dict: ...

    async def job_action(self, server: str, job: str, action: str, text: str = "") -> dict: ...


class HttpBrainTools:
    """The live client. `transport` lets tests swap in httpx.MockTransport (no network)."""

    mode = "live"

    def __init__(self, brain_url: str, timeout: float = 10.0, transport: httpx.AsyncBaseTransport | None = None):
        self.brain_url = brain_url.rstrip("/")
        self.timeout = timeout
        self.transport = transport

    def _client(self) -> httpx.AsyncClient:
        # No Origin header, ever: the brain refuses browser-originated control calls.
        return httpx.AsyncClient(base_url=self.brain_url, timeout=self.timeout, transport=self.transport)

    async def status(self) -> dict:
        try:
            async with self._client() as client:
                response = await client.get(STATUS_PATH)
            response.raise_for_status()
            raw = response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise BrainUnavailable(type(exc).__name__) from None
        if not is_status_shaped(raw):
            raise BrainUnavailable("not_tools_status")  # review N6: shown as openamika "down", not a 500
        return filter_status(raw)

    async def _post(self, path: str, action: str, body: dict) -> dict:
        try:
            async with self._client() as client:
                response = await client.post(path, json=body, headers={ACTION_HEADER: action})
            doc = response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise BrainUnavailable(type(exc).__name__) from None
        if not isinstance(doc, dict):
            raise BrainUnavailable("not_json_object")
        if response.status_code >= 400 or doc.get("ok") is False:
            raise BrainRejected(response.status_code, str(doc.get("code") or doc.get("error") or "rejected"))
        # Only the outcome goes back; the brain's `job` echo and anything else is dropped. `is_error`: an approved
        # call ran, and the tool itself failed (review N5).
        return {"ok": bool(doc.get("ok", True)), "result": str(doc.get("result") or ""), "is_error": doc.get("is_error") is True}

    async def approve_call(self, pending_id: str) -> dict:
        return await self._post(APPROVE_PATH, "tools-approve", {"id": pending_id})

    async def dismiss_call(self, pending_id: str) -> dict:
        return await self._post(DISMISS_PATH, "tools-dismiss", {"id": pending_id})

    async def answer_job_approval(self, server: str, job: str, approved: bool, text: str = "") -> dict:
        return await self._post(APPROVE_PATH, "tools-approve", {"server": server, "job": job, "approved": approved, "text": text})

    async def job_action(self, server: str, job: str, action: str, text: str = "") -> dict:
        body = {"server": server, "job": job, "action": action}
        if text:
            body["text"] = text
        return await self._post(JOB_PATH, "tools-job", body)


class MockBrainTools:
    """Seeded demo state for OPENAMIKA_MODE=mock, so the apps can show every approval and job state (M1/M2 style)."""

    mode = "mock"

    def __init__(self, now: float | None = None):
        t = now if now is not None else time.time()
        self.pending = [{"id": "mock01", "ts": t - 120, "server": "gmail", "tool": "send_email",
                         "arguments": {"to": "sam@example.com", "subject": "Dinner", "body": "7 works for me."}}]
        self.jobs = [
            {"server": "hermes", "job": "j-run", "task": "Find three quiet cafes near the office", "state": "running",
             "step": "Reading reviews", "pending": None, "started": t - 300, "updated": t - 10, "result": None, "error": None},
            {"server": "hermes", "job": "j-ok", "task": "Book a table for two at 7pm", "state": "waiting_approval",
             "step": "Ready to book", "pending": {"id": "ap1", "kind": "approval", "text": "Book Luigi's, 7pm, 2 people?"},
             "started": t - 600, "updated": t - 30, "result": None, "error": None},
            {"server": "nanomuse", "job": "j-done", "task": "Summarise today's notes", "state": "done", "step": "",
             "pending": None, "started": t - 3600, "updated": t - 3000, "result": "Three notes: groceries, call mom, gym.", "error": None},
            {"server": "hermes", "job": "j-fail", "task": "Check the train times", "state": "failed", "step": "",
             "pending": None, "started": t - 7200, "updated": t - 7000, "result": None, "error": "The site did not answer."},
        ]

    async def status(self) -> dict:
        return filter_status({"pending": self.pending, "jobs": self.jobs, "relay_queue": 0,
                              "servers": {"hermes": {"enabled": True, "connected": True, "kind": "agent"},
                                          "nanomuse": {"enabled": True, "connected": False, "kind": "agent"},
                                          "gmail": {"enabled": True, "connected": True, "kind": "mcp"}}})

    def _job(self, server: str, job: str) -> dict:
        for record in self.jobs:
            if record["server"] == server and record["job"] == job:
                return record
        raise BrainRejected(400, "Unknown job.")

    async def approve_call(self, pending_id: str) -> dict:
        return self._take(pending_id, "done (mock)")

    async def dismiss_call(self, pending_id: str) -> dict:
        return self._take(pending_id, "")

    def _take(self, pending_id: str, result: str) -> dict:
        before = len(self.pending)
        self.pending = [p for p in self.pending if p["id"] != pending_id]
        if len(self.pending) == before:
            raise BrainRejected(400, "Unknown or already-handled pending call.")
        return {"ok": True, "result": result}

    async def answer_job_approval(self, server: str, job: str, approved: bool, text: str = "") -> dict:
        record = self._job(server, job)
        record.update(pending=None, state="running" if approved else "stopped", updated=time.time())
        return {"ok": True, "result": "approved (mock)" if approved else "denied (mock)"}

    async def job_action(self, server: str, job: str, action: str, text: str = "") -> dict:
        record = self._job(server, job)
        if action == "stop":
            record.update(state="stopped", pending=None, updated=time.time())
            return {"ok": True, "result": "stopped (mock)"}
        record.update(pending=None, state="running", updated=time.time())
        return {"ok": True, "result": "answered (mock)"}


def make_brain_tools(settings) -> BrainTools:
    if settings.openamika_mode == "mock":
        return MockBrainTools()
    return HttpBrainTools(settings.openamika_brain_url)


def register(app, ctx: AppContext) -> None:
    """Puts the shared brain client in ctx.state["brain_tools"] (a test or another feature may have set one first)."""
    ctx.state.setdefault("brain_tools", make_brain_tools(ctx.settings))
