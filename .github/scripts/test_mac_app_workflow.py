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


def _mac_shared_files() -> list[str]:
    project = yaml.safe_load((WORKFLOW.parents[2] / "project.yml").read_text(encoding="utf-8"))
    sources = project["targets"]["AmikaMac"]["sources"]
    return [s for s in sources if isinstance(s, str) and s.startswith("Shared/")]


def _top_level_types(text: str) -> set[str]:
    import re

    return set(re.findall(r"^(?:@\w+\s+)*(?:public |private |fileprivate |internal |final )*"
                          r"(?:struct|class|enum|protocol|actor|typealias|extension)\s+([A-Z]\w*)", text, re.M))


def test_the_mac_target_lists_every_shared_file_its_shared_files_use():
    """Task desktop-c item 3: AmikaMac compiles a hand-picked part of Shared/. A Shared file it lists that starts
    using a type from a Shared file it does not list breaks only the Mac build, which runs by hand: catch it here."""
    import re

    root = WORKFLOW.parents[2]
    listed = _mac_shared_files()
    for path in listed:
        assert (root / path).is_file(), f"project.yml lists {path} for AmikaMac but it does not exist"
    defined_in = {}
    for f in sorted((root / "Shared").glob("*.swift")):
        for name in _top_level_types(f.read_text(encoding="utf-8")):
            defined_in.setdefault(name, set()).add(f"Shared/{f.name}")
    # Mac-only replacements (AmikaMac/) and AmikaCore may define the same names; those count as present.
    elsewhere = set()
    for f in list((root / "AmikaMac").glob("*.swift")) + list((root / "AmikaCore/Sources").rglob("*.swift")):
        elsewhere |= _top_level_types(f.read_text(encoding="utf-8"))
    used_by_mac = [root / p for p in listed] + list((root / "AmikaMac").glob("*.swift"))
    missing = {}
    for f in used_by_mac:
        text = re.sub(r"//.*", "", f.read_text(encoding="utf-8"))
        # #if os(iOS)/os(watchOS) blocks are not compiled on the Mac: drop them roughly (to the matching #endif/#else).
        text = re.sub(r"#if os\((?:iOS|watchOS)\).*?#(?:endif|else)", "", text, flags=re.S)
        for word in set(re.findall(r"\b([A-Z]\w+)\b", text)):
            homes = defined_in.get(word)
            if not homes or word in elsewhere or homes & set(listed):
                continue
            missing.setdefault(word, sorted(homes))
    assert not missing, f"AmikaMac uses Shared types from files project.yml does not list for it: {missing}"


def test_the_intel_app_is_kept_as_a_download_after_its_build():
    """The user's Mac is Intel: the x86_64 Release app is zipped with ditto and kept 30 days, right after its build."""
    steps = load()["jobs"]["mac"]["steps"]
    names = [s.get("name") for s in steps]
    build = names.index("Build AmikaMac Release for x86_64 (the user's Mac is Intel)")
    upload = names.index("Upload the Intel Mac app")
    assert upload == build + 1
    assert "ditto -c -k --keepParent" in steps[build]["run"]
    step = steps[upload]
    assert step["uses"].startswith("actions/upload-artifact@")
    assert step["with"]["name"] == "AmikaMac-x86_64" and step["with"]["path"] == "build/AmikaMac-x86_64.zip"
    assert step["with"]["if-no-files-found"] == "error" and step["with"]["retention-days"] == 30
