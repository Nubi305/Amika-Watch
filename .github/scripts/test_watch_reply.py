"""watch_reply.py: the real Bridge with the Gmail fake and the stand-in Watch, and the judge's verdict."""
from __future__ import annotations

import json
import socket
import subprocess
import sys
import time
from pathlib import Path

import httpx
import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import watch_reply as wr  # noqa: E402


def _port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


@pytest.fixture(scope="module")
def harness(tmp_path_factory):
    work = tmp_path_factory.mktemp("watch-reply")
    bridge, observer = _port(), _port()
    state = work / "state" / "state.json"
    proc = subprocess.Popen([sys.executable, str(HERE / "watch_reply.py"), "serve", "--bridge-port", str(bridge), "--observer-port",
                             str(observer), "--workdir", str(work / "bridge"), "--state-file", str(state)],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        for _ in range(120):
            try:
                if httpx.get(f"http://127.0.0.1:{bridge}/health", timeout=2).status_code == 200 and \
                        httpx.get(f"http://127.0.0.1:{observer}/ready", timeout=2).status_code == 200:
                    break
            except httpx.HTTPError:
                pass
            time.sleep(0.25)
        else:
            proc.kill()
            pytest.fail(f"the harness did not come up: {proc.communicate()[0][-2000:]}")
        yield {"bridge": f"http://127.0.0.1:{bridge}", "observer": f"http://127.0.0.1:{observer}", "state": state}
    finally:
        proc.terminate()
        proc.wait(20)


def _reply(h, thread: str, text: str, confirmed: bool = True) -> httpx.Response:
    def post(**more) -> httpx.Response:
        return httpx.post(f"{h['bridge']}/reply", headers={"X-API-Key": wr.API_KEY}, timeout=20,
                          json={"thread_id": thread, "source": "gmail", "text": text, "confirmed": confirmed, **more})
    asked = post()  # the Bridge sends nothing on this one: it asks, with a token for exactly this reply
    return post(confirm=asked.json()["confirm"]) if confirmed else asked


def _tell_watch(h, ask_id: str, success: bool, error: str = "") -> None:
    body = {"type": "reply_result", "id": ask_id, "thread_id": wr.THREAD, "timestamp": 1.0, "success": success, "error": error}
    assert httpx.post(f"{h['observer']}/watch", json=body, timeout=5).json() == {"ok": True}


def test_the_bridge_sends_in_the_thread_and_the_judge_passes(harness):
    assert httpx.post(f"{harness['bridge']}/reply", json={}, timeout=5).status_code == 401  # the key is checked
    assert _reply(harness, wr.THREAD, wr.SENT_TEXT, confirmed=False).status_code == 400
    assert _reply(harness, wr.THREAD, wr.SENT_TEXT).json() == {"success": True, "error": ""}
    assert _reply(harness, wr.UNKNOWN_THREAD, "gone").json() == {"success": False, "error": "unknown_thread"}
    for ask_id, ok, error in [("wr-sent", True, ""), ("wr-sent", True, ""), ("wr-unknown", False, "this message is no longer in the digest"),
                              ("wr-unconfirmed", False, "confirm the reply first"), ("wr-down", False, "Bridge offline - Check Mac is on")]:
        _tell_watch(harness, ask_id, ok, error)

    gmail = httpx.get(f"{harness['observer']}/gmail", timeout=5).json()
    assert len(gmail) == 1
    assert gmail[0]["thread_id"] == wr.THREAD and gmail[0]["text"] == wr.SENT_TEXT and gmail[0]["subject"] == "Re: Dinner on Friday?"
    assert gmail[0]["in_reply_to"] == "<m-dinner-1@mail.example.com>" and gmail[0]["to"] == "robin@example.com"
    assert wr.judge(harness["observer"]) == 0

    for _ in range(20):  # the UI test's copy, written twice a second
        if harness["state"].exists() and len(json.loads(harness["state"].read_text())["watch"]) == 5:
            break
        time.sleep(0.25)
    state = json.loads(harness["state"].read_text())
    assert state["gmail"] == gmail and len(state["watch"]) == 5
    assert {"event": "reply", "source": "gmail", "status": "sent", "thread_id": wr.THREAD} in state["replies"]


def _good():
    gmail = [{"thread_id": wr.THREAD, "text": wr.SENT_TEXT, "subject": "Re: Dinner on Friday?", "in_reply_to": "<m@x>",
              "references": "<m@x>", "to": "robin@example.com"}]
    watch = [{"type": "reply_result", "id": "wr-sent", "success": True, "error": ""},
             {"type": "reply_result", "id": "wr-unknown", "success": False, "error": "this message is no longer in the digest"},
             {"type": "reply_result", "id": "wr-unconfirmed", "success": False, "error": "confirm the reply first"},
             {"type": "reply_result", "id": "wr-down", "success": False, "error": "Bridge offline - Check Mac is on"}]
    replies = [{"event": "reply", "thread_id": wr.THREAD, "source": "gmail", "status": "sent"},
               {"event": "reply", "thread_id": wr.UNKNOWN_THREAD, "source": "gmail", "status": "unknown_thread"}]
    return gmail, watch, replies


def test_verdict_passes_only_the_whole_story():
    assert wr.verdict(*_good()) == []
    # The switch off: the app was handed nothing, so nothing happened.
    assert len(wr.verdict([], [], [])) >= 5
    gmail, watch, replies = _good()
    assert any("2 sends" in p for p in wr.verdict(gmail * 2, watch, replies))  # the retry sent a second email
    gmail, watch, replies = _good()
    gmail[0]["in_reply_to"] = ""
    assert any("not a reply in the thread" in p for p in wr.verdict(gmail, watch, replies))
    gmail, watch, replies = _good()
    watch[3]["success"] = True  # the Watch told "Sent" while the Bridge was down
    assert any("wr-down" in p for p in wr.verdict(gmail, watch, replies))
    gmail, watch, replies = _good()
    assert any("did not log the reply as sent" in p for p in wr.verdict(gmail, watch, replies[1:]))


def _log(a: str, b: str, extra: str = "") -> str:
    return (f"Test Case '-[AmikaPhoneUITests.PhoneWatchReplyUITests {wr.TESTS[0]}]' {a} (40.1 seconds).\n{extra}\n"
            f"Test Case '-[AmikaPhoneUITests.PhoneWatchReplyUITests {wr.TESTS[1]}]' {b} (12.0 seconds).\n")


def test_outcome_and_must_fail_read_xcodebuilds_lines():
    assert wr.outcome(_log("passed", "passed"), "passed") == []
    assert len(wr.outcome(_log("passed", "failed"), "passed")) == 1
    assert len(wr.outcome("BUILD FAILED", "passed")) == 2  # nothing ran: not a pass
    assert len(wr.outcome(_log("skipped", "skipped"), "passed")) == 2  # skipped (no AMIKA_WATCH_REPLY): not a pass
    told_nothing = "XCTAssertFalse failed - the Watch was told nothing for wr-sent"
    assert wr.outcome(_log("failed", "failed", told_nothing), "failed") == []
    assert len(wr.outcome(_log("failed", "failed", "launch timed out"), "failed")) == 1  # failed, but not for that reason
    assert len(wr.outcome(_log("passed", "failed", told_nothing), "failed")) == 1  # the switch off and a test passed
    assert wr.main(["must-fail", "/dev/null"]) == 1
