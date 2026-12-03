from datetime import timedelta

from conftest import NOW
from bridge.schemas import SNIPPET_MAX, DigestItem
from bridge.triage import PHONE_MAX, WATCH_MAX, WATCH_SNIPPET, build_digest, order_items, summary_line


def item(i, urgency="NEEDS_REPLY", minutes=0, snippet="hello", name="Sam Smith", subject="lunch"):
    return DigestItem(id=f"t{i}", sender_name=name, sender_email="s@example.com", subject=subject, snippet=snippet,
                      urgency=urgency, urgency_reason="r", received_at=(NOW - timedelta(minutes=minutes)).isoformat(),
                      source="gmail")


def test_mock_digest_shape_and_order(client, auth):
    r = client.get("/hourly-digest", headers=auth)
    assert r.status_code == 200
    d = r.json()
    assert d["needs_reply_count"] == 2 and d["waiting_count"] == 1
    assert [i["urgency"] for i in d["items"]] == ["NEEDS_REPLY", "NEEDS_REPLY", "WAITING", "DONE"]
    assert d["summary"].startswith("Sample mail, not yours. You have 2 that need you: Sarah about dinner, Mike about code review")
    assert "body" not in r.text


def test_needs_reply_first_then_newest_first():
    items = [item(1, "WAITING", 5), item(2, "NEEDS_REPLY", 50), item(3, "DONE", 1), item(4, "NEEDS_REPLY", 10)]
    assert [i.id for i in order_items(items)] == ["t4", "t2", "t1", "t3"]


def test_dedup_by_thread_keeps_newest():
    ordered = order_items([item(1, "NEEDS_REPLY", 30, snippet="old"), item(1, "WAITING", 2, snippet="new")])
    assert len(ordered) == 1 and ordered[0].snippet == "new"


def test_watch_gets_10_phone_gets_50_with_more_count():
    many = [item(i, minutes=i) for i in range(60)]
    watch = build_digest(many, NOW, "watch")
    phone = build_digest(many, NOW, "phone")
    assert len(watch.items) == WATCH_MAX and watch.more_count == 50
    assert len(phone.items) == PHONE_MAX and phone.more_count == 10
    assert watch.needs_reply_count == 60


def test_snippets_are_cut_to_120_on_watch_and_200_on_phone():
    long = [item(1, snippet="word " * 100)]
    assert len(build_digest(long, NOW, "watch").items[0].snippet) <= WATCH_SNIPPET
    assert len(build_digest(long, NOW, "phone").items[0].snippet) <= SNIPPET_MAX


def test_empty_digest_is_all_caught_up():
    d = build_digest([], NOW, "watch")
    assert d.items == [] and d.summary == "All caught up. Nothing needs you."


def test_summary_names_three_then_counts_the_rest():
    s = summary_line(order_items([item(i, minutes=i, name=f"P{i} X") for i in range(5)]))
    assert s == "You have 5 that need you: P0 about lunch, P1 about lunch, P2 about lunch, and 2 more."
    assert summary_line([item(1)]).startswith("You have 1 that needs you")


def test_etag_gives_304_until_something_changes(client, auth):
    first = client.get("/hourly-digest", headers=auth)
    etag = first.headers["ETag"]
    again = client.get("/hourly-digest", headers={**auth, "If-None-Match": etag})
    assert again.status_code == 304
    forced = client.get("/hourly-digest?force_refresh=true", headers={**auth, "If-None-Match": etag})
    assert forced.status_code == 200


def test_reply_needs_confirmation_then_moves_thread_to_waiting(client, auth):
    body = {"thread_id": "mock-g-1", "source": "gmail", "text": "Yes, 7 works."}
    refused = client.post("/reply", json=body, headers=auth)
    assert refused.status_code == 400 and refused.json()["error"] == "confirmation_required"
    sent = client.post("/reply", json={**body, "confirmed": True}, headers=auth)
    assert sent.status_code == 200 and sent.json() == {"success": True, "error": ""}
    d = client.get("/hourly-digest", headers=auth).json()
    sarah = next(i for i in d["items"] if i["id"] == "mock-g-1")
    assert sarah["urgency"] == "WAITING" and d["needs_reply_count"] == 1


def test_reply_to_unknown_thread_is_404(client, auth):
    r = client.post("/reply", json={"thread_id": "nope", "source": "outlook", "text": "hi", "confirmed": True}, headers=auth)
    assert r.status_code == 404 and r.json()["success"] is False


def test_digest_log_has_ids_not_snippets(client, auth, log_dir):
    from conftest import read_log

    client.get("/hourly-digest", headers=auth)
    client.post("/reply", json={"thread_id": "mock-g-1", "source": "gmail", "text": "SECRET-REPLY-TEXT", "confirmed": True}, headers=auth)
    log = read_log(log_dir)
    assert "digest_id" in log and "mock-g-1" in log
    assert "Are we still on" not in log and "SECRET-REPLY-TEXT" not in log
