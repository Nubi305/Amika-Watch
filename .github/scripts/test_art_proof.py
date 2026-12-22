"""The art-pack proof's helpers (art_proof.py) and its workflow's triggers (macOS runners are scarce: by hand only)."""
import hashlib
import json
import sys
from pathlib import Path

import pytest
import yaml

sys.path.insert(0, str(Path(__file__).resolve().parent))
import art_proof  # noqa: E402

WORKFLOW = Path(__file__).resolve().parents[1] / "workflows" / "art-proof.yml"
ROOT = Path(__file__).resolve().parents[2]
KEY = "a-made-up-key"


def bridge(targets: dict[str, dict[str, bytes]], damage: str | None = None):
    """A stand-in for GET on the Bridge: the index and the files, by URL."""
    index = {"schema": "amika-art-pack/1", "version": "0" * 64, "targets": {
        target: {"method": "layers", "files": [
            {"name": name, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)} for name, data in files.items()]}
        for target, files in targets.items()}}

    def get(url: str, key: str) -> bytes:
        assert key == KEY
        if url.endswith("/art/manifest"):
            return json.dumps(index).encode()
        target, name = url.split("/art/file/")[1].split("/")
        return b"damaged" if name == damage else targets[target][name]

    return get


FILES = {"manifest.json": b"{}", "base.png": b"base", "eyes_closed.png": b"eyes"}


def test_fetch_keeps_the_index_and_every_watch_targets_files(tmp_path):
    get = bridge({"phone": FILES, "watch-40": FILES, "watch-49": dict(FILES, **{"mouth_a.png": b"mouth"})})
    assert art_proof.fetch("http://127.0.0.1:8765", KEY, tmp_path, get) == (2, 7)
    assert json.loads((tmp_path / "index.json").read_text())["schema"] == "amika-art-pack/1"
    assert (tmp_path / "watch-49" / "mouth_a.png").read_bytes() == b"mouth"
    assert not (tmp_path / "phone").exists()  # the Watch is never handed the iPhone's size


def test_fetch_refuses_a_file_that_does_not_match_its_hash(tmp_path):
    with pytest.raises(ValueError, match="SHA-256"):
        art_proof.fetch("http://127.0.0.1:8765", KEY, tmp_path, bridge({"watch-40": FILES}, damage="base.png"))


def test_fetch_refuses_odd_names_and_an_index_without_a_watch_target(tmp_path):
    with pytest.raises(ValueError, match="odd name"):
        art_proof.fetch("http://127.0.0.1:8765", KEY, tmp_path, bridge({"watch-40": {"manifest.json": b"{}", "../x.png": b"x"}}))
    with pytest.raises(ValueError, match="odd name"):
        art_proof.fetch("http://127.0.0.1:8765", KEY, tmp_path, bridge({"../watch-40": FILES}))
    with pytest.raises(ValueError, match="no watch target"):
        art_proof.fetch("http://127.0.0.1:8765", KEY, tmp_path, bridge({"phone": FILES}))


def test_only_a_bridge_on_this_machine_is_asked():
    with pytest.raises(ValueError, match="127.0.0.1"):
        art_proof.http_get("http://example.com/art/manifest", KEY)


LOG = """
Test Case '-[AmikaPhoneUITests.ArtProofUITests testA_WithNoPackOnTheBridgeThePlaceholderShows]' started.
Test Case '-[AmikaPhoneUITests.ArtProofUITests testA_WithNoPackOnTheBridgeThePlaceholderShows]' passed (31.2 seconds).
ArtProofUITests.swift:112: error: -[AmikaPhoneUITests.ArtProofUITests testB_HomeShowsThePackFromTheBridge] : XCTAssertTrue failed - Home does not show the pack's art 60 s after the Bridge answered: pixels=4 head=0.000
Test Case '-[AmikaPhoneUITests.ArtProofUITests testB_HomeShowsThePackFromTheBridge]' failed (75.0 seconds).
"""
A, B, WORDS = "testA_WithNoPackOnTheBridgeThePlaceholderShows", "testB_HomeShowsThePackFromTheBridge", "Home does not show the pack's art"


def test_the_no_pack_phase_is_good_only_when_the_pack_check_failed_for_the_right_reason():
    assert art_proof.must_fail(LOG, A, B, WORDS) == []
    passed_anyway = LOG.replace("' failed (75", "' passed (75")
    assert any("cannot fail" in p for p in art_proof.must_fail(passed_anyway, A, B, WORDS))
    assert art_proof.must_fail(LOG.replace("Home does not show", "No face on Home"), A, B, WORDS)  # failed for another reason
    assert any("did not run" in p for p in art_proof.must_fail("", A, B, WORDS))
    assert art_proof.must_fail(LOG.replace("' passed (31", "' failed (31"), A, B, WORDS)


def test_served_counts_the_bridges_own_art_requests():
    log = "\n".join([
        json.dumps({"path": "/art/manifest", "status": 404}),
        json.dumps({"path": "/art/manifest", "status": 200}),
        json.dumps({"path": "/art/file/{target}/{name}", "status": 200}),
        json.dumps({"path": "/art/file/{target}/{name}", "status": 200}),
        json.dumps({"path": "/health", "status": 200}),
        "not json", "[1, 2]",
    ])
    assert art_proof.served(log) == {"index 404": 1, "index 200": 1, "file 200": 2}


def test_cli(tmp_path, capsys):
    log = tmp_path / "x.log"
    log.write_text(LOG)
    assert art_proof.main(["must-fail", str(log), A, B, WORDS]) == 0
    assert art_proof.main(["must-fail", str(log), B, A, WORDS]) == 1
    assert art_proof.main(["served", str(log)]) == 0
    assert "none" in capsys.readouterr().out
    assert art_proof.main([]) == 2


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_served_says_so_when_a_phase_never_ran(tmp_path, capsys):
    assert art_proof.main(["served", str(tmp_path / "missing.log")]) == 0
    assert "did not run" in capsys.readouterr().out


def test_the_watch_half_does_not_wait_for_the_iphone_build():
    steps = load()["jobs"]["art-proof"]["steps"]
    names = [step.get("name", "") for step in steps]
    watch = next(i for i, n in enumerate(names) if n.startswith("Watch:"))
    build = names.index("Build the iPhone app and its UI tests")
    assert watch < build
    assert "iosbuild" not in steps[watch].get("if", "")
    for step in steps:  # each Bridge is gone before the next starts on the same port
        run = step.get("run", "")
        if "kill " in run:
            assert "|| break" in run.split("kill ", 1)[1]


def test_the_workflow_starts_by_hand_only_on_the_users_toolchain():
    workflow = load()
    assert list(workflow["on"]) == ["workflow_dispatch"]
    job = workflow["jobs"]["art-proof"]
    assert job["runs-on"] == "macos-15"  # D-61: Xcode 26.3
    assert job["timeout-minutes"] <= 90


def test_the_workflow_and_the_ui_tests_agree_on_the_bridge_and_the_test_names():
    text = WORKFLOW.read_text(encoding="utf-8")
    tests = (WORKFLOW.parents[2] / "AmikaPhoneUITests/ArtProofUITests.swift").read_text(encoding="utf-8")
    env = load()["jobs"]["art-proof"]["env"]
    assert f'static let bridgeURL = "http://127.0.0.1:{env["BRIDGE_PORT"]}"' in tests
    assert f'static let bridgeKey = "{env["BRIDGE_API_KEY"]}"' in tests
    assert len(env["BRIDGE_API_KEY"]) >= 32 and "made-up" in env["BRIDGE_API_KEY"]
    for name in (A, B):
        assert f"func {name}()" in tests and name in text
    assert WORDS in tests and WORDS in text
    assert "secrets." not in text  # nothing private is needed, and nothing private is used


def test_the_watch_scroll_starts_above_her_face():
    # Run 47004745570: drags that started on her face were taken by the hold-to-talk area and never scrolled.
    swift = (ROOT / "AmikaWatchUITests/ArtProofUITests.swift").read_text()
    reveal = swift[swift.index("func reveal"):swift.index("func launchWithPack")]
    assert "dy: 0.35" in reveal and "dy: 0.7" not in reveal


def test_phone_tests_bring_the_minimized_tab_bar_back():
    # Run 47004745570: after scrolling Settings the tab bar was minimized and the Amika tab was not there.
    assert ".tabBarMinimizeBehavior(.onScrollDown)" in (ROOT / "AmikaPhone/Views/PhoneViews.swift").read_text()
    for name in ("ArtProofUITests.swift", "FirstEveningUITests.swift"):
        swift = (ROOT / "AmikaPhoneUITests" / name).read_text()
        assert 'tabBars.buttons["Amika"].tap()' not in swift and 'tabBars.buttons["Settings"].tap()' not in swift
        assert 'tabBars.buttons["Chat"].tap()' not in swift and "Tabs.open(" in swift


def test_ui_tests_use_no_key_paths_to_element_properties():
    # Run 47020459526: `.map(\.label)` on XCUIElements does not build in Swift 6 ("cannot form key path to main
    # actor-isolated property 'label'"), and swiftc -parse on Linux cannot see that.
    import re
    for folder in ("AmikaPhoneUITests", "AmikaWatchUITests"):
        for path in (ROOT / folder).glob("*.swift"):
            found = re.findall(r"\(\\\.(?:label|identifier|value|frame|exists|isHittable)\)", path.read_text())
            assert not found, f"{path.name}: {found}; use a closure such as map {{ $0.label }}"


def test_the_mouth_tests_verdicts_and_traces_reach_the_log():
    # Run 47307288930: the test steps' grep | head -400 dropped every MOUTH-PROOF and MOUTH-TRACE line.
    steps = load()["jobs"]["art-proof"]["steps"]
    names = [step.get("name", "") for step in steps]
    step = next(step for step in steps if step.get("name") == "Her mouth's trace and verdicts into the log")
    assert step["if"] == "always()"
    for log in ("build/watch-pack.log", "build/ios-pack.log"):
        assert log in step["run"]
    assert 'grep -E "MOUTH-PROOF"' in step["run"]
    # A line each (run 47317195892 printed no iPhone trace when each was one block).
    assert 'grep -E "MOUTH-TRACE"' in step["run"]
    # After both test steps, which write those logs.
    watch = next(i for i, n in enumerate(names) if n.startswith("Watch: the pack handed over"))
    phone = next(i for i, n in enumerate(names) if n.startswith("iPhone: Home shows the pack"))
    assert names.index(step["name"]) > max(watch, phone)
    # The UI tests print exactly the markers the step looks for.
    for folder in ("AmikaPhoneUITests", "AmikaWatchUITests"):
        source = (ROOT / folder / "ArtProofUITests.swift").read_text()
        assert 'print("MOUTH-TRACE \\(name) | \\(line)")' in source
        assert 'begin\\n' not in source   # no trace printed as one block
        assert '"MOUTH-PROOF' in source
