"""Amika's art from the PC (docs/ALIVE.md "Art from your PC"): GET /art/manifest and GET /art/file/{target}/{name}.

The CI-built apps can never contain the private art (D-009), so the Bridge serves the pack the art tools wrote on the
user's PC. Every pack here is built at test time from generated placeholder PNGs (flat colours); nothing image-like
is committed."""
from __future__ import annotations

import hashlib
import json
import os
import struct
import zlib
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from bridge import art_pack
from conftest import read_log


def png(width: int, height: int, rgba=(200, 120, 160, 255)) -> bytes:
    """A flat-colour RGBA PNG: a placeholder, not art."""
    raw = b"".join(b"\x00" + bytes(rgba) * width for _ in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def manifest(target: str, size: int) -> dict:
    return {
        "schema": "amika-alive/1", "target": target, "method": "layers",
        "canvas": {"width": size, "height": size}, "base": "base.png", "pivot": {"x": 0.5, "y": 0.92},
        "layers": {
            "eyes": {"default": "open", "states": {
                "open": {"file": None},
                "closed": {"file": "eyes_closed.png", "x": 10, "y": 10, "width": 20, "height": 8}}},
            "mouth": {"default": "closed", "states": {
                "closed": {"file": None},
                "a": {"file": "mouth_a.png", "x": 15, "y": 30, "width": 10, "height": 6}}},
        },
        "sequences": {"sway": {"fps": 8, "loop": True, "frames": [
            {"file": None}, {"file": "seq_sway_01.png", "x": 0, "y": 0, "width": size, "height": size}]}},
        "bytes_total": 1, "budget_bytes": 204800, "credits": [],
    }


def write_target(folder: Path, target: str, size: int = 64, extra: dict | None = None) -> Path:
    folder.mkdir(parents=True, exist_ok=True)
    m = manifest(target, size)
    if extra:
        m.update(extra)
    (folder / "manifest.json").write_text(json.dumps(m))
    (folder / "base.png").write_bytes(png(size, size))
    (folder / "eyes_closed.png").write_bytes(png(20, 8, (10, 10, 10, 255)))
    (folder / "mouth_a.png").write_bytes(png(10, 6, (180, 40, 60, 255)))
    (folder / "seq_sway_01.png").write_bytes(png(size, size, (190, 110, 150, 255)))
    return folder


@pytest.fixture
def pack(tmp_path: Path) -> Path:
    """The art tools' layout: <dir>/<method>/<target>/."""
    root = tmp_path / "alive"
    write_target(root / "layers" / "phone", "phone", 128)
    write_target(root / "layers" / "watch-41", "watch-41", 64)
    write_target(root / "pose" / "watch-45", "watch-45", 72, extra={"method": "pose"})
    return root


def make(make_client, folder: Path | None):
    client = make_client(features=[])
    ctx = client.app.state.ctx
    ctx.state["art_pack_dir"] = folder
    art_pack.register(client.app, ctx)
    return client


def test_registered_as_a_feature():
    from bridge.features import FEATURES

    assert "bridge.art_pack" in FEATURES
    assert FEATURES.index("bridge.art_pack") < FEATURES.index("bridge.hardening")


def test_default_folder_is_what_the_art_tools_write():
    from bridge.config import load_settings

    settings = load_settings({"BRIDGE_API_KEY": "k" * 32})
    assert settings.art_pack_dir.parts[-3:] == ("art", "out", "alive")
    assert load_settings({"BRIDGE_API_KEY": "k" * 32, "ART_PACK_DIR": "/srv/amika art"}).art_pack_dir == Path("/srv/amika art")


def test_manifest_lists_every_target_with_hashes_and_a_version(make_client, pack, auth):
    client = make(make_client, pack)
    r = client.get("/art/manifest", headers=auth)
    assert r.status_code == 200
    assert r.headers["cache-control"] == "no-store"
    body = r.json()
    assert body["schema"] == "amika-art-pack/1"
    assert sorted(body["targets"]) == ["phone", "watch-41", "watch-45"]
    phone = body["targets"]["phone"]
    names = [f["name"] for f in phone["files"]]
    # The manifest first, then every file it names (base, patches, sequence frames), each once.
    assert names == ["manifest.json", "base.png", "eyes_closed.png", "mouth_a.png", "seq_sway_01.png"]
    for f in phone["files"]:
        data = (pack / "layers" / "phone" / f["name"]).read_bytes()
        assert f["sha256"] == hashlib.sha256(data).hexdigest() and f["bytes"] == len(data)
    assert body["targets"]["watch-45"]["method"] == "pose"
    assert len(body["version"]) == 64
    # The version is stable and changes when any file changes.
    assert client.get("/art/manifest", headers=auth).json()["version"] == body["version"]
    (pack / "layers" / "watch-41" / "mouth_a.png").write_bytes(png(10, 6, (1, 2, 3, 255)))
    assert client.get("/art/manifest", headers=auth).json()["version"] != body["version"]


def test_a_flat_folder_of_targets_works_too(make_client, tmp_path, auth):
    write_target(tmp_path / "chosen" / "watch-41", "watch-41")
    client = make(make_client, tmp_path / "chosen")
    assert list(client.get("/art/manifest", headers=auth).json()["targets"]) == ["watch-41"]


def test_files_are_served_only_by_manifest_name(make_client, pack, auth):
    client = make(make_client, pack)
    r = client.get("/art/file/phone/base.png", headers=auth)
    assert r.status_code == 200 and r.headers["content-type"] == "image/png"
    assert r.content == (pack / "layers" / "phone" / "base.png").read_bytes()
    assert r.headers["cache-control"] == "no-store"
    m = client.get("/art/file/watch-41/manifest.json", headers=auth)
    assert m.status_code == 200 and m.headers["content-type"].startswith("application/json")
    # A file in the folder that the manifest doesn't name is not served.
    (pack / "layers" / "phone" / "reference.png").write_bytes(png(4, 4))
    assert client.get("/art/file/phone/reference.png", headers=auth).json() == {"error": "not_found"}
    for path in ["/art/file/phone/..%2F..%2Fsecret.png", "/art/file/phone/%2E%2E", "/art/file/..%2Flayers/base.png",
                 "/art/file/watch-99/base.png", "/art/file/watch-40/base.png", "/art/file/phone/BASE.PNG",
                 "/art/file/phone/base.png%00.json"]:
        r = client.get(path, headers=auth)
        assert r.status_code == 404, path


def test_needs_the_key(make_client, pack):
    client = make(make_client, pack)
    assert client.get("/art/manifest").status_code == 401
    assert client.get("/art/file/phone/base.png").status_code == 401


def test_no_pack_means_the_drawn_face(make_client, tmp_path, auth):
    for folder in [None, tmp_path / "missing", tmp_path]:  # unset, absent, present but empty
        client = make(make_client, folder)
        r = client.get("/art/manifest", headers=auth)
        assert r.status_code == 404 and r.json() == {"error": "no_art_pack"}
        assert client.get("/art/file/phone/base.png", headers=auth).json() == {"error": "no_art_pack"}


def test_a_target_it_cannot_serve_is_left_out_whole(make_client, pack, tmp_path, auth):
    write_target(pack / "layers" / "watch-44", "watch-44")
    (pack / "layers" / "watch-44" / "mouth_a.png").unlink()  # a named file is missing
    write_target(pack / "layers" / "watch-46", "watch-46", extra={"schema": "amika-alive/9"})
    bad = write_target(pack / "layers" / "watch-49", "watch-49")
    m = json.loads((bad / "manifest.json").read_text())
    m["layers"]["mouth"]["states"]["a"]["file"] = "../../../etc/passwd.png"
    (bad / "manifest.json").write_text(json.dumps(m))
    write_target(pack / "layers" / "watch-42", "watch-41")  # names another target
    write_target(pack / "layers" / "other", "other")  # not a target the apps know
    (pack / "layers" / "watch-40").mkdir()
    (pack / "layers" / "watch-40" / "manifest.json").write_text("{not json")
    targets = make(make_client, pack).get("/art/manifest", headers=auth).json()["targets"]
    assert sorted(targets) == ["phone", "watch-41", "watch-45"]


def test_a_symlink_out_of_the_folder_is_not_served(make_client, pack, tmp_path, auth):
    outside = tmp_path / "outside.png"
    outside.write_bytes(png(4, 4))
    link = pack / "layers" / "phone" / "mouth_a.png"
    link.unlink()
    try:
        link.symlink_to(outside)
    except OSError:
        pytest.skip("symlinks not available")
    client = make(make_client, pack)
    assert "phone" not in client.get("/art/manifest", headers=auth).json()["targets"]
    assert client.get("/art/file/phone/mouth_a.png", headers=auth).status_code == 404


def test_logs_counts_only(make_client, pack, auth, log_dir):
    client = make(make_client, pack)
    client.get("/art/manifest", headers=auth)
    client.get("/art/file/phone/eyes_closed.png", headers=auth)
    client.get("/art/file/phone/nope.png", headers=auth)
    text = read_log(log_dir)
    assert "art_pack" in text
    for secret in ["eyes_closed", "nope.png", "base.png", str(pack), "watch-41"]:
        assert secret not in text


def test_limits_match_what_the_apps_accept(make_client, pack, auth):
    """Review v15-artpack: the apps (AmikaCore ArtPackIndex) take at most 512 files per target, manifest included,
    and no empty file. A target the apps would refuse whole is left out here instead of breaking every sync."""
    empty = write_target(pack / "layers" / "watch-44", "watch-44")
    (empty / "mouth_a.png").write_bytes(b"")
    many = write_target(pack / "layers" / "watch-46", "watch-46")
    m = json.loads((many / "manifest.json").read_text())
    frames = [{"file": f"seq_sway_{i:03d}.png", "x": 0, "y": 0, "width": 4, "height": 4} for i in range(art_pack.MAX_FILES)]
    m["sequences"]["sway"]["frames"] = frames  # MAX_FILES frames + base + eyes + mouth + manifest: too many
    (many / "manifest.json").write_text(json.dumps(m))
    for f in frames:
        (many / f["file"]).write_bytes(png(4, 4))
    targets = make(make_client, pack).get("/art/manifest", headers=auth).json()["targets"]
    assert "watch-44" not in targets and "watch-46" not in targets
    for t in targets.values():
        assert len(t["files"]) <= art_pack.MAX_FILES and all(f["bytes"] > 0 for f in t["files"])


def test_the_per_target_limit_is_the_apps_512():
    """Art pack v9's phone-full target is 314 files (250 and a 64-frame walk): the apps take up to 512 since then."""
    assert art_pack.MAX_FILES == 512 and art_pack._HASHES_MAX >= len(art_pack.TARGETS) * art_pack.MAX_FILES


def test_names_match_exactly():
    assert art_pack._NAME.fullmatch("base.png")
    assert not art_pack.valid_name("base.png\n")
    assert art_pack.valid_name("base.png")


def test_no_pack_is_not_counted_as_an_error(make_client, tmp_path, auth):
    from bridge import ops
    assert "no_art_pack" in ops.BENIGN_ERROR_KINDS


def test_odd_art_paths_are_redacted_too():
    from bridge.logging_setup import log_path
    for path in ["/art/file/phone/eyes_closed.png", "/art//file/phone/eyes_closed.png", "//art/file/phone/x.png",
                 "/art/file/phone/x.png/"]:
        assert "eyes_closed" not in log_path(path) and "x.png" not in log_path(path), path
    assert log_path("/health") == "/health"


# --- re-review v15-alive-r2 ---

def test_never_served_to_a_public_address_even_with_the_lan_guard_off(make_client, pack, auth):
    """The art is private: the routes check the caller themselves, so BRIDGE_LAN_ONLY=off (features=[] here: no
    LanOnlyMiddleware at all) does not open them. LAN and tailnet callers are served."""
    app = make(make_client, pack).app
    for path in ["/art/manifest", "/art/file/phone/base.png"]:
        assert TestClient(app, client=("8.8.8.8", 50000)).get(path, headers=auth).status_code == 403, path
        assert TestClient(app, client=("192.168.1.50", 50000)).get(path, headers=auth).status_code == 200, path
        assert TestClient(app, client=("100.101.102.103", 50000)).get(path, headers=auth).status_code == 200, path
    # A proxy header whose client is not an address (RT-04) is refused as the guard refuses it.
    forged = TestClient(app, client=("not-an-ip", 1)).get("/art/manifest", headers={**auth, "X-Forwarded-For": "x"})
    assert forged.status_code == 403
    assert TestClient(app, client=("8.8.8.8", 50000)).get("/art/manifest").status_code in (401, 403)  # no key either


def test_a_public_refusal_logs_no_name(make_client, pack, auth, log_dir):
    app = make(make_client, pack).app
    TestClient(app, client=("8.8.8.8", 50000)).get("/art/file/phone/eyes_closed.png", headers=auth)
    text = read_log(log_dir)
    assert "public_ip" in text and "eyes_closed" not in text and "8.8.8.8" not in text


def test_unchanged_files_are_not_hashed_again(make_client, pack, auth, monkeypatch):
    """scan() ran a SHA-256 over the whole pack on every request. Hashes are now kept by (path, mtime, size, inode)."""
    art_pack.clear_cache()
    hashed: list[str] = []
    real = art_pack._sha256
    monkeypatch.setattr(art_pack, "_sha256", lambda data: (hashed.append("x"), real(data))[1])
    client = make(make_client, pack)
    first = client.get("/art/manifest", headers=auth).json()
    total = sum(len(t["files"]) for t in first["targets"].values())
    assert len(hashed) == total
    assert client.get("/art/manifest", headers=auth).json() == first
    assert client.get("/art/file/phone/base.png", headers=auth).status_code == 200
    assert len(hashed) == total  # nothing read again to hash
    # One file changes (size and time): only it is hashed again, and the version moves.
    changed = pack / "layers" / "phone" / "base.png"
    changed.write_bytes(png(128, 128, rgba=(1, 2, 3, 255)) + b"")
    os.utime(changed, ns=(1, 1))
    second = client.get("/art/manifest", headers=auth).json()
    assert len(hashed) == total + 1
    assert second["version"] != first["version"]
    served = client.get("/art/file/phone/base.png", headers=auth).content
    entry = next(f for f in second["targets"]["phone"]["files"] if f["name"] == "base.png")
    assert hashlib.sha256(served).hexdigest() == entry["sha256"] and len(served) == entry["bytes"]


def test_a_file_that_changed_since_the_index_is_never_served_under_the_old_hash(make_client, pack, auth):
    """Same size, same mtime, new content cannot be told apart by the cache; a different size or time is, and the
    bytes served always match the hash the index now gives."""
    art_pack.clear_cache()
    client = make(make_client, pack)
    client.get("/art/manifest", headers=auth)
    f = pack / "layers" / "phone" / "eyes_closed.png"
    f.write_bytes(f.read_bytes() + b"\x00")
    index = client.get("/art/manifest", headers=auth).json()
    entry = next(x for x in index["targets"]["phone"]["files"] if x["name"] == "eyes_closed.png")
    assert hashlib.sha256(client.get("/art/file/phone/eyes_closed.png", headers=auth).content).hexdigest() == entry["sha256"]


def test_no_pack_is_not_an_error_on_debug(make_client, tmp_path, auth):
    client = make_client()
    client.app.state.ctx.state["art_pack_dir"] = tmp_path / "none"
    for _ in range(3):
        assert client.get("/art/manifest", headers=auth).status_code == 404
    debug = client.get("/debug", headers=auth).json()
    assert debug.get("last_error_kind") is None and debug.get("errors_24h") == 0


def test_art_paths_are_redacted_whatever_their_case():
    from bridge.logging_setup import log_path
    for path in ["/ART/file/phone/eyes_closed.png", "/Art/File/phone/eyes_closed.png", "/art/FILE/phone/eyes_closed.png"]:
        assert "eyes_closed" not in log_path(path), path


def test_delete_all_leaves_her_art_alone(make_client, pack, auth):
    """Delete All removes your data; her look is not your data (setup-mac.sh --uninstall asks before removing it)."""
    client = make_client()
    client.app.state.ctx.state["art_pack_dir"] = pack
    before = sorted((str(p), p.read_bytes()) for p in pack.rglob("*") if p.is_file())
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200, r.text
    assert sorted((str(p), p.read_bytes()) for p in pack.rglob("*") if p.is_file()) == before
    assert sorted(client.get("/art/manifest", headers=auth).json()["targets"]) == ["phone", "watch-41", "watch-45"]


def test_a_grouped_pack_serves_its_body_and_head(make_client, tmp_path, auth):
    """art/MANIFEST.md "Groups" (claude/v15-motion): the files `groups` names are part of the pack."""
    groups = [{"name": "body", "file": "body.png", "x": 0, "y": 0, "width": 64, "height": 64, "follow": 0.0},
              {"name": "head", "file": "head.png", "x": 8, "y": -4, "width": 48, "height": 40, "follow": 1.0}]
    folder = write_target(tmp_path / "set" / "watch-41", "watch-41",
                          extra={"groups": groups, "head": {"pivot": {"x": 32.0, "y": 40.0}}})
    (folder / "body.png").write_bytes(png(64, 64, (90, 110, 170, 255)))
    (folder / "head.png").write_bytes(png(48, 40, (250, 222, 205, 255)))
    client = make(make_client, tmp_path / "set")
    names = [f["name"] for f in client.get("/art/manifest", headers=auth).json()["targets"]["watch-41"]["files"]]
    assert names == ["manifest.json", "base.png", "eyes_closed.png", "mouth_a.png", "seq_sway_01.png", "body.png", "head.png"]
    assert client.get("/art/file/watch-41/head.png", headers=auth).content == (folder / "head.png").read_bytes()
    # A group file that is missing, or a `groups` that is not a list: the target is left out whole, as for any file.
    (folder / "head.png").unlink()
    art_pack.clear_cache()
    assert client.get("/art/manifest", headers=auth).status_code == 404
    write_target(tmp_path / "bad" / "watch-41", "watch-41", extra={"groups": {"body": "body.png"}})
    assert make(make_client, tmp_path / "bad").get("/art/manifest", headers=auth).status_code == 404
