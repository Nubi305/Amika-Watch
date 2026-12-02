"""The CI helper scripts in .github/scripts (design piece; review v15-design #4 and #10)."""
import importlib.util
import json
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[2] / ".github" / "scripts"


def load(name):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


pick_simulator = load("pick_simulator")
name_screens = load("name_screens")

WATCH = {
    "com.apple.CoreSimulator.SimRuntime.watchOS-11-5": [{"name": "Apple Watch SE (40mm)", "udid": "OLD-40"}],
    "com.apple.CoreSimulator.SimRuntime.watchOS-26-5": [
        {"name": "Apple Watch Series 11 (46mm)", "udid": "NEW-46"},
        {"name": "Apple Watch Ultra 3 (49mm)", "udid": "NEW-ULTRA"},
    ],
    "com.apple.CoreSimulator.SimRuntime.iOS-26-0": [{"name": "iPhone 17", "udid": "PHONE"}],
}


def udid(devices, platform, names):
    found = pick_simulator.pick(devices, platform, names.split("|"))
    return found and found[0]["udid"]


def test_newest_runtime_beats_a_better_name_on_an_old_runtime():
    # The review's probe: the old order picked OLD-40 on watchOS 11.5, below the 26 deployment target.
    assert udid(WATCH, "watchOS", "40mm|41mm|42mm|Watch") == "NEW-46"


def test_name_priority_within_the_newest_runtime():
    devices = dict(WATCH)
    devices["com.apple.CoreSimulator.SimRuntime.watchOS-26-5"] = WATCH["com.apple.CoreSimulator.SimRuntime.watchOS-26-5"] + [
        {"name": "Apple Watch Series 11 (42mm)", "udid": "NEW-42"}
    ]
    assert udid(devices, "watchOS", "40mm|41mm|42mm|Watch") == "NEW-42"
    assert udid(devices, "watchOS", "Ultra") == "NEW-ULTRA"


def test_versions_compare_numerically_and_platforms_stay_apart():
    devices = {
        "com.apple.CoreSimulator.SimRuntime.iOS-9-0": [{"name": "iPhone 6", "udid": "NINE"}],
        "com.apple.CoreSimulator.SimRuntime.iOS-26-1": [{"name": "iPhone 17", "udid": "TWENTYSIX"}],
    }
    assert udid(devices, "iOS", "iPhone") == "TWENTYSIX"
    assert udid(WATCH, "iOS", "Watch") is None
    assert udid(WATCH, "watchOS", "Nothing") is None


def test_name_screens_renames_by_manifest(tmp_path):
    (tmp_path / "A1B2.png").write_bytes(b"png")
    (tmp_path / "C3D4.png").write_bytes(b"png")
    manifest = [{"attachments": [
        {"exportedFileName": "A1B2.png", "suggestedHumanReadableName": "design-dark home"},
        {"exportedFileName": "C3D4.png", "suggestedHumanReadableName": "watch162-digest.png"},
        {"exportedFileName": "missing.png", "suggestedHumanReadableName": "gone"},
    ]}]
    (tmp_path / "manifest.json").write_text(json.dumps(manifest))
    assert sorted(name_screens.rename_all(tmp_path)) == ["design-dark_home.png", "watch162-digest.png"]
    assert (tmp_path / "design-dark_home.png").read_bytes() == b"png"


def test_name_screens_tolerates_odd_folders(tmp_path):
    assert name_screens.rename_all(tmp_path) == []
    (tmp_path / "manifest.json").write_text("not json")
    assert name_screens.rename_all(tmp_path) == []
