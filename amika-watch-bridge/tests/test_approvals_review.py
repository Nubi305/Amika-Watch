"""Fixes from the independent review of claude/v15-approvals (docs/reviews/v15-approvals.md, findings N1-N8).
Every brain call is faked: no network."""
from __future__ import annotations

import json

import httpx

from test_approvals import FakeBrain, brain, brain_status, make_app  # noqa: F401  (fixtures)
from bridge.approvals import HandlerError, unique_job_id
from conftest import NOW, read_log, shown

TS = NOW.timestamp()


def _job(server, job, pending_id="p", state="waiting_approval"):
    return {"server": server, "job": job, "task": "t", "state": state, "step": "",
            "pending": {"id": pending_id, "kind": "approval", "text": "ok?"} if state == "waiting_approval" else None,
            "started": TS - 9, "updated": TS - 5, "result": None, "error": None}


class ExactBrain(FakeBrain):
    """Like OpenAmika's _find_job: the server name and the job id must match exactly."""

    def handler(self, request):
        if request.url.path == "/api/build_f/tools/job":
            self.requests.append(request)
            body = json.loads(request.content)
            if not any(j["server"] == body["server"] and j["job"] == body["job"] for j in self.status["jobs"]):
                return httpx.Response(400, json={"ok": False, "error": "Unknown job."})
            if body["action"] == "answer" and not body.get("text"):
                return httpx.Response(400, json={"ok": False, "error": "Give the answer text."})
            return httpx.Response(200, json={"ok": True, "result": f"{body['action']} sent"})
        return super().handler(request)


class FakeFeed:
    def __init__(self, outcome=(200, "")):
        self.outcome = outcome
        self.calls = []

    async def reply(self, thread_id, source, text):
        self.calls.append((thread_id, source, text))
        return self.outcome


# --- N1: the built-in reply kind sends the reply's text, through the live digest_feed like POST /reply ---

def test_reply_approval_sends_its_text_through_the_digest_feed(make_app, brain, auth):
    app, client = make_app(brain.tools())
    feed = FakeFeed()
    app.state.ctx.state["digest_feed"] = feed
    service = app.state.ctx.state["approvals"]
    made = service.create("reply", "Send reply?", "Yes", {"thread_id": "t-1", "source": "gmail", "text": "THE REPLY TEXT"})
    assert client.post(f"/approvals/{made.id}", json={"decision": "approve"}, headers=auth).json()["result"] == "Sent."
    edited = service.create("reply", "Send reply?", "Yes", {"thread_id": "t-2", "source": "outlook", "text": "draft"})
    client.post(f"/approvals/{edited.id}", json={"decision": "approve", "text": "edited on the iPhone"}, headers=auth)
    assert feed.calls == [("t-1", "gmail", "THE REPLY TEXT"), ("t-2", "outlook", "edited on the iPhone")]


def test_reply_approval_failures(make_app, brain, auth):
    app, client = make_app(brain.tools())
    service = app.state.ctx.state["approvals"]
    app.state.ctx.state["digest_feed"] = FakeFeed((404, "unknown_thread"))
    gone = service.create("reply", "t", "d", {"thread_id": "x", "source": "gmail", "text": "hi"})
    response = client.post(f"/approvals/{gone.id}", json={"decision": "approve"}, headers=auth)
    assert response.status_code == 410 and response.json()["error"] == "unknown_thread"
    assert client.post(f"/approvals/{gone.id}", json={"decision": "approve"}, headers=auth).status_code == 409
    empty = service.create("reply", "t", "d", {"thread_id": "x", "source": "gmail"})
    assert client.post(f"/approvals/{empty.id}", json={"decision": "approve"}, headers=auth).json()["error"] == "empty_reply"
    # A send that failed (e.g. Gmail down) is not a used-up approval: it is pending again and a retry sends.
    feed = FakeFeed((502, "send_failed"))
    app.state.ctx.state["digest_feed"] = feed
    flaky = service.create("reply", "t", "d", {"thread_id": "x", "source": "gmail", "text": "hi"})
    first = client.post(f"/approvals/{flaky.id}", json={"decision": "approve"}, headers=auth)
    assert first.status_code == 502 and first.json()["error"] == "send_failed"
    assert any(a["id"] == flaky.id for a in client.get("/approvals", headers=auth).json()["approvals"])
    feed.outcome = (200, "")
    assert client.post(f"/approvals/{flaky.id}", json={"decision": "approve"}, headers=auth).json()["ok"] is True
    assert len(feed.calls) == 2


# --- N2: oj- ids never collide ---

def test_colliding_job_approval_ids_get_unique_ids_and_reach_the_right_job(make_app, auth):
    fake = FakeBrain(brain_status(pending=[], jobs=[_job("a-b", "c"), _job("a", "b-c"), _job("hermes", "j-ok", "ap1")]))
    _app, client = make_app(fake.tools())
    ids = [a["id"] for a in client.get("/approvals", headers=auth).json()["approvals"]]
    assert len(set(ids)) == 3
    assert any(i.startswith("oj-hermes-j-ok-ap1.") for i in ids)  # an id that does not collide stays readable
    assert not any(i.startswith("oj-a-b-c-p.") for i in ids)
    second = unique_job_id("a", "b-c", "p")
    assert {second, unique_job_id("a-b", "c", "p")} <= {i.partition(".")[0] for i in ids}
    assert client.post(f"/approvals/{shown(client, auth, second)}", json={"decision": "approve"}, headers=auth).status_code == 200
    assert fake.actions()[-1][2] == {"server": "a", "job": "b-c", "approved": True, "text": ""}


# --- N3: a handler that raises is not a 500, and the approval can be decided again ---

def test_a_handler_that_raises_is_502_and_stays_pending(make_app, brain, auth):
    app, client = make_app(brain.tools())
    service = app.state.ctx.state["approvals"]
    calls = []

    async def boom(payload, approved, text):
        calls.append(approved)
        if len(calls) == 1:
            raise RuntimeError("secret body in a traceback")
        return "done"

    service.register_handler("boom", boom)
    made = service.create("boom", "t", "d", {"text": "secret body"})
    first = client.post(f"/approvals/{made.id}", json={"decision": "approve"}, headers=auth)
    assert first.status_code == 502 and first.json()["error"] == "handler_failed"
    second = client.post(f"/approvals/{made.id}", json={"decision": "approve"}, headers=auth)
    assert second.status_code == 200 and second.json()["result"] == "done"
    assert app.state.ctx.storage.query("SELECT payload FROM approvals WHERE id = ?", (made.id,))[0]["payload"] == "{}"


def test_handler_error_without_retry_and_handler_gone_drop_the_payload(make_app, brain, auth):
    app, client = make_app(brain.tools())
    service = app.state.ctx.state["approvals"]

    async def final(payload, approved, text):
        raise HandlerError("gone_for_good", 410, retry=False)

    service.register_handler("final", final)
    service.register_handler("vanish", final)
    made = service.create("final", "t", "d", {"text": "secret"})
    assert client.post(f"/approvals/{made.id}", json={"decision": "approve"}, headers=auth).status_code == 410
    vanished = service.create("vanish", "t", "d", {"text": "secret"})
    del service.handlers["vanish"]
    assert client.post(f"/approvals/{vanished.id}", json={"decision": "approve"}, headers=auth).json()["error"] == "handler_gone"
    rows = app.state.ctx.storage.query("SELECT payload, decision FROM approvals")
    assert [(r["payload"], r["decision"]) for r in rows] == [("{}", "approve"), ("{}", "approve")]


# --- N4: a blank answer is said to be blank; only the brain's "Unknown ..." 400 means gone ---

def test_blank_answer_and_brain_bad_request_are_not_unknown_job(make_app, auth):
    fake = ExactBrain()
    _app, client = make_app(fake.tools())
    blank = client.post("/jobs/hermes/j2/answer", json={"text": "   "}, headers=auth)
    assert blank.status_code == 422 and blank.json()["error"] == "empty_answer"
    assert fake.actions() == []  # never reached the brain
    assert client.post("/jobs/hermes/nope/stop", headers=auth).json()["error"] == "unknown_job"


def test_brain_bad_request_on_an_approval_is_brain_refused(make_app, auth):
    class Picky(FakeBrain):
        def handler(self, request):
            if request.url.path == "/api/build_f/tools/approve" and json.loads(request.content).get("job"):
                self.requests.append(request)
                return httpx.Response(400, json={"ok": False, "error": "Give the answer text."})
            return super().handler(request)

    _app, client = make_app(Picky().tools())
    job_id = next(a["id"] for a in client.get("/approvals", headers=auth).json()["approvals"] if a["source"] == "openamika_job")
    response = client.post(f"/approvals/{job_id}", json={"decision": "approve"}, headers=auth)
    assert response.status_code == 502 and response.json()["error"] == "brain_refused"


# --- N5: an approved call whose tool run failed is not reported as a success ---

def test_tool_error_after_approve_is_tool_failed(make_app, auth):
    class Failing(FakeBrain):
        def handler(self, request):
            if request.url.path == "/api/build_f/tools/approve":
                self.requests.append(request)
                return httpx.Response(200, json={"ok": True, "result": "SMTP said no", "is_error": True})
            return super().handler(request)

    _app, client = make_app(Failing().tools())
    response = client.post(f"/approvals/{shown(client, auth, 'oc-p1')}", json={"decision": "approve"}, headers=auth)
    assert response.status_code == 200
    assert response.json() == {"ok": False, "result": "SMTP said no", "error": "tool_failed"}


# --- N6: a malformed brain status is "down", never a 500 ---

def test_malformed_brain_status_is_down_not_500(make_app, auth):
    for bad in ({"servers": ["x"]}, {"jobs": 5}, {"pending": "x"}, ["not", "a", "dict"]):
        fake = FakeBrain()
        fake.status = bad
        _app, client = make_app(fake.tools())
        approvals = client.get("/approvals", headers=auth)
        jobs = client.get("/jobs", headers=auth)
        assert approvals.status_code == 200 and approvals.json()["openamika"] == "down"
        assert jobs.status_code == 200 and jobs.json()["openamika"] == "down"


# --- N7: a job whose server name is shown cleaned can still be stopped ---

def test_job_with_a_long_or_odd_server_name_can_be_stopped(make_app, auth):
    odd = "helper  with [brackets] and a very long name that goes on and on"
    fake = ExactBrain(brain_status(pending=[], jobs=[_job(odd, "j9", state="running")]))
    _app, client = make_app(fake.tools())
    shown = client.get("/jobs", headers=auth).json()["jobs"][0]["server"]
    assert shown != odd
    response = client.post("/jobs/stop", json={"server": shown, "job": "j9"}, headers=auth)
    assert response.status_code == 200
    assert fake.actions()[-1][2] == {"server": odd, "job": "j9", "action": "stop"}


# --- N8: names in the body, so a "/" in a job id survives ---

def test_job_routes_by_body_keep_a_slash_in_the_job_id(make_app, auth, log_dir):
    fake = ExactBrain(brain_status(pending=[], jobs=[_job("hermes", "a/b", state="running")]))
    _app, client = make_app(fake.tools())
    assert client.post("/jobs/stop", json={"server": "hermes", "job": "a/b"}, headers=auth).status_code == 200
    assert client.post("/jobs/answer", json={"server": "hermes", "job": "a/b", "text": " Rome "}, headers=auth).status_code == 200
    assert [a[2] for a in fake.actions()] == [{"server": "hermes", "job": "a/b", "action": "stop"},
                                             {"server": "hermes", "job": "a/b", "action": "answer", "text": "Rome"}]
    assert client.post("/jobs/answer", json={"server": "hermes", "job": "a/b", "text": " "}, headers=auth).status_code == 422
    assert client.post("/jobs/stop", json={"server": "hermes"}, headers=auth).status_code == 422
    assert "Rome" not in read_log(log_dir)
