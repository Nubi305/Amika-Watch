"""phone_models.py: the phone's model manifest agrees with the Bridge's pins, rejects bad entries, and fetch never
keeps a file whose SHA-256 is wrong. No network: fetch is given a fake opener."""
import copy
import hashlib
import io
import json
import zipfile
from pathlib import Path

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


def test_voice_downloads_vad_stays_bundled_with_licences_and_the_mind_waits_for_phone_bakeoff():
    # ipa-room (the lead's ruling): her Kokoro voice downloads with her mind; the VAD and the crisis screen stay bundled.
    models = {m["id"]: m for m in pm.load()["models"]}
    for mid in ("kokoro_ane", "kokoro_g2p", "kokoro_lexicon"):
        assert models[mid]["delivery"] == "downloaded" and models[mid]["licence"] and models[mid]["licence_url"]
    assert models["silero_vad"]["delivery"] == "bundled" and models["silero_vad"]["licence_url"]
    assert models["kokoro_ane"]["licence"] == "Apache-2.0" and models["silero_vad"]["licence"] == "MIT"
    mind = models["mind"]
    # phone-bakeoff's provisional pick (the lead, 2026-12-05): swapped with set-file when it is scored.
    assert mind["delivery"] == "downloaded" and "pending" not in mind and mind["owner"] == "phone-bakeoff"
    assert mind["files"][0]["size"] == 2_489_757_856 and "/resolve/d0976223747697cb51e056d85c532013931fe52e/" in mind["files"][0]["url"]
    assert mind["licence"] == "Gemma Terms of Use"
    screen = models["crisis_screen"]
    assert screen["delivery"] == "bundled" and "pending" not in screen and screen["licence"] == "MIT"
    assert models["meaning_factors"]["delivery"] == "bundled"


def test_bundled_is_the_vad_and_the_built_files_and_her_voice_is_the_known_94_8_mb():
    manifest = pm.load()
    files = pm.bundled_files(manifest)
    assert sum(f["size"] for f in files if not f.get("built_by")) == 1_063_425  # the VAD alone
    assert sum(f["size"] for f in files) == 1_063_425 + 77_266_688 + 2_669_440  # with the crisis screen and meaning
    voice = [f for m in manifest["models"] if m["role"] == "voice" for f in m["files"]]
    assert sum(f["size"] for f in voice) == 94_809_695 and all(f["url"].startswith("https://huggingface.co/") for f in voice)
    # fetch() bundles none of them: the .ipa never carries her voice.
    assert not {f["local"] for f in voice} & {f["local"] for f in files}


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
    assert any("crisis_screen" in line and "built in CI" in line for line in lines)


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


def test_the_crisis_screen_is_amikacores_pin_built_in_ci_never_downloaded():
    screen = next(m for m in pm.load()["models"] if m["id"] == "crisis_screen")
    f = screen["files"][0]
    assert f == {"local": "crisis/crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin", "built_by": pm.SCREEN_BUILDER, "url": "",
                 "sha256": "e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f", "size": 77_266_688}
    assert f == pm.screen_pin()  # read from CrisisScreenModel.swift: the two cannot drift


@pytest.mark.parametrize("change, expected", [
    (lambda m: m["files"][0].update(url="https://huggingface.co/x"), "a built file has no URL"),
    (lambda m: m["files"][0].update(built_by="tools/nowhere.py"), "is not in the repo"),
    (lambda m: m.update(delivery="downloaded"), "must be bundled"),
])
def test_a_bad_built_entry_is_a_problem(change, expected):
    manifest = copy.deepcopy(pm.load())
    change(next(m for m in manifest["models"] if m["id"] == "crisis_screen"))
    assert any(expected in p for p in pm.problems(manifest))


def test_fetch_never_downloads_a_built_file_and_needs_it_there_unless_left_out(tmp_path):
    data = b"screen"
    manifest = {"schema": 1, "allowed_hosts": pm.ALLOWED_HOSTS, "models": [
        {"id": "crisis_screen", "delivery": "bundled", "files": [{"local": "crisis/s.bin", "url": "", "built_by": "x",
                                                                   "sha256": hashlib.sha256(data).hexdigest(), "size": len(data)}]}]}

    def opener(url):
        raise AssertionError("a built file is never downloaded")

    with pytest.raises(SystemExit, match="build it first"):
        pm.fetch(manifest, tmp_path, opener)
    assert pm.fetch(manifest, tmp_path, opener, built=False) == 0
    (tmp_path / "crisis").mkdir()
    (tmp_path / "crisis/s.bin").write_bytes(b"wrong!")
    with pytest.raises(SystemExit, match="not the pinned bytes"):
        pm.fetch(manifest, tmp_path, opener)
    (tmp_path / "crisis/s.bin").write_bytes(data)
    assert pm.fetch(manifest, tmp_path, opener) == len(data)


def test_the_meaning_factors_are_amikacores_pin_built_in_ci_never_downloaded():
    meaning = next(m for m in pm.load()["models"] if m["id"] == "meaning_factors")
    assert meaning["delivery"] == "bundled" and meaning["role"] == "meaning" and meaning["licence"] == "MIT"
    f = meaning["files"][0]
    assert f == pm.meaning_pin()  # read from MeaningEncoder.swift: the two cannot drift
    assert f["local"] == "meaning/meaning-factors-3ad3fbaa-fp16.bin" and f["url"] == "" and f["built_by"] == pm.MEANING_BUILDER
    assert f["size"] <= 3_000_000  # the brief: at most 3 MB


def test_every_workflow_that_fetches_builds_the_meaning_factors_first():
    root = Path(pm.__file__).resolve().parents[2] / ".github" / "workflows"
    for name in ("ipa.yml", "testflight.yml"):
        text = (root / name).read_text()
        fetches = [i for i in range(len(text)) if text.startswith("phone_models.py fetch", i)]
        assert fetches, name
        for at in fetches:
            before = text[:at]
            assert before.rfind("build_meaning_factors.sh PhoneModels/voice") > before.rfind("phone_models.py fetch"), name


def test_her_eyes_are_downloaded_with_her_mind_from_its_own_repository_never_bundled():
    # phone-look: Gemma 3 4B's vision projector, pinned by SHA-256 and size, from the mind's repository and revision.
    models = {m["id"]: m for m in pm.load()["models"]}
    eyes, mind = models["eyes"], models["mind"]
    assert eyes["role"] == "look" and eyes["delivery"] == "downloaded" and "pending" not in eyes
    [f] = eyes["files"]
    assert f["size"] == 851_251_104 and f["sha256"] == "8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb"
    revision = mind["files"][0]["url"].split("/resolve/")[1].split("/")[0]
    assert f["url"] == f"https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/{revision}/mmproj-model-f16.gguf"
    assert f["local"] == "mind/mmproj.gguf" and eyes["licence"] == mind["licence"]
    assert f["local"] not in {b["local"] for b in pm.bundled_files(pm.load())}  # the .ipa does not grow
    ids = [m["id"] for m in pm.load()["models"]]
    assert ids.index("eyes") == ids.index("mind") + 1  # listed with her mind
    assert pm.problems(pm.load()) == []


def test_fetch_first_removes_files_that_are_not_bundled_ones(tmp_path):
    # ipa-room: PhoneModels/voice is copied into the app whole, so her Kokoro voice left there from an older manifest
    # (a cache, a local fetch) must go before the archive; bundled and built files stay.
    data = b"vad"
    manifest = {"schema": 1, "allowed_hosts": pm.ALLOWED_HOSTS, "models": [
        {"id": "silero_vad", "delivery": "bundled", "files": [{"local": "silero/v.bin", "url": "https://huggingface.co/v",
                                                               "sha256": hashlib.sha256(data).hexdigest(), "size": 3}]},
        {"id": "crisis_screen", "delivery": "bundled", "files": [{"local": "crisis/s.bin", "url": "", "built_by": "x",
                                                                  "sha256": "0" * 64, "size": 1}]},
        {"id": "kokoro_ane", "delivery": "downloaded", "files": [{"local": "kokoro/k.bin", "url": "https://huggingface.co/k",
                                                                  "sha256": "0" * 64, "size": 1}]},
    ]}
    for local, content in (("silero/v.bin", data), ("crisis/s.bin", b"s"), ("kokoro/k.bin", b"k"), ("kokoro/deep/x", b"x")):
        (tmp_path / local).parent.mkdir(parents=True, exist_ok=True)
        (tmp_path / local).write_bytes(content)
    assert pm.prune(manifest, tmp_path) == ["kokoro/deep/x", "kokoro/k.bin"]
    assert sorted(p.relative_to(tmp_path).as_posix() for p in tmp_path.rglob("*")) == [
        "crisis", "crisis/s.bin", "silero", "silero/v.bin"]  # the emptied folders go too
    assert pm.prune(manifest, tmp_path / "absent") == []
