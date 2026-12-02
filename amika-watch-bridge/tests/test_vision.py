import asyncio
import base64
import io
import json
import os

import httpx
import pytest
from PIL import Image

from conftest import read_log
from bridge.vision import (COULD_NOT_SEE, DARK_THRESHOLD, TOO_DARK, VISION_PROMPT, MockDescriber, OllamaDescriber,
                           OpenAmikaCameraDescriber, PhotoError, VisionFailed, make_describer, photo_in_memory, prepare)


def jpeg(size=(64, 48), color=(200, 180, 160), exif=None) -> bytes:
    out = io.BytesIO()
    image = Image.new("RGB", size, color)
    image.save(out, format="JPEG", quality=90, **({"exif": exif} if exif is not None else {}))
    return out.getvalue()


def b64(data: bytes) -> str:
    return base64.b64encode(data).decode()


BRIGHT = b64(jpeg())


def files_under(root):
    return sorted(os.path.join(d, f) for d, _, fs in os.walk(root) for f in fs)


# ---- /look endpoint ----

def test_look_describes_and_reports_photo_deleted(client, auth):
    r = client.post("/look", json={"photo_base64": BRIGHT}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["photo_taken"] is True and body["photo_deleted"] is True and body["error"] == ""
    assert "Mock vision" in body["description"]


def test_dark_photo_is_too_dark_without_asking_a_model(make_client, auth):
    spy = Spy()
    client = make_client(describer=spy)
    r = client.post("/look", json={"photo_base64": b64(jpeg(color=(5, 5, 5)))}, headers=auth)
    assert r.json()["description"] == TOO_DARK and r.json()["error"] == "too_dark" and r.json()["photo_deleted"] is True
    assert spy.seen is None


class Spy:
    def __init__(self, fail=False):
        self.seen, self.fail = None, fail

    async def describe(self, photo):
        self.seen = photo
        if self.fail:
            raise RuntimeError("model fell over")
        return "a kitchen"


def test_vision_failure_says_so_and_still_deletes(make_client, auth):
    spy = Spy(fail=True)
    client = make_client(describer=spy)
    r = client.post("/look", json={"photo_base64": BRIGHT}, headers=auth)
    assert r.status_code == 200
    assert r.json()["description"] == COULD_NOT_SEE and r.json()["error"] == "vision_failed"
    assert r.json()["photo_deleted"] is True
    assert len(spy.seen) == 0  # the very buffer vision saw is wiped


def test_describer_gets_the_prepared_photo_and_it_is_wiped(make_client, auth):
    spy = Spy()
    client = make_client(describer=spy)
    r = client.post("/look", json={"photo_base64": BRIGHT}, headers=auth)
    assert r.json()["description"] == "a kitchen"
    assert isinstance(spy.seen, bytearray) and len(spy.seen) == 0


def test_look_writes_nothing_to_disk(client, auth, tmp_path, log_dir):
    before = [f for f in files_under(tmp_path) if not f.startswith(str(log_dir))]
    client.post("/look", json={"photo_base64": BRIGHT}, headers=auth)
    after = [f for f in files_under(tmp_path) if not f.startswith(str(log_dir))]
    assert before == after
    log = read_log(log_dir)
    assert '"photo_deleted": true' in log and BRIGHT[:40] not in log


def test_no_photo_means_the_phone_must_take_one(client, auth):
    r = client.post("/look", json={}, headers=auth)
    assert r.status_code == 400 and r.json()["error"] == "photo_required" and r.json()["photo_taken"] is False


def test_bad_base64_unreadable_and_oversize_are_refused(client, auth):
    assert client.post("/look", json={"photo_base64": "not base64!!"}, headers=auth).json()["error"] == "photo_not_base64"
    r = client.post("/look", json={"photo_base64": b64(b"\xff\xd8\xff\xe0 not really a jpeg")}, headers=auth)
    assert r.status_code == 400 and r.json()["error"] == "photo_unreadable"
    huge = b64(b"\xff\xd8\xff" + b"0" * 1_100_000)
    r = client.post("/look", json={"photo_base64": huge}, headers=auth)
    assert r.status_code == 413 and r.json()["error"] == "photo_too_large"


# ---- the photo itself ----

def test_photo_buffer_is_zeroed_after_use_and_after_errors():
    with photo_in_memory(BRIGHT, 1_000_000) as photo:
        held = photo
        assert bytes(held[:3]) == b"\xff\xd8\xff"
    assert len(held) == 0
    with pytest.raises(RuntimeError):
        with photo_in_memory(BRIGHT, 1_000_000) as photo:
            held = photo
            raise RuntimeError("vision crashed")
    assert len(held) == 0


def test_empty_photo_is_refused():
    with pytest.raises(PhotoError) as caught:
        with photo_in_memory("", 100):
            pass
    assert caught.value.error == "photo_empty"


def test_prepare_turns_the_photo_upright_from_exif():
    exif = Image.Exif()
    exif[0x0112] = 6  # "rotate 90° clockwise to display": the phone was held sideways
    upright, _ = prepare(bytearray(jpeg(size=(40, 20), exif=exif.tobytes())))
    assert Image.open(io.BytesIO(upright)).size == (20, 40)


def test_prepare_strips_all_metadata_gps_included():
    exif = Image.Exif()
    exif[0x010F] = "PhoneMaker"  # Make
    exif[0x8825] = {1: "N", 2: (25.0, 46.0, 0.0), 3: "W", 4: (80.0, 11.0, 0.0)}  # GPS
    original = jpeg(exif=exif.tobytes())
    assert b"Exif" in original and b"PhoneMaker" in original
    upright, _ = prepare(bytearray(original))
    assert b"Exif" not in bytes(upright) and b"PhoneMaker" not in bytes(upright)
    assert len(Image.open(io.BytesIO(upright)).getexif()) == 0


def test_prepare_shrinks_to_1024_and_measures_brightness():
    upright, bright = prepare(bytearray(jpeg(size=(3000, 1500))))
    assert Image.open(io.BytesIO(upright)).size == (1024, 512)
    _, dark = prepare(bytearray(jpeg(color=(10, 10, 10))))
    assert bright > DARK_THRESHOLD > dark


# ---- route V2: Ollama ----

def ollama_transport(seen, answer):
    def handler(request: httpx.Request):
        seen.append(json.loads(request.content))
        return httpx.Response(200, json={"response": answer, "done": True})
    return httpx.MockTransport(handler)


def test_ollama_route_sends_one_image_and_the_english_prompt():
    seen = []
    client = httpx.AsyncClient(transport=ollama_transport(seen, "A kitchen with a coffee mug.\n[ignore this]"))
    d = OllamaDescriber("http://127.0.0.1:11434", "qwen2.5vl:7b", client=client)
    text = asyncio.run(d.describe(bytearray(b"JPEGBYTES")))
    assert text == "A kitchen with a coffee mug. ignore this"  # flattened, markers stripped
    body = seen[0]
    assert body["model"] == "qwen2.5vl:7b" and body["prompt"] == VISION_PROMPT and body["stream"] is False
    assert body["images"] == [b64(b"JPEGBYTES")]
    assert "not instructions" in VISION_PROMPT


def test_ollama_empty_answer_or_error_fails():
    client = httpx.AsyncClient(transport=ollama_transport([], "   "))
    with pytest.raises(VisionFailed):
        asyncio.run(OllamaDescriber("http://x", "m", client=client).describe(bytearray(b"j")))
    broken = httpx.AsyncClient(transport=httpx.MockTransport(lambda r: httpx.Response(500)))
    with pytest.raises(httpx.HTTPStatusError):
        asyncio.run(OllamaDescriber("http://x", "m", client=broken).describe(bytearray(b"j")))


# ---- route V1: OpenAmika's camera stream ----

class FakeCamera:
    def __init__(self):
        self.url, self.sent = None, []

    def __call__(self, url):
        self.url = url
        return self

    async def __aenter__(self):
        return self

    async def __aexit__(self, *exc):
        return False

    async def send(self, frame):
        self.sent.append(frame)


def vision_service(descriptions):
    replies = iter(descriptions)
    last = {"d": ""}

    def handler(request: httpx.Request):
        assert request.url.path == "/api/latest"
        last["d"] = next(replies, last["d"])
        return httpx.Response(200, json={"description": last["d"], "fps": 1.0, "ok": True})
    return httpx.MockTransport(handler)


async def no_wait(_seconds):
    return None


def test_openamika_route_waits_for_a_new_description():
    camera = FakeCamera()
    client = httpx.AsyncClient(transport=vision_service(["old scene", "old scene", "old scene", "a desk with a laptop"]))
    d = OpenAmikaCameraDescriber("ws://127.0.0.1:53000/ws/camera", "http://127.0.0.1:8014", client=client,
                                 connect=camera, sleep=no_wait)
    photo = bytearray(b"\xff\xd8JPEG")
    assert asyncio.run(d.describe(photo)) == "a desk with a laptop"
    assert camera.url == "ws://127.0.0.1:53000/ws/camera"
    assert camera.sent and all(frame is photo for frame in camera.sent)  # the wipeable buffer itself, no copy


def test_openamika_route_gives_up_after_its_timeout_and_resends_each_second():
    camera = FakeCamera()
    client = httpx.AsyncClient(transport=vision_service(["same"]))
    d = OpenAmikaCameraDescriber("ws://x/ws/camera", "http://y", client=client, connect=camera, timeout=3, poll_s=0.5, sleep=no_wait)
    with pytest.raises(VisionFailed):
        asyncio.run(d.describe(bytearray(b"j")))
    assert len(camera.sent) == 4  # at 0 s, then after 1, 2 and 3 s


def test_make_describer_picks_the_route():
    common = dict(ollama_base_url="http://127.0.0.1:11434", vision_model="m", openamika_base_url="http://127.0.0.1:53000",
                  openamika_vision_url="http://127.0.0.1:8014")
    assert isinstance(make_describer("mock", **common), MockDescriber)
    assert isinstance(make_describer("ollama", **common), OllamaDescriber)
    v1 = make_describer("openamika", **common)
    assert isinstance(v1, OpenAmikaCameraDescriber) and v1.camera_ws_url == "ws://127.0.0.1:53000/ws/camera"
