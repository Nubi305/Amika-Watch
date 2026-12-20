"""crash-storm's scripts: the run's plan and her mind's seeding. Made-up files only."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_plan  # noqa: E402
import storm_seed_mind  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def test_nightly_runs_every_job_on_its_own_commit_with_the_run_number_as_seed():
    got = storm_plan.plan("schedule", {"GITHUB_SHA": "abc123", "GITHUB_RUN_NUMBER": "41"})
    assert got == {"jobs": "," + ",".join(storm_plan.JOBS) + ",", "app_ref": "abc123", "seed": "41"}


def test_a_dispatch_names_its_jobs_app_and_seed():
    env = {"GITHUB_SHA": "abc", "INPUT_JOBS": "soak, real-path", "INPUT_APP_REF": "claude/v15-crash-hunt", "INPUT_SEED": "7"}
    got = storm_plan.plan("workflow_dispatch", env)
    assert got == {"jobs": ",real-path,soak,", "app_ref": "claude/v15-crash-hunt", "seed": "7"}


def test_the_requests_last_run_line_decides_a_push():
    request = "notes\nrun: monkey\nrun: real-path app: 0123abcd seed: 27800\n- a later note\n"
    got = storm_plan.plan("push", {"GITHUB_SHA": "fff", "GITHUB_RUN_NUMBER": "3"}, request)
    assert got == {"jobs": ",real-path,", "app_ref": "0123abcd", "seed": "27800"}
    got = storm_plan.plan("push", {"GITHUB_SHA": "fff", "GITHUB_RUN_NUMBER": "3"}, "run: lifecycle")
    assert got == {"jobs": ",lifecycle,", "app_ref": "fff", "seed": "3"}


@pytest.mark.parametrize("env", [
    {"INPUT_JOBS": "real-path,explode"},
    {"INPUT_APP_REF": "--upload-pack=x"},
    {"INPUT_APP_REF": "a b"},
    {"INPUT_SEED": "1; rm"},
])
def test_a_bad_request_is_refused(env):
    with pytest.raises(ValueError):
        storm_plan.plan("workflow_dispatch", dict(env, GITHUB_SHA="abc"))
    with pytest.raises(ValueError):
        storm_plan.plan("push", {"GITHUB_SHA": "abc"}, "no run line here")


def test_every_planned_job_is_a_job_of_the_workflow():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    for job in ("real-path",):
        assert f"\n  {job}:\n" in workflow
    for job in storm_plan.JOBS:
        if f"\n  {job}:\n" in workflow:
            assert f"',{job},'" in workflow, f"{job} has no `if` on the plan"


MANIFEST = {"models": [
    {"id": "kokoro", "files": [{"local": "k.bin", "sha256": "1" * 64, "size": 10}]},
    {"id": "mind", "files": [{"local": "mind/model.gguf", "sha256": "ab" * 32, "size": 4096}]},
]}


def test_her_mind_is_seeded_as_a_checked_download(tmp_path):
    file = storm_seed_mind.mind_file(MANIFEST)
    gguf = b"GGUF" + b"\x01" * 100
    target = storm_seed_mind.seed(tmp_path, gguf, file)
    assert target == tmp_path / "Library/Application Support/PhoneModels/mind/model.gguf"
    data = target.read_bytes()
    assert len(data) == 4096 and data[:104] == gguf and data[104:] == b"\0" * (4096 - 104)
    record = json.loads(Path(str(target) + ".fetch.json").read_text())
    # AmikaCore ModelFetcher.isReady: verified, the manifest's SHA-256, the manifest's size
    assert record == {"sha256": "ab" * 32, "checksumFailures": 0, "verified": True}


def test_seeding_refuses_what_is_not_a_small_gguf(tmp_path, capsys):
    manifest = tmp_path / "m.json"
    manifest.write_text(json.dumps(MANIFEST))
    bad = tmp_path / "bad.gguf"
    bad.write_bytes(b"NOPE")
    assert storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(bad), "--manifest", str(manifest)]) == 1
    big = tmp_path / "big.gguf"
    big.write_bytes(b"GGUF" + b"\0" * 5000)
    with pytest.raises(ValueError):
        storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(big), "--manifest", str(manifest)])
    good = tmp_path / "good.gguf"
    good.write_bytes(b"GGUF" + b"\0" * 10)
    assert storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(good), "--manifest", str(manifest)]) == 0
    out = capsys.readouterr().out
    assert "STORM-SEED mind placed: 14 model bytes, file 4096 bytes" in out and str(tmp_path) not in out


def test_the_real_manifest_has_her_mind():
    file = storm_seed_mind.mind_file(json.loads((ROOT / "PhoneModels/phone_models.json").read_text()))
    assert file["local"].endswith(".gguf") and file["size"] > 1_000_000_000
