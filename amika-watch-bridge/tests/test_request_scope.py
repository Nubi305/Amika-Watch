"""bridge/request_scope.py: one TALK_TIMEOUT_S budget per request, counted from its arrival, and steps that run only
once the response has gone out."""
from __future__ import annotations

import asyncio
import logging
import time

from bridge import request_scope
from bridge.logging_setup import setup_logging
from conftest import read_log


def run_request(endpoint, path="/talk", logger=None):
    """Runs `endpoint(send)` behind RequestScopeMiddleware; returns what was sent, each with the monotonic time."""
    sent = []

    async def app(scope, receive, send):
        await endpoint(send)

    async def send(message):
        sent.append((message["type"], time.monotonic()))

    async def receive():
        return {"type": "http.request", "body": b"", "more_body": False}

    middleware = request_scope.RequestScopeMiddleware(app, logger=logger)
    asyncio.run(middleware({"type": "http", "path": path}, receive, send))
    return sent


async def respond(send, status=200):
    await send({"type": "http.response.start", "status": status, "headers": []})
    await send({"type": "http.response.body", "body": b"{}", "more_body": False})


def test_outside_a_request_the_whole_budget_is_left_and_nothing_is_queued():
    async def hook(_scope):
        raise AssertionError("never queued")

    assert request_scope.remaining(10) == 10
    assert request_scope.after_response(hook) is False and request_scope.current() is None


def test_the_budget_counts_from_the_arrival_and_steps_run_after_the_last_byte():
    seen = {}

    async def endpoint(send):
        await asyncio.sleep(0.2)  # e.g. speech to text
        seen["left"] = request_scope.remaining(1.0)

        async def after(scope):
            seen["ran_at"] = time.monotonic()
            seen["in_time"] = scope.delivered_within(1.0)
            seen["too_late_for_0.1"] = scope.delivered_within(0.1)

        assert request_scope.after_response(after) is True
        await respond(send)

    sent = run_request(endpoint)
    assert 0.7 < seen["left"] < 0.81
    assert seen["ran_at"] >= sent[-1][1]  # after the response's last byte was handed over
    assert seen["in_time"] is True and seen["too_late_for_0.1"] is False


def test_an_error_response_does_not_count_as_delivered():
    seen = {}

    async def endpoint(send):
        async def after(scope):
            seen["status"], seen["delivered"] = scope.status, scope.delivered_within(10)

        request_scope.after_response(after)
        await respond(send, status=503)

    run_request(endpoint)
    assert seen == {"status": 503, "delivered": False}


def test_a_response_that_never_finished_does_not_count_as_delivered():
    seen = {}

    async def endpoint(send):
        async def after(scope):
            seen["delivered"] = scope.delivered_within(10)

        request_scope.after_response(after)
        await send({"type": "http.response.start", "status": 200, "headers": []})
        await send({"type": "http.response.body", "body": b"{", "more_body": True})
        raise ConnectionError("client went away")

    try:
        run_request(endpoint)
    except ConnectionError:
        pass
    assert seen == {"delivered": False}


def test_a_failing_step_is_logged_without_its_details(log_dir):
    logger = setup_logging(log_dir, ["k"], to_stdout=False)

    async def endpoint(send):
        async def broken(_scope):
            raise RuntimeError("secret words")

        request_scope.after_response(broken)
        await respond(send)

    sent = run_request(endpoint, logger=logger)
    assert [kind for kind, _ in sent] == ["http.response.start", "http.response.body"]
    log = read_log(log_dir)
    assert "after_response_failed" in log and "secret words" not in log


def test_other_connections_pass_straight_through():
    calls = []

    async def app(scope, receive, send):
        calls.append(request_scope.current())

    middleware = request_scope.RequestScopeMiddleware(app, logger=logging.getLogger("t"))
    asyncio.run(middleware({"type": "lifespan"}, None, None))
    assert calls == [None]
