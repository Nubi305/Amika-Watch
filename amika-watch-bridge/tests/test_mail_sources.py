import asyncio
from datetime import timedelta

import pytest

from conftest import NOW, read_log
from mail_fakes import (ACCESS, NEW_ACCESS, REFRESH, TOKEN_KEY, USER, Clock, FakeGoogle, FakeMicrosoft, gmsg, gthread, omsg,
                        record, router)
from bridge.logging_setup import setup_logging
from bridge.mail_sources import (GMAIL_DAILY_UNITS, GMAIL_MAX_THREADS, GMAIL_PAGE_CAP, GMAIL_USER_UNITS_PER_S, GMAIL_UNITS,
                                 OUTLOOK_PAGE_CAP, SPEC_17_9_UNITS, GmailSource, OutlookSource, SourceDisconnected, SourceError,
                                 SourceNotConnected, SourceThrottled, build_gmail_reply, gmail_poll_units, retry_after_seconds)
from bridge.storage import Storage
from bridge.tokens import GoogleRefresher, MicrosoftRefresher, TokenStore


def run(coro):
    return asyncio.run(coro)


@pytest.fixture
def clock():
    return Clock(NOW)


@pytest.fixture
def logger(log_dir):
    return setup_logging(log_dir, [], to_stdout=False)


@pytest.fixture
def tokens(clock):
    storage = Storage(None)
    yield TokenStore(storage, TOKEN_KEY, clock)
    storage.close()


def gmail(tokens, clock, logger, google, connected=True, **record_kw):
    if connected:
        tokens.save("gmail", record(clock(), **record_kw))
    transport = router(google=google)
    return GmailSource(tokens, GoogleRefresher("cid", "csecret", transport), clock, logger, transport, clock.sleep)


def outlook(tokens, clock, logger, microsoft, connected=True, **record_kw):
    if connected:
        tokens.save("outlook", record(clock(), **record_kw))
    transport = router(microsoft=microsoft)
    return OutlookSource(tokens, MicrosoftRefresher("cid", "common", transport), clock, logger, transport, clock.sleep)


def ago(minutes):
    return NOW - timedelta(minutes=minutes)


def simple_threads(n, start=0):
    return [gthread(f"t{i}", gmsg(f"m{i}", f"Person {i} <p{i}@example.com>", f"subject {i}", f"snippet {i}", ago(i + 1)))
            for i in range(start, start + n)]


# ---- Gmail ----

def test_gmail_lists_inbox_last_24h_without_spam_trash_promotions(tokens, clock, logger):
    google = FakeGoogle(simple_threads(3))
    threads = run(gmail(tokens, clock, logger, google).fetch())
    listing = google.api_calls()[0]
    assert listing.url.path.endswith("/threads") and listing.url.params["labelIds"] == "INBOX"
    query = listing.url.params["q"]
    assert f"after:{int((NOW - timedelta(hours=24)).timestamp())}" in query
    assert "-in:spam" in query and "-in:trash" in query and "-category:promotions" in query
    assert listing.url.params["maxResults"] == "20"
    detail = google.api_calls()[1]
    assert detail.url.params["format"] == "metadata"
    assert set(detail.url.params.get_list("metadataHeaders")) >= {"From", "To", "Subject", "Date", "List-Unsubscribe"}
    assert detail.headers["Authorization"] == f"Bearer {ACCESS}"
    assert [t.thread_id for t in threads] == ["t0", "t1", "t2"]
    assert threads[0].sender_name == "Person 0" and threads[0].sender_email == "p0@example.com"


def test_gmail_follows_next_page_token_until_20_threads(tokens, clock, logger):
    google = FakeGoogle(simple_threads(30), page_size=12)
    source = gmail(tokens, clock, logger, google)
    threads = run(source.fetch())
    lists = [r for r in google.api_calls() if r.url.path.endswith("/threads")]
    assert len(threads) == GMAIL_MAX_THREADS == 20
    assert [r.url.params["maxResults"] for r in lists] == ["20", "8"]
    assert lists[1].url.params["pageToken"] == "12"
    assert source.last_units == gmail_poll_units(2, 20) == 220


def test_gmail_stops_when_there_is_no_next_page(tokens, clock, logger):
    google = FakeGoogle(simple_threads(5), page_size=3)
    threads = run(gmail(tokens, clock, logger, google).fetch())
    assert len(threads) == 5 and len([r for r in google.api_calls() if r.url.path.endswith("/threads")]) == 2


def test_gmail_skips_spam_trash_promotions_and_drafts(tokens, clock, logger):
    google = FakeGoogle([
        gthread("spam", gmsg("s1", "Prize Desk <win@example.org>", "You won", "claim now", ago(5), labels=("INBOX", "SPAM"))),
        gthread("promo", gmsg("p1", "Shop <deals@example.org>", "Sale", "50% off", ago(6), labels=("INBOX", "CATEGORY_PROMOTIONS"))),
        gthread("trash", gmsg("x1", "Old <old@example.org>", "old", "old", ago(7), labels=("TRASH",))),
        gthread("draft", gmsg("d0", "Dana Fox <dana@example.com>", "plans", "what time?", ago(30)),
                gmsg("d1", f"Me <{USER}>", "Re: plans", "half-written reply", ago(2), labels=("DRAFT",))),
    ])
    threads = run(gmail(tokens, clock, logger, google).fetch())
    assert [t.thread_id for t in threads] == ["draft"]
    assert threads[0].last_from_user is False and threads[0].snippet == "what time?"  # the draft is not the last message


def test_gmail_last_sender_attachments_and_snippet(tokens, clock, logger):
    google = FakeGoogle([
        gthread("t1",
                gmsg("a1", "Ana Ruiz <ana@example.com>", "photos", "Here are the photos", ago(120), mime="multipart/mixed",
                     parts=[{"mimeType": "text/plain", "filename": ""},
                            {"mimeType": "image/jpeg", "filename": "beach.jpg", "body": {"attachmentId": "ATT1", "size": 90000}}]),
                gmsg("a2", f"Me <{USER}>", "Re: photos", "Thanks! They&#39;re great", ago(60), labels=("INBOX", "SENT"),
                     to="Ana Ruiz <ana@example.com>")),
    ])
    thread = run(gmail(tokens, clock, logger, google).fetch())[0]
    assert thread.last_from_user is True
    assert thread.sender_email == "ana@example.com" and thread.sender_name == "Ana Ruiz"  # the other person, not the user
    assert thread.has_attachment is True and thread.snippet == "Thanks! They're great"
    assert thread.received_at == ago(60).replace(microsecond=0) and thread.received_at.utcoffset() == NOW.utcoffset()
    assert not [r for r in google.requests if "attachments" in r.url.path]  # flagged, never downloaded


def test_gmail_quota_arithmetic_of_spec_17_9():
    # Spec 17.9's own figures: 1 list (5) + 20 gets (100) = 105 units per hourly digest.
    assert gmail_poll_units(1, 20, SPEC_17_9_UNITS) == 105
    # With the threads.* costs this code assumes (10 each), still under the per-second limit at the worst case.
    worst = gmail_poll_units(GMAIL_PAGE_CAP, GMAIL_MAX_THREADS)
    assert worst == 230 < GMAIL_USER_UNITS_PER_S
    assert 24 * worst + 24 * GMAIL_UNITS["messages.send"] < GMAIL_DAILY_UNITS / 100_000


def test_gmail_rate_limit_403_is_throttling_too(tokens, clock, logger):
    google = FakeGoogle(simple_threads(1))
    google.statuses = [(403, {}), (403, {})]
    source = gmail(tokens, clock, logger, google)
    with pytest.raises(SourceThrottled):
        run(source.fetch())
    assert source.status() == "throttled" and clock.sleeps == [60.0]


# ---- Outlook ----

def test_outlook_query_pagination_and_conversation_key(tokens, clock, logger):
    messages = [omsg(f"m{i}", f"conv{i % 12}", f"Person {i}", f"p{i}@example.org", f"subject {i % 12}", f"preview {i}", ago(i + 1))
                for i in range(30)]
    microsoft = FakeMicrosoft(messages, page_size=10)
    threads = run(outlook(tokens, clock, logger, microsoft).fetch())
    pages = [r for r in microsoft.api_calls() if r.url.path.endswith("/me/messages")]
    first = pages[0].url.params
    assert first["$top"] == "20" and first["$orderby"] == "receivedDateTime desc"
    assert first["$filter"] == "receivedDateTime ge 2026-11-30T20:00:00Z"  # NOW is 15:00 EST = 20:00 UTC
    assert "internetMessageHeaders" in first["$select"] and "conversationId" in first["$select"]
    assert len(pages) == 3 and pages[1].url.params["$skiptoken"] == "10"
    assert len(threads) == 12
    newest = {t.thread_id: t for t in threads}["conv0"]
    assert newest.message_id == "m0" and newest.snippet == "preview 0"  # newest message of the conversation wins


def test_outlook_stops_at_20_conversations_and_page_cap(tokens, clock, logger):
    messages = [omsg(f"m{i}", f"conv{i}", "P", f"p{i}@example.org", "s", "p", ago(i + 1)) for i in range(100)]
    microsoft = FakeMicrosoft(messages, page_size=20)
    threads = run(outlook(tokens, clock, logger, microsoft).fetch())
    assert len(threads) == 20 and len([r for r in microsoft.api_calls() if r.url.path.endswith("/me/messages")]) == 1
    microsoft = FakeMicrosoft([omsg(f"m{i}", "same", "P", "p@example.org", "s", "p", ago(i + 1)) for i in range(100)], page_size=5)
    run(outlook(tokens, clock, logger, microsoft).fetch())
    assert len([r for r in microsoft.api_calls() if r.url.path.endswith("/me/messages")]) == OUTLOOK_PAGE_CAP


def test_outlook_skips_junk_deleted_drafts_and_knows_sent_items(tokens, clock, logger):
    microsoft = FakeMicrosoft([
        omsg("j", "cj", "Spammer", "x@example.org", "win", "win", ago(1), folder="folder-junk"),
        omsg("d", "cd", "Old", "o@example.org", "old", "old", ago(2), folder="folder-deleted"),
        omsg("dr", "cr", "Me", USER, "draft", "draft", ago(3), draft=True),
        omsg("a", "ca", "Kim Park", "kim@example.org", "lunch?", "lunch tomorrow?", ago(50)),
        omsg("b", "ca", "", "alias@example.net", "Re: lunch?", "sure", ago(10), folder="folder-sent", to="kim@example.org"),
    ])
    threads = run(outlook(tokens, clock, logger, microsoft, account="").fetch())
    assert [t.thread_id for t in threads] == ["ca"]
    assert threads[0].last_from_user is True and threads[0].sender_email == "kim@example.org"


def test_outlook_invites_and_attachments_are_badged(tokens, clock, logger):
    microsoft = FakeMicrosoft([
        omsg("i", "ci", "Lee Wong", "lee@example.org", "Planning sync", "Lee invited you", ago(5), invite=True),
        omsg("f", "cf", "Ravi Shah", "ravi@example.org", "contract", "see attached", ago(6), attachments=True),
    ])
    threads = {t.thread_id: t for t in run(outlook(tokens, clock, logger, microsoft).fetch())}
    assert threads["ci"].is_invite and not threads["ci"].has_attachment
    assert threads["cf"].has_attachment and not threads["cf"].is_invite


def test_outlook_never_follows_a_next_link_off_graph(tokens, clock, logger):
    messages = [omsg(f"m{i}", f"c{i}", "P", "p@example.org", "s", "p", ago(i + 1)) for i in range(4)]
    microsoft = FakeMicrosoft(messages, page_size=2, next_link_host="evil.example.com")
    threads = run(outlook(tokens, clock, logger, microsoft).fetch())
    assert len(threads) == 2 and all(r.url.host != "evil.example.com" for r in microsoft.requests)


# ---- 429 / Retry-After (spec 17.9) ----

def test_outlook_429_waits_retry_after_then_retries(tokens, clock, logger, log_dir):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim", "kim@example.org", "s", "p", ago(1))])
    microsoft.statuses = [(429, {"Retry-After": "7"})]
    threads = run(outlook(tokens, clock, logger, microsoft).fetch())
    assert len(threads) == 1 and clock.sleeps == [7.0]
    log = read_log(log_dir)
    assert "Outlook throttled, retrying" in log and '"retry_after_s": 7.0' in log


def test_outlook_retry_after_is_capped_at_60s_and_a_second_429_backs_off_without_crashing(tokens, clock, logger):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim", "kim@example.org", "s", "p", ago(1))])
    microsoft.statuses = [(429, {"Retry-After": "300"}), (429, {"Retry-After": "300"})]
    source = outlook(tokens, clock, logger, microsoft)
    with pytest.raises(SourceThrottled):
        run(source.fetch())
    assert clock.sleeps == [60.0] and source.status() == "throttled"
    calls = len(microsoft.api_calls())
    with pytest.raises(SourceThrottled):  # still inside the back-off: no call at all
        run(source.fetch())
    assert len(microsoft.api_calls()) == calls
    clock.advance(61)
    assert len(run(source.fetch())) == 1 and source.status() == "connected"


def test_retry_after_parsing():
    assert retry_after_seconds("12", NOW) == 12
    assert retry_after_seconds(None, NOW) == 60 and retry_after_seconds("soon", NOW) == 60
    assert retry_after_seconds("0", NOW) == 1
    http_date = (NOW + timedelta(seconds=30)).astimezone().strftime("%a, %d %b %Y %H:%M:%S %z")
    assert 29 <= retry_after_seconds(http_date, NOW) <= 31


# ---- tokens: refresh, disconnect ----

def test_expired_token_is_refreshed_before_the_call(tokens, clock, logger):
    google = FakeGoogle(simple_threads(1))
    source = gmail(tokens, clock, logger, google, expires_in=30)
    run(source.fetch())
    refresh = google.requests[0]
    assert refresh.url.host == "oauth2.googleapis.com" and b"grant_type=refresh_token" in refresh.content
    assert f"refresh_token={REFRESH}".replace("/", "%2F").encode() in refresh.content
    assert google.api_calls()[0].headers["Authorization"] == f"Bearer {NEW_ACCESS}"
    saved = tokens.load("gmail")
    assert saved.access_token == NEW_ACCESS and saved.refresh_token == REFRESH and saved.expires_at > NOW.timestamp() + 3000


def test_a_401_refreshes_once_and_retries(tokens, clock, logger):
    google = FakeGoogle(simple_threads(1))
    google.reject_access = {ACCESS}
    assert len(run(gmail(tokens, clock, logger, google).fetch())) == 1
    assert [r.url.host for r in google.requests][:3] == ["gmail.googleapis.com", "oauth2.googleapis.com", "gmail.googleapis.com"]


def test_refused_refresh_marks_the_source_disconnected(tokens, clock, logger, log_dir):
    google = FakeGoogle(simple_threads(1))
    google.token_answer = (400, {"error": "invalid_grant", "error_description": "Token has been expired or revoked."})
    source = gmail(tokens, clock, logger, google, expires_in=-10)
    with pytest.raises(SourceDisconnected):
        run(source.fetch())
    assert source.status() == "disconnected" and tokens.status("gmail") == "disconnected"
    before = len(google.requests)
    with pytest.raises(SourceDisconnected):  # no more calls until the user reconnects
        run(source.fetch())
    assert len(google.requests) == before
    log = read_log(log_dir)
    assert "invalid_grant" in log and "expired or revoked" not in log and REFRESH not in log


def test_microsoft_refresh_rotates_the_refresh_token(tokens, clock, logger):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim", "kim@example.org", "s", "p", ago(1))])
    run(outlook(tokens, clock, logger, microsoft, expires_in=0).fetch())
    form = microsoft.requests[0].content.decode()
    assert "grant_type=refresh_token" in form and "client_secret" not in form and "offline_access" in form
    assert tokens.load("outlook").refresh_token == "ROTATED-REFRESH"


def test_unreachable_token_endpoint_is_temporary_not_disconnected(tokens, clock, logger):
    import httpx

    def broken(request):
        raise httpx.ConnectError("no network", request=request)

    tokens.save("gmail", record(clock(), expires_in=0))
    transport = httpx.MockTransport(broken)
    source = GmailSource(tokens, GoogleRefresher("cid", "secret", transport), clock, logger, transport, clock.sleep)
    with pytest.raises(SourceError) as caught:
        run(source.fetch())
    assert caught.value.code == "token_endpoint_unreachable"
    assert source.status() == "error" and tokens.status("gmail") == "connected"


def test_not_connected_source_makes_no_calls(tokens, clock, logger):
    google = FakeGoogle(simple_threads(1))
    source = gmail(tokens, clock, logger, google, connected=False)
    with pytest.raises(SourceNotConnected):
        run(source.fetch())
    assert google.requests == [] and source.status() == "not_connected"


# ---- replies ----

def test_gmail_reply_goes_in_the_thread_to_the_from_address(tokens, clock, logger):
    google = FakeGoogle([gthread("t1", gmsg("m1", "Sarah Lee <sarah@example.com>", "dinner", "Still on for 7?", ago(30),
                                            headers={"Reply-To": "someone-else@example.org"},
                                            message_id="<abc@mail.example.com>", references="<root@mail.example.com>"))])
    source = gmail(tokens, clock, logger, google)
    thread = run(source.fetch())[0]
    run(source.send_reply(thread, "Yes, 7 works."))
    sent = google.sent[0]
    message = sent["message"]
    assert sent["threadId"] == "t1"
    assert message["To"] == "sarah@example.com"  # never the Reply-To the user did not see
    assert message["Subject"] == "Re: dinner"
    assert message["In-Reply-To"] == "<abc@mail.example.com>"
    assert message["References"] == "<root@mail.example.com> <abc@mail.example.com>"
    assert message.get_content().strip() == "Yes, 7 works."


def test_gmail_reply_headers_cannot_be_injected(tokens, clock, logger):
    google = FakeGoogle([gthread("t1", gmsg("m1", "Eve <eve@example.org>", "hello\r\nBcc: thief@example.net", "hi", ago(5),
                                            message_id="<x@y>\r\nBcc: thief@example.net"))])
    source = gmail(tokens, clock, logger, google)
    thread = run(source.fetch())[0]
    run(source.send_reply(thread, "Hi"))
    message = google.sent[0]["message"]
    assert message["Bcc"] is None and "thief" not in str(message["To"])
    assert "\n" not in message["Subject"] and message["In-Reply-To"] == "<x@y>"


def test_outlook_reply_uses_graph_reply_with_the_shown_sender(tokens, clock, logger):
    microsoft = FakeMicrosoft([omsg("m1", "c1", "Mike Chen", "mike@example.org", "code review", "Can you look?", ago(9),
                                    headers={"Reply-To": "elsewhere@example.net"})])
    source = outlook(tokens, clock, logger, microsoft)
    thread = run(source.fetch())[0]
    run(source.send_reply(thread, "Tonight."))
    message_id, body = microsoft.replies[0]
    assert message_id == "m1"
    assert body == {"message": {"toRecipients": [{"emailAddress": {"address": "mike@example.org"}}]}, "comment": "Tonight."}


def test_reply_raw_message_has_the_users_address_as_from(tokens, clock, logger):
    google = FakeGoogle([gthread("t1", gmsg("m1", "Sam <sam@example.com>", "Re: plan", "ok?", ago(5)))])
    thread = run(gmail(tokens, clock, logger, google).fetch())[0]
    import base64
    from email import message_from_bytes

    raw = message_from_bytes(base64.urlsafe_b64decode(build_gmail_reply(thread, "ok", USER)))
    assert raw["From"] == USER and raw["Subject"] == "Re: plan"


def test_fetch_log_has_counts_not_content(tokens, clock, logger, log_dir):
    google = FakeGoogle([gthread("t1", gmsg("m1", "Sarah Lee <sarah@example.com>", "SECRET-SUBJECT", "SECRET-SNIPPET", ago(5)))])
    run(gmail(tokens, clock, logger, google).fetch())
    log = read_log(log_dir)
    assert '"event": "mail_fetch"' in log and '"count": 1' in log
    for secret in ("SECRET-SUBJECT", "SECRET-SNIPPET", "sarah@example.com", ACCESS, REFRESH):
        assert secret not in log


def test_long_references_keep_whole_ids(tokens, clock, logger):
    refs = " ".join(f"<r{i}@mail.example.com>" for i in range(15))
    google = FakeGoogle([gthread("t1", gmsg("m1", "Sam <sam@example.com>", "plan", "ok?", ago(5), message_id="<last@x>", references=refs))])
    source = gmail(tokens, clock, logger, google)
    run(source.send_reply(run(source.fetch())[0], "ok"))
    sent = google.sent[0]["message"]["References"].split()
    assert sent == [f"<r{i}@mail.example.com>" for i in range(5, 15)] + ["<last@x>"]


# ---- review fixes (M5) ----

def test_a_throttled_send_is_not_waited_for_or_retried(tokens, clock, logger):
    """A confirmed send never sleeps on Retry-After and never re-sends: the iPhone gives up at 10 s and offers Retry."""
    microsoft = FakeMicrosoft([omsg("m1", "c1", "Mike Chen", "mike@example.org", "code review", "Can you look?", ago(9))])
    source = outlook(tokens, clock, logger, microsoft)
    thread = run(source.fetch())[0]
    microsoft.statuses = [(429, {"Retry-After": "45"})]
    with pytest.raises(SourceThrottled):
        run(source.send_reply(thread, "Tonight."))
    sends = [r for r in microsoft.api_calls() if r.method == "POST"]
    assert clock.sleeps == [] and len(sends) == 1 and microsoft.replies == []
    assert source.status() == "throttled"  # Retry-After is still honoured: no call before it passes
    clock.advance(46)
    run(source.send_reply(thread, "Tonight."))
    assert len(microsoft.replies) == 1


def test_a_gmail_rate_limited_send_is_not_retried(tokens, clock, logger):
    google = FakeGoogle([gthread("t1", gmsg("m1", "Sam <sam@example.com>", "plan", "ok?", ago(5)))])
    source = gmail(tokens, clock, logger, google)
    thread = run(source.fetch())[0]
    google.statuses = [(403, {"Retry-After": "30"})]
    with pytest.raises(SourceThrottled):
        run(source.send_reply(thread, "ok"))
    assert clock.sleeps == [] and google.sent == [] and len([r for r in google.api_calls() if r.method == "POST"]) == 1


def test_a_failed_outlook_folder_lookup_is_not_cached(tokens, clock, logger):
    """A Graph 5xx on a well-known folder must not leave junk unfiltered for the rest of the run."""
    microsoft = FakeMicrosoft([omsg("j", "cj", "Spammer", "x@example.org", "win", "win", ago(1), folder="folder-junk"),
                               omsg("a", "ca", "Kim Park", "kim@example.org", "lunch?", "lunch tomorrow?", ago(50))])
    microsoft.statuses = [(503, {})]  # the first call is the junkemail lookup
    source = outlook(tokens, clock, logger, microsoft)
    with pytest.raises(SourceError) as caught:
        run(source.fetch())
    assert caught.value.code == "http_503" and source.status() == "error"
    assert [t.thread_id for t in run(source.fetch())] == ["ca"]
    assert source._folders == {"junkemail": "folder-junk", "deleteditems": "folder-deleted", "sentitems": "folder-sent",
                               "inbox": "folder-inbox"}
    lookups = len([r for r in microsoft.api_calls() if "/mailFolders/" in r.url.path])
    run(source.fetch())  # a complete lookup is kept: no more folder calls
    assert len([r for r in microsoft.api_calls() if "/mailFolders/" in r.url.path]) == lookups


def test_a_missing_well_known_folder_is_remembered_as_absent(tokens, clock, logger):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim Park", "kim@example.org", "lunch?", "lunch tomorrow?", ago(50))])
    microsoft.statuses = [(404, {})]  # this mailbox has no junkemail folder
    source = outlook(tokens, clock, logger, microsoft)
    assert [t.thread_id for t in run(source.fetch())] == ["ca"]
    assert source._folders == {"deleteditems": "folder-deleted", "sentitems": "folder-sent", "inbox": "folder-inbox"}


@pytest.mark.parametrize("status,body", [(429, {"error": "temporarily_unavailable"}), (408, {}),
                                         (400, {"error": "temporarily_unavailable"})])
def test_a_throttled_token_endpoint_is_temporary_not_disconnected(tokens, clock, logger, status, body):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim", "kim@example.org", "s", "p", ago(1))])
    microsoft.token_answer = (status, body)
    source = outlook(tokens, clock, logger, microsoft, expires_in=0)
    with pytest.raises(SourceError) as caught:
        run(source.fetch())
    assert not isinstance(caught.value, SourceDisconnected)
    assert tokens.status("outlook") == "connected" and source.status() == "error"
    microsoft.token_answer = (200, {"access_token": NEW_ACCESS, "expires_in": 3600})
    assert len(run(source.fetch())) == 1 and source.status() == "connected"  # retried at the next refresh


def test_throttled_stays_reported_until_a_fetch_succeeds(tokens, clock, logger):
    microsoft = FakeMicrosoft([omsg("a", "ca", "Kim", "kim@example.org", "s", "p", ago(1))])
    microsoft.statuses = [(429, {"Retry-After": "5"}), (429, {"Retry-After": "5"})]
    source = outlook(tokens, clock, logger, microsoft)
    with pytest.raises(SourceThrottled):
        run(source.fetch())
    clock.advance(30)  # the wait is over, but nothing has been read since
    assert source.status() == "throttled"
    run(source.fetch())
    assert source.status() == "connected"


def test_a_spoofed_from_of_the_users_own_address_is_not_the_user(tokens, clock, logger):
    """Only Gmail's SENT label / Outlook's Sent Items say the user wrote it; a From header alone can be forged."""
    google = FakeGoogle([gthread("t1", gmsg("m1", f"Me <{USER}>", "Your account", "Click here to keep your mailbox", ago(5)))])
    assert run(gmail(tokens, clock, logger, google).fetch())[0].last_from_user is False
    microsoft = FakeMicrosoft([omsg("m1", "c1", "Me", USER, "Your account", "Click here", ago(5))])
    assert run(outlook(tokens, clock, logger, microsoft).fetch())[0].last_from_user is False
    # The user's real messages still count: Gmail SENT, Outlook Sent Items.
    google = FakeGoogle([gthread("t2", gmsg("a", "Ana <ana@example.com>", "hi", "hi", ago(9)),
                                 gmsg("b", f"Me <{USER}>", "Re: hi", "hello", ago(5), labels=("SENT",), to="ana@example.com"))])
    assert run(gmail(tokens, clock, logger, google).fetch())[0].last_from_user is True
    microsoft = FakeMicrosoft([omsg("a", "c2", "Ana", "ana@example.com", "hi", "hi", ago(9)),
                               omsg("b", "c2", "Me", USER, "Re: hi", "hello", ago(5), folder="folder-sent", to="ana@example.com")])
    assert run(outlook(tokens, clock, logger, microsoft).fetch())[0].last_from_user is True
