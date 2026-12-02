"""bridge/model_files.py: pinned Lite Amika model files, fetched once, verified, served with the API key."""
from __future__ import annotations

import asyncio
import hashlib
import io
import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import load_settings
from bridge.logging_setup import setup_logging
from bridge.model_files import HF_BASE, ModelFileError, ModelStore, fetch_all, load_manifest
from bridge.storage import Storage

from conftest import API_KEY, NOW

H = {"X-API-Key": API_KEY}
BODY = b"kokoro weights " * 1000
SHA = hashlib.sha256(BODY).hexdigest()
ENTRY = {"group": "kokoro_ane", "repo": "FluidInference/kokoro-82m-coreml", "revision": "a" * 40,
         "path": "ANE/af_heart.bin", "local": "kokoro-82m-coreml/ANE/af_heart.bin", "size": len(BODY), "sha256": SHA}


class FakeHF:
    def __init__(self, body: bytes = BODY, fail: bool = False) -> None:
        self.body, self.fail, self.urls = body, fail, []

    async def __call__(self, url: str):
        self.urls.append(url)
        if self.fail:
            raise OSError("offline")
        for i in range(0, len(self.body), 4096):
            yield self.body[i:i + 4096]


@pytest.fixture
def model_client(tmp_path: Path):
    def make(fetcher: FakeHF, manifest: list[dict] | None = None) -> tuple[TestClient, ModelStore]:
        settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(tmp_path / "logs"), "BONJOUR": "off",
                                  "BACKUP_DIR": str(tmp_path / "b"), "MODEL_DIR": str(tmp_path / "models")})
        logger = setup_logging(tmp_path / "logs", [API_KEY], to_stdout=False)
        app = create_app(settings, logger=logger, now=lambda: NOW, storage=Storage(None))
        store = app.state.ctx.state["model_store"]
        store.manifest = manifest or [ENTRY]
        store.by_sha = {e["sha256"]: e for e in store.manifest}
        store.fetcher = fetcher
        return TestClient(app), store
    return make


def test_the_shipped_manifest_pins_every_file_by_commit_and_sha256():
    entries = load_manifest()
    assert {e["group"] for e in entries} == {"kokoro_ane", "kokoro_g2p", "kokoro_lexicon", "silero_vad"}
    revisions = {e["repo"]: e["revision"] for e in entries}
    assert revisions == {"FluidInference/kokoro-82m-coreml": "2a6fab11d9a58509115c37b56a82a1b3357893b9",
                         "FluidInference/silero-vad-coreml": "b419383c55c110e2c9271fa6ee0ea83d03c70d96"}
    assert len({e["local"] for e in entries}) == len(entries)
    locals_ = {e["local"] for e in entries}
    for bundle in ("KokoroAlbert", "KokoroPostAlbert", "KokoroAlignment", "KokoroProsody_v2", "KokoroNoise_v2",
                   "KokoroVocoder", "KokoroTail_v2"):
        assert f"kokoro-82m-coreml/ANE/{bundle}.mlmodelc/weights/weight.bin" in locals_
    for need in ("kokoro-82m-coreml/ANE/vocab.json", "kokoro-82m-coreml/ANE/af_heart.bin", "kokoro/g2p_vocab.json",
                 "kokoro/us_lexicon_cache.json", "silero-vad-coreml/silero-vad-unified-256ms-v6.2.1.mlmodelc/model.mil"):
        assert need in locals_
    lexicon = next(e for e in entries if e["local"] == "kokoro/us_lexicon_cache.json")
    assert lexicon["sha256"] == "6b36ba313202227d6914ad32cd684a0304bd2757e9ec4158ea7bc36ec40e224e"
    assert 90_000_000 < sum(e["size"] for e in entries) < 100_000_000


def test_a_manifest_entry_that_escapes_the_models_folder_is_refused(tmp_path: Path):
    bad = tmp_path / "m.json"
    bad.write_text(json.dumps([dict(ENTRY, local="../../etc/passwd")]))
    with pytest.raises(ValueError):
        load_manifest(bad)


def test_models_need_the_api_key(model_client):
    client, _ = model_client(FakeHF())
    assert client.get("/models/manifest").status_code == 401
    assert client.get(f"/models/files/{SHA}").status_code == 401


def test_a_file_is_fetched_once_at_the_pinned_commit_verified_and_served(model_client):
    hf = FakeHF()
    client, store = model_client(hf)
    assert client.get("/models/manifest", headers=H).json()["files"][0]["ready"] is False
    r = client.get(f"/models/files/{SHA}", headers=H)
    assert r.status_code == 200 and r.content == BODY
    assert hf.urls == [f"{HF_BASE}/FluidInference/kokoro-82m-coreml/resolve/{'a' * 40}/ANE/af_heart.bin"]
    assert client.get(f"/models/files/{SHA}", headers=H).content == BODY
    assert len(hf.urls) == 1  # kept
    listing = client.get("/models/manifest", headers=H).json()
    assert listing["files"][0]["ready"] is True and listing["ready_bytes"] == listing["total_bytes"] == len(BODY)


def test_a_cut_download_resumes_with_a_range(model_client):
    client, _ = model_client(FakeHF())
    r = client.get(f"/models/files/{SHA}", headers={**H, "Range": "bytes=100-"})
    assert r.status_code == 206 and r.content == BODY[100:]


def test_a_file_that_does_not_match_its_sha256_is_never_kept_or_served(model_client):
    client, store = model_client(FakeHF(body=BODY[:-1] + b"X"))
    r = client.get(f"/models/files/{SHA}", headers=H)
    assert r.status_code == 502 and r.json() == {"error": "model_file_mismatch"}
    assert not store.path(SHA).exists() and list(store.root.iterdir()) == []


def test_a_file_longer_than_pinned_stops_early(model_client):
    client, store = model_client(FakeHF(body=BODY + b"more"))
    assert client.get(f"/models/files/{SHA}", headers=H).json() == {"error": "model_file_mismatch"}
    assert list(store.root.iterdir()) == []


def test_hugging_face_unreachable_is_a_502_and_nothing_is_kept(model_client):
    client, store = model_client(FakeHF(fail=True))
    r = client.get(f"/models/files/{SHA}", headers=H)
    assert r.status_code == 502 and r.json() == {"error": "model_fetch_failed"}
    assert not store.path(SHA).exists()


def test_only_manifest_files_are_served(model_client):
    hf = FakeHF()
    client, _ = model_client(hf)
    assert client.get(f"/models/files/{'0' * 64}", headers=H).json() == {"error": "unknown_model_file"}
    assert client.get("/models/files/..%2F..%2Fbridge.db", headers=H).status_code == 404
    assert hf.urls == []


def test_fetch_all_reports_what_is_ready(tmp_path: Path):
    store = ModelStore(tmp_path / "m", [ENTRY], FakeHF())
    out = io.StringIO()
    assert asyncio.run(fetch_all(store, out)) == 0
    assert f"{len(BODY)} of {len(BODY)} bytes ready" in out.getvalue()
    failing = ModelStore(tmp_path / "n", [ENTRY], FakeHF(fail=True))
    assert asyncio.run(fetch_all(failing, io.StringIO())) == 1


def test_concurrent_requests_fetch_once(tmp_path: Path):
    hf = FakeHF()
    store = ModelStore(tmp_path / "m", [ENTRY], hf)

    async def both():
        return await asyncio.gather(store.ensure(SHA), store.ensure(SHA))

    paths = asyncio.run(both())
    assert paths[0] == paths[1] and len(hf.urls) == 1


def test_unknown_sha_raises(tmp_path: Path):
    with pytest.raises(ModelFileError):
        asyncio.run(ModelStore(tmp_path, [ENTRY], FakeHF()).ensure("f" * 64))


def test_a_file_changed_on_disk_is_rehashed_on_first_serve_and_fetched_again(tmp_path: Path):
    hf = FakeHF()
    root = tmp_path / "m"
    root.mkdir()
    (root / SHA).write_bytes(b"X" * len(BODY))  # right size, wrong bytes (left by an older Bridge, or disk damage)
    store = ModelStore(root, [ENTRY], hf)
    path = asyncio.run(store.ensure(SHA))
    assert path.read_bytes() == BODY and len(hf.urls) == 1
    asyncio.run(store.ensure(SHA))
    assert len(hf.urls) == 1  # hashed once per start, then trusted


def test_a_good_file_on_disk_is_served_without_a_fetch(tmp_path: Path):
    hf = FakeHF()
    root = tmp_path / "m"
    root.mkdir()
    (root / SHA).write_bytes(BODY)
    assert asyncio.run(ModelStore(root, [ENTRY], hf).ensure(SHA)).read_bytes() == BODY
    assert hf.urls == []


def test_a_failed_file_logs_its_error_kind(model_client, tmp_path: Path):
    client, _ = model_client(FakeHF(fail=True))
    assert client.get(f"/models/files/{SHA}", headers=H).status_code == 502
    logged = "".join(p.read_text() for p in (tmp_path / "logs").glob("*") if p.is_file())
    assert "model_fetch_failed" in logged
