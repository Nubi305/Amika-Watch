"""Approvals inbox (docs/V15_DESIGN.md section 2; steal list #3, #27).

    GET  /approvals                                   -> {approvals: [Approval], openamika}
    POST /approvals/{id} {decision: approve|deny, text?} -> {ok, result}

Three sources, one list:
- `openamika_call`: a parked confirm-policy tool call (`pending`). Approve = brain /tools/approve {id}; deny = /tools/dismiss {id}.
- `openamika_job`: a helper job whose `pending` is an approval. Approve or deny = brain /tools/approve {server, job, approved}.
- `bridge`: an action made by the Bridge itself (ids `br-...`), stored in bridge.db with a handler per kind.

Never auto-approve: nothing here acts without a POST carrying the user's decision. A decision on an unknown or
expired id is 404. Titles and details come from tool arguments and helper text, so they are cleaned as untrusted.

What is approved is what was shown (docs/briefs/inject-guard.md):
- The card names who it goes to first and shows every argument whole. One too long to show (over DETAIL_MAX) says so
  and can only be denied: nothing is approved that the card left out.
- An OpenAmika approval's id ends in a digest of everything in it. The id is what every Approve carries (the apps, a
  notification's button), so a call whose words changed since has another id, and the old Approve decides nothing
  (409 card_changed).
"""
from __future__ import annotations

import hashlib
import json
import logging
import re
import secrets
from datetime import datetime, timedelta
from typing import Awaitable, Callable

from fastapi.responses import JSONResponse

from . import agent_gate, lookalike
from .features import AppContext
from .logging_setup import log_event
from .crisis import HELD_FOR_CARE
from .openamika_tools import BrainRejected, BrainTools, BrainUnavailable
from .sanitize import DOUBLE_QUOTES, clean_untrusted
from .schemas import ActionResult, Approval, ApprovalDecision, ApprovalsResponse
from .storage import StoreSpec

DETAIL_MAX = 4000  # a whole mail or message; longer: TOO_LONG, and no Approve
TOO_LONG = "… (too long to show it all, so it can't be approved from here: deny it, or open it on your Mac)"
CARD_CHANGED = "card_changed"  # AmikaCore's ApprovalSeal.cardChanged
TOO_LONG_ERROR = "too_long_to_show"
RESULT_MAX = 500
BRIDGE_TTL_S = 3600
KEEP_DECIDED = timedelta(hours=24)  # payloads may hold a reply's text: never past 24 h (spec 16.8, 20.2)
_UNSAFE_ID = re.compile(r"[^A-Za-z0-9_.-]")

# kind -> async handler(payload, approved, text) -> result line. A handler raises HandlerError when it did not do it.
Handler = Callable[[dict, bool, str], Awaitable[str]]


class HandlerError(Exception):
    """A Bridge approval's action did not happen. `retry`: the approval goes back to pending (the user can decide
    again); otherwise it stays decided and its payload is dropped."""

    def __init__(self, error: str, status: int = 502, retry: bool = True):
        super().__init__(error)
        self.error, self.status, self.retry = error, status, retry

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


# Arguments that say who or where it goes, shown first: words of the key's name ("to", "reply_to", "chatId", "webhookurl"),
# wherever in the arguments they are ("message.to"); and any value that is an address or a number by itself.
_WHO = {"to", "cc", "bcc", "recipient", "recipients", "email", "emails", "address", "phone", "number", "contact",
        "contacts", "channel", "channels", "chat", "user", "users", "username", "url", "urls", "uri", "host", "hostname", "domain",
        "account", "payee", "attendees", "attendee", "destination", "destinations", "dest", "target", "targets", "webhook",
        "webhooks", "callback", "endpoint", "link", "href", "redirect", "receiver", "receivers", "addressee", "invite",
        "invites", "invitee", "invitees", "guest", "guests", "participants", "group", "room", "thread",
        "conversation", "server", "site", "website", "handle", "iban", "bic", "wallet", "beneficiary"}
_WHO_INSIDE = tuple(w for w in _WHO if len(w) >= 6)  # in a name written as one word: "webhookurl", "recipientlist"
_IS_ADDRESS = re.compile(r"[a-z][a-z0-9+.-]*://\S+|[^\s@]+@[^\s@]+\.[^\s@]+|\+?\d(?:[ .()/-]{0,2}\d){6,}", re.I)
_DEPTH = 6
_KEY_WORDS = re.compile(r"[A-Z]?[a-z]+|[A-Z]+|[0-9]+")


def _whole(text: str) -> str:
    """The card's detail: all of it, or its start and TOO_LONG."""
    cleaned = clean_untrusted(text, len(text) + 1)
    return cleaned if len(cleaned) <= DETAIL_MAX else cleaned[: DETAIL_MAX - len(TOO_LONG)].rstrip() + TOO_LONG


def shown_whole(approval: Approval) -> bool:
    return not approval.detail.endswith(TOO_LONG)


def _who(key: str) -> bool:
    low = str(key).lower()
    return any(word.lower() in _WHO for word in _KEY_WORDS.findall(str(key))) or low in _WHO \
        or any(word in low for word in _WHO_INSIDE)


def _parsed(value):
    """A value that is JSON written as text (some tools take one) as what it holds."""
    if isinstance(value, str) and value.lstrip()[:1] in ("{", "["):
        try:
            return json.loads(value)
        except (ValueError, RecursionError):
            pass
    return value


def _goes_to(value, path: str = "", named: bool = False, depth: int = 0) -> list[tuple[str, str]]:
    """(path, words) of everything inside `value` that says who or where it goes."""
    value = _parsed(value)
    if isinstance(value, dict) and depth < _DEPTH:
        return [found for key, inner in value.items()
                for found in _goes_to(inner, f"{path}.{key}" if path else str(key), named or _who(key), depth + 1)]
    if isinstance(value, (list, tuple)) and depth < _DEPTH:
        return [found for inner in value for found in _goes_to(inner, path, named, depth + 1)]
    text = value if isinstance(value, str) else json.dumps(value, ensure_ascii=False, default=str)
    return [(path, text)] if named or _IS_ADDRESS.fullmatch(text.strip()) else []


def _arguments_line(arguments) -> str:
    """Every argument, who or where it goes to first, each value between quotes that nothing in it can close: a body
    that says "to: someone else" reads as the body it is. A look-alike address is in plain letters, with a warning."""
    if not isinstance(arguments, dict):
        return _whole(json.dumps(arguments, ensure_ascii=False) if arguments is not None else "")
    odd: list[str] = []

    def line(key, value) -> str:
        text = value if isinstance(value, str) else json.dumps(value, ensure_ascii=False, default=str)
        text, hosts = lookalike.plain(text)
        odd.extend(hosts)
        return f"{DOUBLE_QUOTES.sub(chr(39), str(key))}: \u201c{DOUBLE_QUOTES.sub(chr(39), text)}\u201d"
    first = [line(path, text) for path, text in _goes_to(arguments)]
    # what is shown above by itself is not said twice; an argument that holds more than that is shown whole too
    rest = [line(k, v) for k, v in arguments.items()
            if isinstance(_parsed(v), (dict, list, tuple)) or not _goes_to(v, str(k), _who(k))]
    warn = lookalike.warning(odd)
    return _whole((warn + " " if warn else "") + ", ".join(first + rest))


def _bound(ident: str, *parts) -> str:
    """The id with a digest of everything the approval covers: other words are another approval."""
    text = json.dumps(parts, sort_keys=True, ensure_ascii=True, default=str)
    return f"{ident}.{hashlib.sha256(text.encode()).hexdigest()[:16]}"


def _changed(wanted: str, now: str) -> bool:
    """The id asked about is this approval's, with other words in it."""
    return wanted != now and "." in wanted and wanted.rpartition(".")[0] == now.rpartition(".")[0]


def call_approval(entry: dict, tz, fallback_created: str) -> Approval:
    server = clean_untrusted(str(entry.get("server") or ""), 40)
    tool = clean_untrusted(str(entry.get("tool") or ""), 60)
    ident = _bound("oc-" + safe_id(str(entry["id"])), entry.get("server"), entry.get("tool"), entry.get("arguments"))
    return Approval(id=ident, source="openamika_call", title=f"Let Amika run {server} {tool}?",
                    detail=_arguments_line(entry.get("arguments")), server=server or None, risk="high",
                    created_at=_iso(entry.get("ts"), tz) or fallback_created)


def _job_key(job: dict) -> tuple[str, str, str]:
    return str(job["server"]), str(job["job"]), str((job.get("pending") or {}).get("id") or "")


def unique_job_id(server: str, job: str, pending_id: str) -> str:
    """For job approvals whose readable ids collide ('-' is both separator and allowed: server 'a-b' job 'c' and
    server 'a' job 'b-c'). A hash of the exact names, with a NUL separator nothing else can contain."""
    digest = hashlib.sha256("\0".join((server, job, pending_id)).encode()).hexdigest()[:20]
    return f"oj-h{digest}"


def job_approvals(jobs: list[dict], tz, fallback_created: str) -> list[tuple[dict, Approval]]:
    """Job approvals with ids unique in this list (review N2): a readable id shared by two jobs becomes a hash id for
    both, so a decision can only ever reach the job the card was shown for."""
    made = [(job, a) for job, a in ((j, job_approval(j, tz, fallback_created)) for j in jobs) if a is not None]
    seen: dict[str, int] = {}
    for _, approval in made:
        readable = approval.id.rpartition(".")[0]
        seen[readable] = seen.get(readable, 0) + 1
    out = []
    for job, approval in made:
        readable, _, digest = approval.id.rpartition(".")
        if seen[readable] > 1:
            approval = approval.model_copy(update={"id": f"{unique_job_id(*_job_key(job))}.{digest}"})
        out.append((job, approval))
    return out


def job_approval(job: dict, tz, fallback_created: str) -> Approval | None:
    pending = job.get("pending") or {}
    if pending.get("kind") != "approval":
        return None  # a question is answered from the jobs board, not approved
    ident = f"oj-{safe_id(str(job['server']))}-{safe_id(str(job['job']))}-{safe_id(str(pending.get('id') or ''))}"
    ident = _bound(ident, *_job_key(job), pending.get("text"), job.get("task"))
    server = clean_untrusted(str(job["server"]), 40)
    return Approval(id=ident, source="openamika_job", title=f"{server} asks: OK to go on?",
                    detail=_whole(str(pending.get("text") or job.get("task") or "")),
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
        words = str((payload or {}).get("text") or "")
        if words and clean_untrusted(words, len(words) + 1) not in clean_untrusted(detail, len(detail) + 1):
            detail = f"{detail} Text: {words}"  # the words it would send are always on the card
        approval = Approval(id="br-" + secrets.token_hex(8), source="bridge", title=clean_untrusted(title, 120),
                            detail=_whole(detail), risk="low" if risk == "low" else "high",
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
        if approved and str(row["detail"]).endswith(TOO_LONG):
            return 409, ActionResult(ok=False, error=TOO_LONG_ERROR)
        # Mark first, so a duplicate tap cannot run the handler twice.
        claimed = self.ctx.storage.execute(
            "UPDATE approvals SET decision = ?, decided_at = ? WHERE id = ? AND decision IS NULL",
            ("approve" if approved else "deny", now.isoformat(timespec="seconds"), approval_id)).rowcount
        if not claimed:
            return 409, ActionResult(ok=False, error="already_decided")
        handler = self.handlers.get(row["kind"])
        if handler is None:
            self._drop_payload(approval_id)  # it can never act: nothing to keep (review N3)
            return 410, ActionResult(ok=False, error="handler_gone")
        try:
            result = await handler(json.loads(row["payload"]), approved, text)
        except Exception as exc:  # review N3: never a 500, and a failed action is not a used-up approval
            failure = exc if isinstance(exc, HandlerError) else HandlerError("handler_failed")
            log_event(self.ctx.logger, "approval handler failed", logging.WARNING, event="approval", source="bridge",
                      approval_id=approval_id, error_kind=failure.error)
            if failure.retry:
                self.ctx.storage.execute("UPDATE approvals SET decision = NULL, decided_at = NULL WHERE id = ?",
                                         (approval_id,))
            else:
                self._drop_payload(approval_id)
            return failure.status, ActionResult(ok=False, error=failure.error)
        self._drop_payload(approval_id)  # done with it
        return 200, ActionResult(ok=True, result=clean_untrusted(result, RESULT_MAX))

    def _drop_payload(self, approval_id: str) -> None:
        self.ctx.storage.execute("UPDATE approvals SET payload = '{}' WHERE id = ?", (approval_id,))


def _reply_handler(ctx: AppContext) -> Handler:
    """A reply that started without its confirmation: sent only once approved. Payload: {thread_id, source, text}.
    It goes the way POST /reply goes (review N1): the live digest_feed (Gmail/Graph send, moves the thread to
    WAITING), or the mock inbox when there is no feed. The decision's own `text`, when given, replaces the drafted
    text (the user edited it on the approval)."""

    async def handle(payload: dict, approved: bool, text: str) -> str:
        if not approved:
            return "Not sent."
        if agent_gate.gate(ctx.state, "mail.send") == "refuse":  # AGENT.md: mail.send off, an approval sends nothing
            raise HandlerError(agent_gate.TOOL_OFF, 403, retry=False)
        thread_id = str(payload.get("thread_id") or "")
        source = str(payload.get("source") or "")
        body = (text or str(payload.get("text") or "")).strip()
        if not body:
            raise HandlerError("empty_reply", 400, retry=False)
        from .crisis import held_for_care
        if await held_for_care(ctx.state, body):  # crisis-reach brief: flagged words are not sent
            raise HandlerError(HELD_FOR_CARE, 409, retry=False)
        feed = ctx.state.get("digest_feed")
        if feed is not None:
            code, error = await feed.reply(thread_id, source, body)
        else:
            inbox = ctx.state.get("inbox")
            code, error = (200, "") if inbox and inbox.reply(thread_id) else (404, "unknown_thread")
        log_event(ctx.logger, "reply", event="reply", thread_id=thread_id, source=source, status=error or "sent")
        if error == "unknown_thread":
            raise HandlerError("unknown_thread", 410, retry=False)  # the thread is gone: nothing to retry
        if error:
            raise HandlerError(error, 502, retry=True)  # e.g. the mail send failed: the user can try again
        return "Sent."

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
    items += [a for _, a in job_approvals(status["jobs"], tz, fallback)]
    return ApprovalsResponse(approvals=items, openamika=state)


def brain_says_unknown(exc: BrainRejected) -> bool:
    """The brain answers 400 both for an unknown id ('Unknown or already-handled pending call.', 'Unknown job.') and
    for a bad request ('Give the answer text.'): only the first means 'gone' (review N4)."""
    return exc.status == 400 and "unknown" in exc.error.lower()


def _brain_error(exc: Exception) -> tuple[int, ActionResult]:
    if isinstance(exc, BrainRejected):
        if exc.status == 409:
            return 409, ActionResult(ok=False, error="iot_not_accepted")
        if brain_says_unknown(exc):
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
        if approved and source == "openamika":
            # AGENT.md: an OpenAmika call or job step whose tool is off is never approved (a denial still goes through)
            tool = await _agent_tool(ctx, approval_id)
            if agent_gate.gate(ctx.state, tool) == "refuse":
                log_event(ctx.logger, "approval refused: tool off", event="approval", source=source,
                          approval_id=safe_id(approval_id), decision=body.decision, status=403, error_kind=agent_gate.TOOL_OFF)
                return JSONResponse(ActionResult(ok=False, error=agent_gate.TOOL_OFF).model_dump(), status_code=403)
        if approval_id.startswith("br-"):
            status, result = await service.decide(approval_id, approved, text)
        else:
            status, result = await _decide_brain(ctx, approval_id, approved, text)
        log_event(ctx.logger, "approval decision", event="approval", source=source, approval_id=safe_id(approval_id),
                  decision=body.decision, status=status, error_kind=result.error or None)
        return JSONResponse(result.model_dump(), status_code=status)


async def _agent_tool(ctx: AppContext, approval_id: str) -> str:
    """The AGENT.md tool an OpenAmika approval belongs to: "home" for Home Assistant's server, else
    "openamika.jobs" (an approval no longer listed counts as a job's)."""
    from .home import is_home_assistant
    try:
        listed = (await list_approvals(ctx)).approvals
    except Exception:  # the brain is down: the decision fails later on its own; the gate stays the stricter reading
        listed = []
    found = next((a for a in listed if a.id == approval_id), None)
    return "home" if found is not None and is_home_assistant(found.server or "", {}) else "openamika.jobs"


def _outcome(doc: dict) -> ActionResult:
    result = clean_untrusted(doc.get("result"), RESULT_MAX)
    if doc.get("is_error"):  # approved and used up, but the tool run failed (review N5): not a success
        return ActionResult(ok=False, result=result, error="tool_failed")
    return ActionResult(ok=bool(doc.get("ok", True)), result=result)


def _words(value) -> str:
    """Every string in a tool call's arguments (a message's text, a note's body, a recipient), in one line."""
    if isinstance(value, str):
        return value
    if isinstance(value, dict):
        return " ".join(_words(v) for v in value.values())
    if isinstance(value, (list, tuple)):
        return " ".join(_words(v) for v in value)
    return ""


async def _held(ctx: AppContext, parts: list) -> bool:
    """crisis-reach brief: a parked call that would send a message or keep a note is not approved when its words
    flag the crisis screening; each part is screened on its own."""
    from .crisis import held_for_care
    for part in parts:
        if part and await held_for_care(ctx.state, str(part)):
            return True
    return False


async def _decide_brain(ctx: AppContext, approval_id: str, approved: bool, text: str) -> tuple[int, ActionResult]:
    """Re-reads the brain's list, so a decision only ever reaches something that is pending right now."""
    brain: BrainTools = ctx.state["brain_tools"]
    tz, fallback = ctx.now().tzinfo, ctx.now().isoformat(timespec="seconds")
    try:
        status = await brain.status()
        for entry in status["pending"]:
            call = call_approval(entry, tz, fallback)
            if _changed(approval_id, call.id):
                return 409, ActionResult(ok=False, error=CARD_CHANGED)
            if call.id == approval_id:
                if approved and not shown_whole(call):
                    return 409, ActionResult(ok=False, error=TOO_LONG_ERROR)
                if approved and await _held(ctx, [_words(entry.get("arguments")), text]):
                    return 409, ActionResult(ok=False, error=HELD_FOR_CARE)  # still pending: he can deny it
                pid = str(entry["id"])
                doc = await (brain.approve_call(pid) if approved else brain.dismiss_call(pid))
                return 200, _outcome(doc)
        for job, approval in job_approvals(status["jobs"], tz, fallback):
            if _changed(approval_id, approval.id):
                return 409, ActionResult(ok=False, error=CARD_CHANGED)
            if approval.id == approval_id:
                if approved and not shown_whole(approval):
                    return 409, ActionResult(ok=False, error=TOO_LONG_ERROR)
                if approved and await _held(ctx, [_words(job.get("pending")), approval.title, approval.detail, text]):
                    return 409, ActionResult(ok=False, error=HELD_FOR_CARE)
                doc = await brain.answer_job_approval(str(job["server"]), str(job["job"]), approved, text)
                return 200, _outcome(doc)
    except (BrainUnavailable, BrainRejected) as exc:
        return _brain_error(exc)
    return 404, ActionResult(ok=False, error="unknown_approval")
