"""asc_check.py with a made-up key made here and a fake App Store Connect: no network, no real key."""
import base64
import json
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import asc_check  # noqa: E402

BUNDLE = "org.example.amikawatch"


@pytest.fixture
def key(tmp_path):
    path = tmp_path / "AuthKey_MADEUP.p8"
    subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out",
                    str(path)], check=True, capture_output=True, timeout=60)
    return path


def unb64(text: str) -> bytes:
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def raw_to_der(raw: bytes) -> bytes:
    def integer(n: bytes) -> bytes:
        n = n.lstrip(b"\0") or b"\0"
        if n[0] & 0x80:
            n = b"\0" + n
        return bytes([2, len(n)]) + n
    body = integer(raw[:32]) + integer(raw[32:])
    return bytes([0x30, len(body)]) + body


def test_the_token_is_an_es256_jwt_that_the_key_verifies(key, tmp_path):
    jwt = asc_check.token(str(key), "MADEUPKEY1", "00000000-0000-0000-0000-000000000000", now=1_800_000_000)
    head, body, signature = jwt.split(".")
    assert json.loads(unb64(head)) == {"alg": "ES256", "kid": "MADEUPKEY1", "typ": "JWT"}
    assert json.loads(unb64(body)) == {"iss": "00000000-0000-0000-0000-000000000000", "iat": 1_800_000_000,
                                       "exp": 1_800_001_200, "aud": "appstoreconnect-v1"}
    raw = unb64(signature)
    assert len(raw) == 64
    public = tmp_path / "public.pem"
    subprocess.run(["openssl", "pkey", "-in", str(key), "-pubout", "-out", str(public)], check=True, timeout=60)
    (tmp_path / "sig.der").write_bytes(raw_to_der(raw))
    verified = subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(public), "-signature",
                               str(tmp_path / "sig.der")], input=f"{head}.{body}".encode(), capture_output=True,
                              timeout=60)
    assert verified.returncode == 0, verified.stderr


@pytest.mark.parametrize("r,s", [(b"\x80" + b"\1" * 31, b"\0\0" + b"\2" * 30), (b"\1" * 32, b"\xff" * 32)])
def test_der_signatures_with_padded_or_short_integers_become_64_bytes(r, s):
    assert asc_check.der_to_raw(raw_to_der(r + s)) == r + s


@pytest.mark.parametrize("bad", [b"", b"\x31\x06\x02\x01\x01\x02\x01\x01", b"\x30\x06\x03\x01\x01\x02\x01\x01"])
def test_a_broken_signature_is_refused(bad):
    with pytest.raises((ValueError, IndexError)):
        asc_check.der_to_raw(bad)


def fake(apps=(), ids=(), status=None):
    asked = []

    def get(path):
        asked.append(path)
        if status:
            raise asc_check.Refused(status)
        if path.startswith("/v1/apps?"):
            return {"data": [{"attributes": {"bundleId": b}} for b in apps]}
        return {"data": [{"attributes": {"identifier": i}} for i in ids]}
    return get, asked


def test_an_app_record_in_this_team_means_ready():
    get, asked = fake(apps=[BUNDLE])
    ready, line = asc_check.check(BUNDLE, get)
    assert ready and BUNDLE in line
    assert asked == [f"/v1/apps?filter[bundleId]={BUNDLE}&fields[apps]=bundleId,name"]


def test_a_registered_bundle_id_without_a_record_asks_for_the_record():
    ready, line = asc_check.check(BUNDLE, fake(ids=[BUNDLE])[0])
    assert not ready and "New App" in line and "no app record" in line


def test_a_bundle_id_the_team_doesnt_hold_asks_for_a_new_prefix():
    ready, line = asc_check.check(BUNDLE, fake(apps=[BUNDLE + ".other"], ids=[BUNDLE + ".watchkitapp"])[0])
    assert not ready and "AMIKA_BUNDLE_PREFIX to a new prefix" in line and "free Apple ID" in line


@pytest.mark.parametrize("status,words", [(401, "refused the API key"), (403, "Admin role"), (500, "answered 500")])
def test_a_refusal_says_what_to_fix_and_never_the_token(status, words):
    ready, line = asc_check.check(BUNDLE, fake(status=status)[0])
    assert not ready and words in line and "Bearer" not in line


def test_main_without_four_arguments_prints_usage(capsys):
    assert asc_check.main(["asc_check.py"]) == 2
    assert "asc_check.py <bundle id>" in capsys.readouterr().out
