"""The Mac app's workflow uses macOS runners, the scarce part: it runs only when started by hand (docs/MAC_APP.md)."""
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / "workflows" / "mac-app.yml"


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_runs_only_by_hand():
    """macOS runners run one job at a time and dozens queue: a push never starts this workflow."""
    on = load()["on"]
    assert list(on) == ["workflow_dispatch"]
    assert on["workflow_dispatch"]["inputs"]["ui_tests"]["default"] is True


def test_the_build_always_runs_and_the_ui_tests_can_be_left_out():
    steps = load()["jobs"]["mac"]["steps"]
    build = next(s for s in steps if s.get("name") == "Build AmikaMac")
    tests = next(s for s in steps if s.get("name", "").startswith("UI tests"))
    assert "if" not in build
    assert tests["if"] == "inputs.ui_tests"


def test_one_macos_job_with_a_time_limit():
    jobs = load()["jobs"]
    assert list(jobs) == ["mac"]
    assert jobs["mac"]["runs-on"].startswith("macos") and jobs["mac"]["timeout-minutes"] <= 60


def test_built_with_the_users_toolchain_for_macos_sequoia():
    """D-61: the user's Mac cannot run macOS Tahoe, so the app targets macOS 15.0 and CI uses the Xcode 26.3 runner."""
    assert load()["jobs"]["mac"]["runs-on"] == "macos-15"
    project = yaml.safe_load((WORKFLOW.parents[2] / "project.yml").read_text(encoding="utf-8"))
    assert project["options"]["deploymentTarget"]["macOS"] == "15.0"
    assert "deploymentTarget" not in project["targets"]["AmikaMac"]


def test_the_mac_target_lists_the_alive_runtime_its_face_needs():
    """Shared/AmikaFace.swift draws with the alive runtime; the first Mac build failed without these files."""
    project = yaml.safe_load((WORKFLOW.parents[2] / "project.yml").read_text(encoding="utf-8"))
    sources = [s if isinstance(s, str) else s.get("path") for s in project["targets"]["AmikaMac"]["sources"]]
    for name in ("AmikaFace", "AliveAvatar", "ArtPackDisplay", "LipSyncClock", "PetStore", "CrisisCardView"):
        assert f"Shared/{name}.swift" in sources
