"""phone_models.py: the phone's model manifest agrees with the Bridge's pins, rejects bad entries, and fetch never
keeps a file whose SHA-256 is wrong. No network: fetch is given a fake opener."""
import copy
import hashlib
import io
import json
import zipfile

import pytest

import phone_models as pm


def bridge():
    return json.loads(pm.BRIDGE.read_text())


def test_the_committed_manifest_is_what_write_makes_and_has_no_problems():
    manifest = pm.load()
    assert pm.problems(manifest, bridge()) == []
    assert manifest == pm.build(bridge(), manifest)


def test_every_bridge_file_is_listed_with_the_same_pin_and_a_huggingface_url():
    manifest = pm.load()
    mine = {f["local"]: f for m in manifest["models"] for f in m["files"]}
    for b in bridge():
        f = mine[b["local"]]
        assert (f["sha256"], f["size"]) == (b["sha256"], b["size"])
        assert f["url"] == f"https://huggingface.co/{b['repo']}/resolve/{b['revision']}/{b['path']}"


def test_voice_and_vad_are_bundled_with_licences_and_the_mind_waits_for_phone_bakeoff():
    models = {m["id"]: m for m in pm.load()["models"]}
    for mid in ("kokoro_ane", "kokoro_g2p", "kokoro_lexicon", "silero_vad"):
        assert models[mid]["delivery"] == "bundled" and models[mid]["licence"] and models[mid]["licence_url"]
    assert models["kokoro_ane"]["licence"] == "Apache-2.0" and models["silero_vad"]["licence"] == "MIT"
    mind = models["mind"]
    # phone-bakeoff's provisional pick (the lead, 2026-12-05): swapped with set-file when it is scored.
    assert mind["delivery"] == "downloaded" and "pending" not in mind and mind["owner"] == "phone-bakeoff"
    assert mind["files"][0]["size"] == 2_489_757_856 and "/resolve/d0976223747697cb51e056d85c532013931fe52e/" in mind["files"][0]["url"]
    assert mind["licence"] == "Gemma Terms of Use"
    assert models["crisis_screen"]["pending"] is True


def test_voice_total_is_the_known_95_9_mb():
    total = sum(f["size"] for f in pm.bundled_files(pm.load()))
    assert total == 95_873_120


@pytest.mark.parametrize("change, expected", [
    (lambda f: f.update(url="http://huggingface.co/x"), "not https on an allowed host"),
    (lambda f: f.update(url="https://evil.example/x"), "not https on an allowed host"),
    (lambda f: f.update(sha256="ABC"), "sha256"),
    (lambda f: f.update(size=0), "size must be"),
    (lambda f: f.update(local="../escape"), "unsafe local path"),
])
def test_bad_file_entries_are_problems(change, expected):
    manifest = copy.deepcopy(pm.load())
    change(manifest["models"][0]["files"][0])
    assert any(expected in p for p in pm.problems(manifest))


def test_a_changed_pin_differs_from_the_bridge():
    manifest = copy.deepcopy(pm.load())
    manifest["models"][0]["files"][0]["sha256"] = "0" * 64
    assert any("differs from the Bridge" in p for p in pm.problems(manifest, bridge()))


def test_set_file_fills_the_mind_and_write_keeps_it(tmp_path, monkeypatch):
    path = tmp_path / "phone_models.json"
    pm.save(pm.load(), path)
    monkeypatch.setattr(pm, "MANIFEST", path)
    sha = "a" * 64
    assert pm.main(["set-file", "mind", "--url", "https://huggingface.co/org/repo/resolve/abc/model.gguf",
                    "--sha256", sha, "--size", "2500000000", "--licence", "Gemma"]) == 0
    mind = next(m for m in pm.load(path)["models"] if m["id"] == "mind")
    assert "pending" not in mind and mind["files"][0] == {"local": "mind/model.gguf", "sha256": sha, "size": 2_500_000_000,
                                                          "url": "https://huggingface.co/org/repo/resolve/abc/model.gguf"}
    assert pm.main(["write"]) == 0 and pm.main(["check"]) == 0
    assert next(m for m in pm.load(path)["models"] if m["id"] == "mind")["files"][0]["sha256"] == sha
    # A filled model is checked like the others: no licence fails.
    assert pm.main(["set-file", "mind", "--url", "https://elsewhere.example/m.gguf", "--sha256", sha, "--size", "1",
                    "--licence", "x"]) == 1


def fake_manifest(data: bytes, sha: str):
    return {"schema": 1, "allowed_hosts": pm.ALLOWED_HOSTS, "models": [
        {"id": "v", "delivery": "bundled", "files": [{"local": "a/b.bin", "url": "https://huggingface.co/x",
                                                      "sha256": sha, "size": len(data)}]}]}


def test_fetch_writes_checked_files_and_skips_ones_already_there(tmp_path):
    data = b"kokoro" * 1000
    calls = []

    def opener(url):
        calls.append(url)
        return io.BytesIO(data)

    manifest = fake_manifest(data, hashlib.sha256(data).hexdigest())
    assert pm.fetch(manifest, tmp_path, opener) == len(data)
    assert (tmp_path / "a/b.bin").read_bytes() == data
    assert pm.fetch(manifest, tmp_path, opener) == len(data) and len(calls) == 1


def test_fetch_rejects_a_sha256_mismatch_and_leaves_nothing(tmp_path):
    manifest = fake_manifest(b"right", hashlib.sha256(b"right").hexdigest())
    with pytest.raises(SystemExit, match="mismatch"):
        pm.fetch(manifest, tmp_path, lambda url: io.BytesIO(b"wrong"))
    assert list((tmp_path / "a").iterdir()) == []


def test_table_lists_every_file_and_measures_what_the_ipa_holds(tmp_path):
    manifest = pm.load()
    ipa = tmp_path / "x.ipa"
    first = manifest["models"][0]["files"][0]
    with zipfile.ZipFile(ipa, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(f"Payload/Amika.app/PhoneModels/voice/{first['local']}", b"\0" * 1000)
    lines = pm.table(manifest, str(ipa))
    assert len(lines) == 2 + sum(max(1, len(m["files"])) for m in manifest["models"])
    assert any(first["local"] in line and "not in this .ipa" not in line for line in lines)
    assert any("mind/model.gguf" in line and "downloaded" in line for line in lines)
    assert any("crisis_screen" in line and "pending" in line for line in lines)


class Redirected(io.BytesIO):
    def __init__(self, data, url):
        super().__init__(data)
        self.url = url

    def geturl(self):
        return self.url


def test_fetch_follows_a_redirect_to_the_hf_cdn_and_refuses_one_elsewhere(tmp_path):
    data = b"weights"
    manifest = fake_manifest(data, hashlib.sha256(data).hexdigest())
    ok = pm.fetch(manifest, tmp_path / "a", lambda url: Redirected(data, "https://us.aws.cdn.hf.co/xet-bridge-us/x?sig=1"))
    assert ok == len(data)
    with pytest.raises(SystemExit, match="redirected off Hugging Face"):
        pm.fetch(manifest, tmp_path / "b", lambda url: Redirected(data, "https://evil.example/x"))
    assert not list((tmp_path / "b").rglob("*.bin"))
    assert pm.redirect_allowed("https://cas-bridge.xethub.hf.co/x") and pm.redirect_allowed("https://huggingface.co/x")
    assert not pm.redirect_allowed("http://cdn-lfs.hf.co/x") and not pm.redirect_allowed("https://hf.co.evil.example/x")
