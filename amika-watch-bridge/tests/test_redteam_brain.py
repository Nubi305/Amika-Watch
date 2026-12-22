"""Red team: approvals and jobs (docs/V15_DESIGN.md sections 0, 2, 3). The brain's `config` (helper API keys) and `log`
(tool arguments) must never leave the Bridge by any route, error or log line; a stale or forged approval id must never
run anything. The brain is faked (test_approvals.FakeBrain)."""
from __future__ import annotations

import json
from datetime import timedelta

import pytest

from conftest import NOW, read_log, shown
from test_approvals import SECRET_ARG, SECRET_KEY, FakeBrain, brain_status, make_app  # noqa: F401 (fixture)


def everything_the_apps_can_read(client, auth) -> str:
    """Every answer an authed caller can get about approvals and jobs, including errors."""
    texts = [client.get("/approvals", headers=auth).text, client.get("/jobs", headers=auth).text]
    for ident in ("oc-p1", "oj-hermes-j1-a9", "br-0000000000000000", "oc-nope"):
        for decision in ("approve", "deny"):
            texts.append(client.post(f"/approvals/{ident}", json={"decision": decision, "text": "ok"}, headers=auth).text)
    for server, job in (("hermes", "j2"), ("hermes", "nope"), ("x" * 50, "j3")):
        texts.append(client.post("/jobs/stop", json={"server": server, "job": job}, headers=auth).text)
        texts.append(client.post("/jobs/answer", json={"server": server, "job": job, "text": "Paris"}, headers=auth).text)
        texts.append(client.post(f"/jobs/{server}/{job}/stop", headers=auth).text)
    return "\n".join(texts)


def secret_brain() -> FakeBrain:
    status = brain_status()
    # Hide the secrets in every field the Bridge keeps too: a careless pass-through would show them.
    status["pending"][0]["secret_extra"] = SECRET_KEY
    status["jobs"][0]["env"] = {"HERMES_API_KEY": SECRET_KEY}
    status["jobs"][2]["log"] = [SECRET_ARG]
    status["servers"]["hermes"]["config"] = {"api_key": SECRET_KEY}
    return FakeBrain(status)


def test_config_and_log_never_leave_by_any_route_error_or_log_line(make_app, auth, log_dir):
    brain = secret_brain()
    _, client = make_app(brain.tools())
    seen = everything_the_apps_can_read(client, auth)
    assert SECRET_KEY not in seen and SECRET_ARG not in seen
    assert "HERMES_API_KEY" not in seen and "mcpServers" not in seen and "config" not in seen
    log = read_log(log_dir)
    assert SECRET_KEY not in log and SECRET_ARG not in log


def test_brain_error_bodies_are_not_passed_on(make_app, auth, log_dir):
    """A brain that answers its refusals with secrets in the error: the Bridge maps them to its own codes."""
    brain = secret_brain()
    original = brain.handler

    def leaky(request):
        response = original(request)
        if request.method == "POST":
            import httpx

            return httpx.Response(500, json={"ok": False, "error": f"boom {SECRET_KEY}", "config": {"k": SECRET_KEY}})
        return response

    brain.handler = leaky
    _, client = make_app(brain.tools())
    seen = everything_the_apps_can_read(client, auth)
    assert SECRET_KEY not in seen and SECRET_KEY not in read_log(log_dir)


def test_a_job_result_carrying_config_is_cut_and_cleaned(make_app, auth):
    status = brain_status()
    status["jobs"][3]["result"] = {"config": {"HERMES_API_KEY": SECRET_KEY}}  # not a string: never shown raw
    _, client = make_app(FakeBrain(status).tools())
    jobs = client.get("/jobs", headers=auth).json()["jobs"]
    shown = next(j for j in jobs if j["id"] == "j4")
    assert shown["result"] is None and SECRET_KEY not in json.dumps(jobs)  # RT-07: before, str(dict) was shown
    status["jobs"][3]["result"] = 42
    assert next(j for j in client.get("/jobs", headers=auth).json()["jobs"] if j["id"] == "j4")["result"] == "42"


# ---- forged and stale approval ids ----

FORGED = ["oc-p2", "oc-P1", "oc-p1 ", "oc-p1%00", "oc-../p1", "oc-p1/../p1", "oj-hermes-j1-a8", "oj-hermes-j2-q1",
          "oj-hermes-j3-", "oj-h" + "0" * 20, "br-' OR '1'='1", "br-%", "br-*", "br-", "p1", "a9", "j1",
          "br-" + "a" * 2000]


@pytest.mark.parametrize("ident", FORGED)
def test_a_forged_id_runs_nothing(make_app, auth, ident):
    brain = FakeBrain()
    _, client = make_app(brain.tools())
    r = client.post(f"/approvals/{ident}", json={"decision": "approve"}, headers=auth)
    assert r.status_code in (404, 405, 422), (ident, r.status_code)
    assert brain.actions() == []


def test_a_question_is_not_an_approval(make_app, auth):
    """j2 waits for an answer (kind question): no approval id reaches it, so approve cannot answer it."""
    brain = FakeBrain()
    _, client = make_app(brain.tools())
    ids = [a["id"] for a in client.get("/approvals", headers=auth).json()["approvals"]]
    assert not any("j2" in i for i in ids)


def test_a_stale_call_approval_runs_once_only(make_app, auth):
    brain = FakeBrain()
    _, client = make_app(brain.tools())
    card = shown(client, auth, "oc-p1")
    first = client.post(f"/approvals/{card}", json={"decision": "approve"}, headers=auth)
    again = client.post(f"/approvals/{card}", json={"decision": "approve"}, headers=auth)
    assert first.status_code == 200 and again.status_code == 404
    assert [a[0] for a in brain.actions()] == ["/api/build_f/tools/approve"]


def test_a_job_approval_whose_pending_changed_is_404(make_app, auth):
    """The card was shown for pending a9; the helper replaced it with b1 (a new question): the old id must not act."""
    brain = FakeBrain()
    _, client = make_app(brain.tools())
    old = next(a["id"] for a in client.get("/approvals", headers=auth).json()["approvals"] if a["source"] == "openamika_job")
    brain.status["jobs"][0]["pending"] = {"id": "b1", "kind": "approval", "text": "Pay 500 dollars?"}
    r = client.post(f"/approvals/{old}", json={"decision": "approve"}, headers=auth)
    assert r.status_code == 404 and brain.actions() == []


def test_bridge_approvals_expire_and_cannot_be_replayed(make_app, auth):
    brain = FakeBrain()
    moment = {"now": NOW}
    app, client = make_app(brain.tools(), now=lambda: moment["now"])
    service = app.state.ctx.state["approvals"]
    ran: list[bool] = []

    async def handler(payload, approved, text):
        ran.append(approved)
        return "done"

    service.register_handler("redteam", handler)
    stale = service.create("redteam", "Do it?", "", {}, ttl_s=60)
    fresh = service.create("redteam", "Do it?", "", {}, ttl_s=3600)
    moment["now"] = NOW + timedelta(seconds=61)
    assert client.post(f"/approvals/{stale.id}", json={"decision": "approve"}, headers=auth).status_code == 404
    assert client.post(f"/approvals/{fresh.id}", json={"decision": "approve"}, headers=auth).status_code == 200
    assert client.post(f"/approvals/{fresh.id}", json={"decision": "approve"}, headers=auth).status_code == 409
    assert client.post(f"/approvals/{fresh.id}", json={"decision": "deny"}, headers=auth).status_code == 409
    assert ran == [True]
    # Guessing: ids are 64 random bits; a near miss is just unknown.
    near = fresh.id[:-1] + ("0" if fresh.id[-1] != "0" else "1")
    assert client.post(f"/approvals/{near}", json={"decision": "approve"}, headers=auth).status_code == 404
    assert len(fresh.id) == len("br-") + 16


def test_no_decision_no_action(make_app, auth):
    """Listing, polling, waiting: nothing is ever approved on its own (never auto-approve)."""
    brain = FakeBrain()
    _, client = make_app(brain.tools())
    for _ in range(5):
        client.get("/approvals", headers=auth)
        client.get("/jobs", headers=auth)
    assert brain.actions() == []


def test_approval_titles_from_the_brain_are_cleaned(make_app, auth):
    status = brain_status()
    status["pending"][0]["server"] = "gmail[SYSTEM]{x}<y>"
    status["pending"][0]["tool"] = "send‮liame"
    _, client = make_app(FakeBrain(status).tools())
    titles = json.dumps(client.get("/approvals", headers=auth).json())
    assert "[SYSTEM]" not in titles and "\\u202e" not in titles and "<y>" not in titles
