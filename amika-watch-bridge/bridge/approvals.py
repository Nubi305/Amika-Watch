"""Approvals inbox (docs/V15_DESIGN.md section 2; steal list #3, #27).

    GET  /approvals                                   -> {approvals: [Approval], openamika}
    POST /approvals/{id} {decision: approve|deny, text?} -> {ok, result}

Three sources, one list:
- `openamika_call`: a parked confirm-policy tool call (`pending`). Approve = brain /tools/approve {id}; deny = /tools/dismiss {id}.
- `openamika_job`: a helper job whose `pending` is an approval. Approve or deny = brain /tools/approve {server, job, approved}.
- `bridge`: an action made by the Bridge itself (ids `br-...`), stored in bridge.db with a handler per kind.

Never auto-approve: nothing here acts without a POST carrying the user's decision. A decision on an unknown or
expired id is 404. Titles and details come from tool arguments and helper text, so they are cleaned as untrusted.
"""
from __future__ import annotations

import json
import logging
import re
import secrets
from datetime import datetime, timedelta
from typing import Awaitable, Callable

from fastapi.responses import JSONResponse

from .features import AppContext
from .logging_setup import log_event
from .openamika_tools import BrainRejected, BrainTools, BrainUnavailable
from .sanitize import clean_untrusted
from .schemas import ActionResult, Approval, ApprovalDecision, ApprovalsResponse
from .storage import StoreSpec

DETAIL_MAX = 160
RESULT_MAX = 500
BRIDGE_TTL_S = 3600
KEEP_DECIDED = timedelta(hours=24)  # payloads may hold a reply's text: never past 24 h (spec 16.8, 20.2)
_UNSAFE_ID = re.compile(r"[^A-Za-z0-9_.-]")

# kind -> async handler(payload, approved, text) -> result line
Handler = Callable[[dict, bool, str], Awaitable[str]]

SCHEMA = """
CREATE TABLE IF NOT EXISTS approvals (
    id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    title TEXT NOT NULL,
    detail TEXT NOT NULL,
    risk TEXT NOT NULL,
    payload TEXT NOT NULL,
    created_at TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    decision TEXT,
    decided_at TEXT
);
"""


def _at(text: str, now: datetime) -> datetime:
    value = datetime.fromisoformat(text)
    return value.replace(tzinfo=None) if now.tzinfo is None else value


def _expired(row, now: datetime) -> bool:
    return _at(row["expires_at"], now) <= now


def _purge(conn, now: datetime) -> int:
    """Rows older than 24 h go, decided or not (an expired approval can never act)."""
    old = [r[0] for r in conn.execute("SELECT id, created_at FROM approvals").fetchall()
           if _at(r[1], now) < now - KEEP_DECIDED]
    for ident in old:
        conn.execute("DELETE FROM approvals WHERE id = ?", (ident,))
    return len(old)


def _wipe(conn) -> int:
    return conn.execute("DELETE FROM approvals").rowcount


STORE = StoreSpec("approvals", SCHEMA, _purge, _wipe)


def safe_id(text: str) -> str:
    return _UNSAFE_ID.sub("_", text)[:120]


def _iso(ts, tz) -> str | None:
    try:
        return datetime.fromtimestamp(float(ts), tz).isoformat(timespec="seconds")
    except (TypeError, ValueError, OverflowError, OSError):
        return None


def _arguments_line(arguments) -> str:
    if isinstance(arguments, dict):
        text = ", ".join(f"{k}: {v}" for k, v in arguments.items())
    else:
        text = json.dumps(arguments, ensure_ascii=False) if arguments is not None else ""
    return clean_untrusted(text, DETAIL_MAX)


def call_approval(entry: dict, tz, fallback_created: str) -> Approval:
    server = clean_untrusted(str(entry.get("server") or ""), 40)
    tool = clean_untrusted(str(entry.get("tool") or ""), 60)
    return Approval(id="oc-" + safe_id(str(entry["id"])), source="openamika_call", title=f"Let Amika run {server} {tool}?",
                    detail=_arguments_line(entry.get("arguments")), server=server or None, risk="high",
                    created_at=_iso(entry.get("ts"), tz) or fallback_created)


def job_approval(job: dict, tz, fallback_created: str) -> Approval | None:
    pending = job.get("pending") or {}
    if pending.get("kind") != "approval":
        return None  # a question is answered from the jobs board, not approved
    ident = f"oj-{safe_id(str(job['server']))}-{safe_id(str(job['job']))}-{safe_id(str(pending.get('id') or ''))}"
    server = clean_untrusted(str(job["server"]), 40)
    return Approval(id=ident, source="openamika_job", title=f"{server} asks: OK to go on?",
                    detail=clean_untrusted(str(pending.get("text") or job.get("task") or ""), DETAIL_MAX),
                    server=server, job=str(job["job"]), risk="high",
                    created_at=_iso(job.get("updated"), tz) or fallback_created)


class ApprovalsService:
    """Bridge-made approvals (ids `br-`). Other features create them with `create(...)` and register a handler for
    their kind; the handler runs only after the user's explicit approve."""

    def __init__(self, ctx: AppContext):
        self.ctx = ctx
        self.handlers: dict[str, Handler] = {}

    def register_handler(self, kind: str, handler: Handler) -> None:
        self.handlers[kind] = handler

    def create(self, kind: str, title: str, detail: str, payload: dict | None = None, risk: str = "high",
               ttl_s: int = BRIDGE_TTL_S) -> Approval:
        if kind not in self.handlers:
            raise ValueError(f"no handler for approval kind {kind!r}")
        now = self.ctx.now()
        approval = Approval(id="br-" + secrets.token_hex(8), source="bridge", title=clean_untrusted(title, 120),
                            detail=clean_untrusted(detail, DETAIL_MAX), risk="low" if risk == "low" else "high",
                            created_at=now.isoformat(timespec="seconds"),
                            expires_at=(now + timedelta(seconds=ttl_s)).isoformat(timespec="seconds"))
        self.ctx.storage.execute(
            "INSERT INTO approvals (id, kind, title, detail, risk, payload, created_at, expires_at) VALUES (?,?,?,?,?,?,?,?)",
            (approval.id, kind, approval.title, approval.detail, approval.risk, json.dumps(payload or {}),
             approval.created_at, approval.expires_at))
        log_event(self.ctx.logger, "approval created", event="approval", source="bridge", approval_id=approval.id)
        return approval

    def pending(self) -> list[Approval]:
        now = self.ctx.now()
        rows = self.ctx.storage.query("SELECT * FROM approvals WHERE decision IS NULL ORDER BY created_at")
        return [Approval(id=r["id"], source="bridge", title=r["title"], detail=r["detail"], risk=r["risk"],
                         created_at=r["created_at"], expires_at=r["expires_at"]) for r in rows if not _expired(r, now)]

    async def decide(self, approval_id: str, approved: bool, text: str) -> tuple[int, ActionResult]:
        now = self.ctx.now()
        rows = self.ctx.storage.query("SELECT * FROM approvals WHERE id = ?", (approval_id,))
        if not rows or _expired(rows[0], now):
            return 404, ActionResult(ok=False, error="unknown_approval")
        row = rows[0]
        if row["decision"] is not None:
            return 409, ActionResult(ok=False, error="already_decided")
        # Mark first, so a duplicate tap cannot run the handler twice.
        claimed = self.ctx.storage.execute(
            "UPDATE approvals SET decision = ?, decided_at = ? WHERE id = ? AND decision IS NULL",
            ("approve" if approved else "deny", now.isoformat(timespec="seconds"), approval_id)).rowcount
        if not claimed:
            return 409, ActionResult(ok=False, error="already_decided")
        handler = self.handlers.get(row["kind"])
        if handler is None:
            return 410, ActionResult(ok=False, error="handler_gone")
        result = await handler(json.loads(row["payload"]), approved, text)
        self.ctx.storage.execute("UPDATE approvals SET payload = '{}' WHERE id = ?", (approval_id,))  # done with it
        return 200, ActionResult(ok=True, result=clean_untrusted(result, RESULT_MAX))


def _reply_handler(ctx: AppContext) -> Handler:
    """A reply that started without its confirmation: sent only once approved."""

    async def handle(payload: dict, approved: bool, _text: str) -> str:
        if not approved:
            return "Not sent."
        inbox = ctx.state.get("inbox")
        sent = bool(inbox and inbox.reply(str(payload.get("thread_id") or "")))
        log_event(ctx.logger, "reply", event="reply", thread_id=payload.get("thread_id"), source=payload.get("source"),
                  status="sent" if sent else "unknown_thread")
        return "Sent." if sent else "That thread is gone."

    return handle


async def list_approvals(ctx: AppContext) -> ApprovalsResponse:
    service: ApprovalsService = ctx.state["approvals"]
    brain: BrainTools = ctx.state["brain_tools"]
    items = list(service.pending())
    state = brain.mode if brain.mode == "mock" else "up"
    fallback = ctx.now().isoformat(timespec="seconds")
    tz = ctx.now().tzinfo
    try:
        status = await brain.status()
    except BrainUnavailable:
        status, state = {"pending": [], "jobs": []}, "down"
    items += [call_approval(p, tz, fallback) for p in status["pending"]]
    items += [a for a in (job_approval(j, tz, fallback) for j in status["jobs"]) if a is not None]
    return ApprovalsResponse(approvals=items, openamika=state)


def _brain_error(exc: Exception) -> tuple[int, ActionResult]:
    if isinstance(exc, BrainRejected):
        if exc.status == 409:
            return 409, ActionResult(ok=False, error="iot_not_accepted")
        if exc.status == 400:
            return 404, ActionResult(ok=False, error="unknown_approval")
        return 502, ActionResult(ok=False, error="brain_refused")
    return 502, ActionResult(ok=False, error="openamika_down")


def register(app, ctx: AppContext) -> None:
    ctx.storage.register(STORE)
    service = ApprovalsService(ctx)
    service.register_handler("reply", _reply_handler(ctx))
    ctx.state["approvals"] = service
    if "brain_tools" not in ctx.state:
        from .openamika_tools import make_brain_tools

        ctx.state["brain_tools"] = make_brain_tools(ctx.settings)

    @app.get("/approvals", response_model=ApprovalsResponse, dependencies=ctx.authed)
    async def get_approvals():
        result = await list_approvals(ctx)
        log_event(ctx.logger, "approvals", event="approvals", count=len(result.approvals), openamika=result.openamika)
        return result

    @app.post("/approvals/{approval_id}", response_model=ActionResult, dependencies=ctx.authed)
    async def decide(approval_id: str, body: ApprovalDecision):
        approved = body.decision == "approve"
        text = (body.text or "").strip()
        source = "bridge" if approval_id.startswith("br-") else "openamika"
        if approval_id.startswith("br-"):
            status, result = await service.decide(approval_id, approved, text)
        else:
            status, result = await _decide_brain(ctx, approval_id, approved, text)
        log_event(ctx.logger, "approval decision", event="approval", source=source, approval_id=safe_id(approval_id),
                  decision=body.decision, status=status, error_kind=result.error or None)
        return JSONResponse(result.model_dump(), status_code=status)


async def _decide_brain(ctx: AppContext, approval_id: str, approved: bool, text: str) -> tuple[int, ActionResult]:
    """Re-reads the brain's list, so a decision only ever reaches something that is pending right now."""
    brain: BrainTools = ctx.state["brain_tools"]
    tz, fallback = ctx.now().tzinfo, ctx.now().isoformat(timespec="seconds")
    try:
        status = await brain.status()
        for entry in status["pending"]:
            if call_approval(entry, tz, fallback).id == approval_id:
                pid = str(entry["id"])
                doc = await (brain.approve_call(pid) if approved else brain.dismiss_call(pid))
                return 200, ActionResult(ok=True, result=clean_untrusted(doc.get("result"), RESULT_MAX))
        for job in status["jobs"]:
            approval = job_approval(job, tz, fallback)
            if approval is not None and approval.id == approval_id:
                doc = await brain.answer_job_approval(str(job["server"]), str(job["job"]), approved, text)
                return 200, ActionResult(ok=bool(doc.get("ok", True)), result=clean_untrusted(doc.get("result"), RESULT_MAX))
    except (BrainUnavailable, BrainRejected) as exc:
        return _brain_error(exc)
    return 404, ActionResult(ok=False, error="unknown_approval")
