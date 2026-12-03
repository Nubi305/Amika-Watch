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

STRANGERS = "example.net"  # where the fakes' strangers write from: never in the default Sent mail


def is_stranger(address: str) -> bool:
    return address.strip("<> ").lower().endswith("@" + STRANGERS)


def auth_results(address: str, auth: str | None, authserv: str = "mx.google.com; ") -> str | None:
    """The receiving server's Authentication-Results for a From address. `auth`: "pass" (DMARC passed), "fail",
    "none-dkim" (no DMARC policy, DKIM of the From domain passed), "none" (no policy, no aligned DKIM), None (no
    header), or the header's own text."""
    domain = address.rsplit("@", 1)[-1].strip("<> ")
    known = {
        "pass": f"{authserv}dkim=pass header.i=@{domain} header.s=s1 header.b=AbCd; spf=pass (google.com: domain of "
                f"x@{domain} designates 1.2.3.4 as permitted sender) smtp.mailfrom=x@{domain}; dmarc=pass (p=NONE sp=NONE "
                f"dis=NONE) header.from={domain}",
        "fail": f"{authserv}spf=softfail smtp.mailfrom=x@elsewhere.example; dmarc=fail (p=NONE) header.from={domain}",
        "none-dkim": f"{authserv}dkim=pass header.d={domain} header.i=@{domain} header.s=s1; spf=pass smtp.mailfrom=x@{domain}; dmarc=none header.from={domain}",
        "none": f"{authserv}dkim=pass header.d=elsewhere.example; spf=pass smtp.mailfrom=x@elsewhere.example; dmarc=none header.from={domain}",
    }
    return auth if auth is None else known.get(auth, auth)


def gmsg(mid: str, frm: str, subject: str, snippet: str, received: datetime, labels=("INBOX",), to: str = f"Me <{USER}>",
         headers: dict[str, str] | None = None, mime: str = "text/plain", parts: list | None = None,
         message_id: str | None = None, references: str = "", auth: str | None = "pass") -> dict[str, Any]:
    all_headers = {}
    results = auth_results(frm, auth)
    if results is not None and "SENT" not in labels:
        all_headers["Authentication-Results"] = results  # on top, where the receiving server puts it
    all_headers.update({"From": frm, "To": to, "Subject": subject, "Date": received.strftime("%a, %d %b %Y %H:%M:%S %z"),
                        "Message-ID": message_id or f"<{mid}@mail.example.com>"})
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

    def __init__(self, threads: list[dict[str, Any]], page_size: int = 20, sent_to: list[str] | None = None):
        self.threads = threads
        # The Sent folder (known senders, D-59 b): one To header per sent message. None: the user has written to
        # everyone in the inbox, in one message (so tests about other things see their senders as known).
        self.sent_to = sent_to
        self.sent_statuses: list[int] = []  # queued HTTP statuses for the next Sent-folder calls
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
        path = url.path.removeprefix("/gmail/v1/users/me")
        if path == "/messages" or (path.startswith("/messages/") and request.method == "GET"):
            return self._sent_folder(request, path)
        if self.statuses:
            status, headers = self.statuses.pop(0)
            return httpx.Response(status, headers=headers, json={"error": {"code": status, "errors": [{"reason": "rateLimitExceeded"}]}})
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

    def _sent_mail(self) -> list[str]:
        if self.sent_to is not None:
            return self.sent_to
        senders = []
        for thread in self.threads:
            for message in thread.get("messages") or []:
                senders += [h["value"] for h in message.get("payload", {}).get("headers", [])
                            if h["name"].lower() == "from" and not is_stranger(h["value"])]
        return [", ".join(dict.fromkeys(senders))] if senders else []

    def _sent_folder(self, request: httpx.Request, path: str) -> httpx.Response:
        if self.sent_statuses:
            return httpx.Response(self.sent_statuses.pop(0), json={"error": {"code": 500}})
        sent = self._sent_mail()
        if path == "/messages":
            assert request.url.params.get("labelIds") == "SENT", request.url
            start = int(request.url.params.get("pageToken") or 0)
            size = int(request.url.params.get("maxResults") or 100)
            body: dict[str, Any] = {"messages": [{"id": f"sent-{n}", "threadId": f"st-{n}"} for n in range(start, min(len(sent), start + size))]}
            if start + size < len(sent):
                body["nextPageToken"] = str(start + size)
            return httpx.Response(200, json=body)
        assert request.url.params.get("format") == "metadata", request.url  # headers only, never a body
        index = int(path.split("-")[-1])
        return httpx.Response(200, json={"id": f"sent-{index}", "labelIds": ["SENT"],
                                         "payload": {"headers": [{"name": "To", "value": sent[index]}, {"name": "Cc", "value": ""}]}})

    def api_calls(self) -> list[httpx.Request]:
        """Calls for the mail itself. The Sent-folder calls of the known-senders refresh are in sent_calls()."""
        return [r for r in self.requests if r.url.host == "gmail.googleapis.com" and r not in self.sent_calls()]

    def sent_calls(self) -> list[httpx.Request]:
        return [r for r in self.requests if r.url.host == "gmail.googleapis.com" and r.method == "GET"
                and r.url.path.removeprefix("/gmail/v1/users/me").startswith("/messages")]


# ---- Microsoft Graph ----

FOLDERS = {"junkemail": "folder-junk", "deleteditems": "folder-deleted", "sentitems": "folder-sent", "inbox": "folder-inbox"}


def omsg(mid: str, conversation: str, name: str, address: str, subject: str, preview: str, received: datetime,
         folder: str = "folder-inbox", to: str = USER, attachments: bool = False, invite: bool = False,
         headers: dict[str, str] | None = None, draft: bool = False, auth: str | None = "pass") -> dict[str, Any]:
    results = auth_results(address, auth, authserv="")
    headers = {**({"Authentication-Results": results} if results is not None and folder != "folder-sent" else {}), **(headers or {})}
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

    def __init__(self, messages: list[dict[str, Any]], page_size: int = 20, next_link_host: str = "graph.microsoft.com",
                 sent_to: list[str] | None = None):
        self.messages = sorted(messages, key=lambda m: m["receivedDateTime"], reverse=True)
        self.sent_to = sent_to  # Sent Items, one recipient per message; None: everyone in the mailbox (see FakeGoogle)
        self.sent_statuses: list[int] = []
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
        path = url.path.removeprefix("/v1.0")
        if path == "/me/mailFolders/sentitems/messages":
            if self.sent_statuses:
                return httpx.Response(self.sent_statuses.pop(0), json={"error": {"code": "broken"}})
            assert set(url.params.get("$select").split(",")) == {"toRecipients", "ccRecipients", "bccRecipients"}  # no body
            sent = self.sent_to if self.sent_to is not None else list(dict.fromkeys(
                m["from"]["emailAddress"]["address"] for m in self.messages
                if m.get("from") and not is_stranger(m["from"]["emailAddress"]["address"])))
            return httpx.Response(200, json={"value": [{"toRecipients": [{"emailAddress": {"name": "", "address": a}}],
                                                        "ccRecipients": [], "bccRecipients": []} for a in sent]})
        if self.statuses:
            status, headers = self.statuses.pop(0)
            return httpx.Response(status, headers=headers, json={"error": {"code": "TooManyRequests"}})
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
        return [r for r in self.requests if r.url.host == "graph.microsoft.com" and r not in self.sent_calls()]

    def sent_calls(self) -> list[httpx.Request]:
        return [r for r in self.requests if r.url.host == "graph.microsoft.com" and r.url.path == "/v1.0/me/mailFolders/sentitems/messages"]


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

def ollama_refuses(body: Any) -> "httpx.Response | None":
    """What Ollama 0.40.19 answers a keep_alive string without a unit ("-1", "300"): it parses it as a Go duration
    and answers HTTP 400. "0" alone parses. None when the body is fine."""
    import re

    keep = body.get("keep_alive") if isinstance(body, dict) else None
    if isinstance(keep, str) and re.fullmatch(r"\s*-?\d+\s*", keep) and keep.strip() != "0":
        return httpx.Response(400, json={"error": f'time: missing unit in duration "{keep}"'})
    return None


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
        refused = ollama_refuses(body)
        if refused:
            return refused
        reply = self.answer(body["messages"][-1]["content"])
        content = reply if isinstance(reply, str) else json.dumps(reply)
        return httpx.Response(200, json={"model": body["model"], "message": {"role": "assistant", "content": content}, "done": True})

    def transport(self) -> httpx.MockTransport:
        return httpx.MockTransport(self)
