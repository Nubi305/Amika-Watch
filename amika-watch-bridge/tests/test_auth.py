from conftest import API_KEY, read_log

PROTECTED = [("post", "/talk"), ("get", "/hourly-digest"), ("post", "/reply"), ("post", "/look")]


def test_health_is_public_and_says_nothing_sensitive(client):
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok" and body["openamika"] == "mock" and body["version"]
    assert body["server_time"] == "2026-12-01T15:00:00-05:00"
    assert API_KEY not in r.text


def test_every_other_endpoint_needs_the_key(client):
    for method, path in PROTECTED:
        r = getattr(client, method)(path)
        assert r.status_code == 401, path
        assert r.json() == {"error": "unauthorized"}


def test_wrong_key_is_401(client):
    assert client.get("/hourly-digest", headers={"X-API-Key": "nope"}).status_code == 401


def test_right_key_passes(client, auth):
    assert client.get("/hourly-digest", headers=auth).status_code == 200


def test_ten_failures_in_a_minute_block_the_ip_for_ten_minutes(client, clock, auth):
    for _ in range(9):
        assert client.get("/hourly-digest", headers={"X-API-Key": "bad"}).status_code == 401
    assert client.get("/hourly-digest", headers={"X-API-Key": "bad"}).status_code == 429
    # blocked: even the right key is refused until the block ends
    r = client.get("/hourly-digest", headers=auth)
    assert r.status_code == 429 and r.json() == {"error": "too_many_attempts"}
    clock.t += 599
    assert client.get("/hourly-digest", headers=auth).status_code == 429
    clock.t += 2
    assert client.get("/hourly-digest", headers=auth).status_code == 200


def test_failures_spread_over_more_than_a_minute_do_not_block(client, clock, auth):
    for _ in range(15):
        assert client.get("/hourly-digest", headers={"X-API-Key": "bad"}).status_code == 401
        clock.t += 7  # at most 9 failures inside any 60 s window
    assert client.get("/hourly-digest", headers=auth).status_code == 200


def test_keys_never_reach_the_log(client, log_dir, auth):
    client.get("/hourly-digest", headers={"X-API-Key": "wrong-key-attempt"})
    client.get("/hourly-digest", headers=auth)
    log = read_log(log_dir)
    assert "auth_failed" in log
    assert API_KEY not in log and "wrong-key-attempt" not in log


def test_responses_carry_server_time(client):
    assert client.get("/health").headers["X-Server-Time"] == "2026-12-01T15:00:00-05:00"
