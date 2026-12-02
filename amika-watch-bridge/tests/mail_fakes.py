"""Hand-written fakes of Gmail, Microsoft Graph, the OAuth token endpoints and Ollama (no network).

Payload shapes follow the providers' documented JSON (threads.list / threads.get format=metadata, Graph message
collections with @odata.nextLink, OAuth token responses, Ollama /api/chat). Everyone in them is made up, at
example.com / example.org.
"""
from __future__ import annotations

import base64
import json
from datetime import datetime, timedelta, timezone
from email import message_from_bytes
from email.policy import default as default_policy
from typing import Any, Callable
from urllib.parse import parse_qs, urlparse

import httpx
from cryptography.fernet import Fernet

from bridge.tokens import TokenRecord

USER = "me@example.com"
TOKEN_KEY = Fernet.generate_key().decode()
ACCESS = "ya29.FAKE-ACCESS-TOKEN-abc"
REFRESH = "1//FAKE-REFRESH-TOKEN-xyz"
NEW_ACCESS = "ya29.FAKE-NEW-ACCESS-TOKEN-def"


class Clock:
    """A wall clock tests move by hand; `sleep` advances it instead of waiting."""

    def __init__(self, start: datetime):
        self.t = start
        self.sleeps: list[float] = []

    def __call__(self) -> datetime:
        return self.t

    def advance(self, seconds: float) -> None:
        self.t += timedelta(seconds=seconds)

    async def sleep(self, seconds: float) -> None:
        self.sleeps.append(seconds)
        self.advance(seconds)


def record(now: datetime, account: str = USER, expires_in: float = 3600, access: str = ACCESS) -> TokenRecord:
    return TokenRecord(access_token=access, refresh_token=REFRESH, expires_at=now.timestamp() + expires_in,
                       account_email=account, scopes=["s"])


# ---- Gmail ----

def gmsg(mid: str, frm: str, subject: str, snippet: str, received: datetime, labels=("INBOX",), to: str = f"Me <{USER}>",
         headers: dict[str, str] | None = None, mime: str = "text/plain", parts: list | None = None,
         message_id: str | None = None, references: str = "") -> dict[str, Any]:
    all_headers = {"From": frm, "To": to, "Subject": subject, "Date": received.strftime("%a, %d %b %Y %H:%M:%S %z"),
                   "Message-ID": message_id or f"<{mid}@mail.example.com>"}
    if references:
        all_headers["References"] = references
    all_headers.update(headers or {})
    payload: dict[str, Any] = {"mimeType": mime, "headers": [{"name": k, "value": v} for k, v in all_headers.items()]}
    if parts is not None:
        payload["parts"] = parts
    return {"id": mid, "labelIds": list(labels), "snippet": snippet,
            "internalDate": str(int(received.timestamp() * 1000)), "payload": payload}


def gthread(tid: str, *messages: dict[str, Any]) -> dict[str, Any]:
    for m in messages:
        m["threadId"] = tid
    return {"id": tid, "historyId": "1", "messages": list(messages)}


class FakeGoogle:
    """Gmail API + Google's token and revoke endpoints."""

    def __init__(self, threads: list[dict[str, Any]], page_size: int = 20):
        self.threads = threads
        self.page_size = page_size
        self.requests: list[httpx.Request] = []
        self.sent: list[dict[str, Any]] = []
        self.statuses: list[tuple[int, dict[str, str]]] = []  # queued answers for the next API calls (e.g. 429)
        self.token_answer: tuple[int, dict[str, Any]] = (200, {"access_token": NEW_ACCESS, "expires_in": 3599, "token_type": "Bearer"})
        self.reject_access: set[str] = set()  # access tokens the API answers 401 to
        self.revoked: list[str] = []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        url = request.url
        if url.host == "oauth2.googleapis.com" and url.path == "/token":
            status, body = self.token_answer
            return httpx.Response(status, json=body)
        if url.host == "oauth2.googleapis.com" and url.path == "/revoke":
            self.revoked.append(parse_qs(request.content.decode())["token"][0])
            return httpx.Response(200, json={})
        assert url.host == "gmail.googleapis.com", url
        if request.headers.get("Authorization", "").removeprefix("Bearer ") in self.reject_access:
            return httpx.Response(401, json={"error": {"code": 401, "message": "Invalid Credentials"}})
        if self.statuses:
            status, headers = self.statuses.pop(0)
            return httpx.Response(status, headers=headers, json={"error": {"code": status, "errors": [{"reason": "rateLimitExceeded"}]}})
        path = url.path.removeprefix("/gmail/v1/users/me")
        if path == "/threads" and request.method == "GET":
            start = int(url.params.get("pageToken") or 0)
            size = min(self.page_size, int(url.params.get("maxResults") or 100))
            chunk = self.threads[start:start + size]
            body: dict[str, Any] = {"threads": [{"id": t["id"], "snippet": "", "historyId": "1"} for t in chunk],
                                    "resultSizeEstimate": len(self.threads)}
            if start + size < len(self.threads):
                body["nextPageToken"] = str(start + size)
            return httpx.Response(200, json=body)
        if path.startswith("/threads/") and request.method == "GET":
            tid = path.split("/")[-1]
            thread = next(t for t in self.threads if t["id"] == tid)
            return httpx.Response(200, json=thread)
        if path == "/messages/send" and request.method == "POST":
            body = json.loads(request.content)
            raw = base64.urlsafe_b64decode(body["raw"])
            self.sent.append({"threadId": body.get("threadId"), "message": message_from_bytes(raw, policy=default_policy)})
            return httpx.Response(200, json={"id": "sent-1", "threadId": body.get("threadId"), "labelIds": ["SENT"]})
        if path == "/profile":
            return httpx.Response(200, json={"emailAddress": USER, "messagesTotal": 10, "threadsTotal": 5})
        return httpx.Response(404, json={"error": "not faked"})

    def api_calls(self) -> list[httpx.Request]:
        return [r for r in self.requests if r.url.host == "gmail.googleapis.com"]


# ---- Microsoft Graph ----

FOLDERS = {"junkemail": "folder-junk", "deleteditems": "folder-deleted", "sentitems": "folder-sent", "inbox": "folder-inbox"}


def omsg(mid: str, conversation: str, name: str, address: str, subject: str, preview: str, received: datetime,
         folder: str = "folder-inbox", to: str = USER, attachments: bool = False, invite: bool = False,
         headers: dict[str, str] | None = None, draft: bool = False) -> dict[str, Any]:
    message: dict[str, Any] = {
        "id": mid, "conversationId": conversation, "subject": subject, "bodyPreview": preview,
        "from": {"emailAddress": {"name": name, "address": address}},
        "toRecipients": [{"emailAddress": {"name": "", "address": to}}],
        "receivedDateTime": received.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "hasAttachments": attachments, "isDraft": draft, "parentFolderId": folder,
        "internetMessageHeaders": [{"name": k, "value": v} for k, v in (headers or {}).items()],
    }
    if invite:
        message["@odata.type"] = "#microsoft.graph.eventMessageRequest"
        message["meetingMessageType"] = "meetingRequest"
    return message


class FakeMicrosoft:
    """Graph /me/messages (newest first, pages of `page_size`), mail folders, reply, and the token endpoint."""

    def __init__(self, messages: list[dict[str, Any]], page_size: int = 20, next_link_host: str = "graph.microsoft.com"):
        self.messages = sorted(messages, key=lambda m: m["receivedDateTime"], reverse=True)
        self.page_size = page_size
        self.next_link_host = next_link_host
        self.requests: list[httpx.Request] = []
        self.replies: list[tuple[str, dict[str, Any]]] = []
        self.statuses: list[tuple[int, dict[str, str]]] = []
        self.token_answer: tuple[int, dict[str, Any]] = (200, {"access_token": NEW_ACCESS, "refresh_token": "ROTATED-REFRESH", "expires_in": 3600})

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        url = request.url
        if url.host == "login.microsoftonline.com":
            status, body = self.token_answer
            return httpx.Response(status, json=body)
        if url.host != "graph.microsoft.com":
            return httpx.Response(500, json={"error": "a request left Graph"})
        if self.statuses:
            status, headers = self.statuses.pop(0)
            return httpx.Response(status, headers=headers, json={"error": {"code": "TooManyRequests"}})
        path = url.path.removeprefix("/v1.0")
        if path.startswith("/me/mailFolders/"):
            return httpx.Response(200, json={"id": FOLDERS[path.split("/")[-1]]})
        if path == "/me/messages":
            skip = int(url.params.get("$skiptoken") or 0)
            chunk = self.messages[skip:skip + self.page_size]
            body: dict[str, Any] = {"value": chunk}
            if skip + self.page_size < len(self.messages):
                body["@odata.nextLink"] = f"https://{self.next_link_host}/v1.0/me/messages?$skiptoken={skip + self.page_size}"
            return httpx.Response(200, json=body)
        if path.startswith("/me/messages/") and path.endswith("/reply") and request.method == "POST":
            self.replies.append((path.split("/")[3], json.loads(request.content)))
            return httpx.Response(202)
        return httpx.Response(404, json={"error": "not faked"})

    def api_calls(self) -> list[httpx.Request]:
        return [r for r in self.requests if r.url.host == "graph.microsoft.com"]


def router(google: FakeGoogle | None = None, microsoft: FakeMicrosoft | None = None) -> httpx.MockTransport:
    def handle(request: httpx.Request) -> httpx.Response:
        host = request.url.host
        if host in ("gmail.googleapis.com", "oauth2.googleapis.com") and google is not None:
            return google(request)
        if host in ("graph.microsoft.com", "login.microsoftonline.com") and microsoft is not None:
            return microsoft(request)
        return httpx.Response(500, json={"error": f"unexpected host {host}"})

    return httpx.MockTransport(handle)


# ---- Ollama ----

class FakeOllama:
    """/api/chat. `answer(prompt_text) -> dict | str` decides the model's reply; `down` makes every call fail."""

    def __init__(self, answer: Callable[[str], Any] | None = None, down: bool = False):
        self.answer = answer or (lambda text: {"status": "NEEDS_REPLY", "summary": "Asks you something", "urgency": "medium",
                                               "suggested_reply": "Sure, sounds good."})
        self.down = down
        self.bodies: list[dict[str, Any]] = []
        self.calls = 0

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.calls += 1
        if self.down:
            raise httpx.ConnectError("connection refused", request=request)
        body = json.loads(request.content)
        self.bodies.append(body)
        reply = self.answer(body["messages"][-1]["content"])
        content = reply if isinstance(reply, str) else json.dumps(reply)
        return httpx.Response(200, json={"model": body["model"], "message": {"role": "assistant", "content": content}, "done": True})

    def transport(self) -> httpx.MockTransport:
        return httpx.MockTransport(self)
