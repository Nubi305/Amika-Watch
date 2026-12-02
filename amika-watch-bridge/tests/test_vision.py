import base64
import os

import pytest

from conftest import read_log
from bridge.vision import COULD_NOT_SEE, PhotoError, photo_in_memory

JPEG = b"\xff\xd8\xff\xe0" + b"\x10" * 2000 + b"\xff\xd9"
JPEG_B64 = base64.b64encode(JPEG).decode()


def files_under(root):
    return sorted(os.path.join(d, f) for d, _, fs in os.walk(root) for f in fs)


def test_look_describes_and_reports_photo_deleted(client, auth):
    r = client.post("/look", json={"photo_base64": JPEG_B64}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["photo_taken"] is True and body["photo_deleted"] is True and body["error"] == ""
    assert "Mock vision" in body["description"]


def test_photo_buffer_is_zeroed_after_use_and_after_errors():
    with photo_in_memory(JPEG_B64, 1_000_000) as photo:
        held = photo
        assert bytes(held[:3]) == b"\xff\xd8\xff"
    assert len(held) == 0
    with pytest.raises(RuntimeError):
        with photo_in_memory(JPEG_B64, 1_000_000) as photo:
            held = photo
            raise RuntimeError("vision crashed")
    assert len(held) == 0


class Spy:
    def __init__(self):
        self.seen = None

    async def describe(self, photo):
        self.seen = photo
        raise RuntimeError("model fell over")


def test_vision_failure_says_so_and_still_deletes(make_client, auth):
    spy = Spy()
    client = make_client(describer=spy)
    r = client.post("/look", json={"photo_base64": JPEG_B64}, headers=auth)
    assert r.status_code == 200
    assert r.json()["description"] == COULD_NOT_SEE and r.json()["error"] == "vision_failed"
    assert r.json()["photo_deleted"] is True
    assert len(spy.seen) == 0  # the very buffer vision saw is wiped


def test_look_writes_nothing_to_disk(client, auth, tmp_path, log_dir):
    before = [f for f in files_under(tmp_path) if not f.startswith(str(log_dir))]
    client.post("/look", json={"photo_base64": JPEG_B64}, headers=auth)
    after = [f for f in files_under(tmp_path) if not f.startswith(str(log_dir))]
    assert before == after
    log = read_log(log_dir)
    assert '"photo_deleted": true' in log and JPEG_B64[:40] not in log


def test_no_photo_means_the_phone_must_take_one(client, auth):
    r = client.post("/look", json={}, headers=auth)
    assert r.status_code == 400 and r.json()["error"] == "photo_required" and r.json()["photo_taken"] is False


def test_bad_base64_and_oversize_are_refused(client, auth):
    assert client.post("/look", json={"photo_base64": "not base64!!"}, headers=auth).json()["error"] == "photo_not_base64"
    huge = base64.b64encode(b"\xff\xd8\xff" + b"0" * 1_100_000).decode()
    r = client.post("/look", json={"photo_base64": huge}, headers=auth)
    assert r.status_code == 413 and r.json()["error"] == "photo_too_large"


def test_empty_photo_is_refused():
    with pytest.raises(PhotoError) as caught:
        with photo_in_memory("", 100):
            pass
    assert caught.value.error == "photo_empty"
