"""compile_probe.py: which UI tests a compile request's last line asks compile.yml to run."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compile_probe import MOST, SOURCE, Refused, declared, never_started, probe_names, unknown  # noqa: E402

SCRIPT = Path(__file__).resolve().parent / "compile_probe.py"
PAIR = "AmikaPhoneUITests/PairingUITests/testSettingsPairBridgeOpensTheScanner"
DT = "AmikaPhoneUITests/DynamicTypeUITests"


def test_only_the_last_line_counts():
    older = f"- lead aaaa1111: earlier probe: {PAIR}\n"
    assert probe_names(older + "- lead bbbb2222: a plain compile\n") == []
    assert probe_names(older) == [PAIR]
    assert probe_names(older + f"- lead cccc3333: two this time probe: {DT} {PAIR}\n\n\n") == [DT, PAIR]
    assert probe_names("") == [] and probe_names("\n \n") == []


@pytest.mark.parametrize("bad", [
    "AmikaPhoneUITests/PairingUITests; rm -rf ~",
    "AmikaPhoneUITests/PairingUITests/testX$(curl example.com)",
    "AmikaWatchTests/DesignUITests",  # no such target
    "-skip-testing:AmikaPhoneUITests/PairingUITests",
    "AmikaPhoneUITests/PairingUITests/notATest",
    "AmikaPhoneUITests/*",
    "AmikaPhoneUITests/PairingUITests/testA/extra",
    "AmikaPhoneUITests/../AmikaPhoneTests/X",
])
def test_anything_but_a_test_name_is_refused(bad):
    with pytest.raises(Refused):
        probe_names(f"- lead dddd4444: try probe: {PAIR} {bad}\n")


def test_an_empty_or_oversized_probe_is_refused():
    with pytest.raises(Refused):
        probe_names("- lead eeee5555: nothing named probe:\n")
    with pytest.raises(Refused):
        probe_names("- probe: " + " ".join([DT] * (MOST + 1)))
    assert probe_names("- probe: " + " ".join([DT] * MOST)) == [DT] * MOST


def run(tmp_path: Path, text: str) -> subprocess.CompletedProcess:
    request = tmp_path / "REQUEST.md"
    request.write_text(text, encoding="utf-8")
    return subprocess.run([sys.executable, str(SCRIPT), str(request)], capture_output=True, text=True)


def test_the_command_prints_one_argument_per_name_and_fails_a_refused_line(tmp_path):
    asked = run(tmp_path, f"- lead ffff6666: probe: {DT} {PAIR}\n")
    assert asked.returncode == 0 and asked.stdout.split() == [f"-only-testing:{DT}", f"-only-testing:{PAIR}"]
    plain = run(tmp_path, "- lead 77778888: compile only\n")
    assert plain.returncode == 0 and plain.stdout == ""
    refused = run(tmp_path, f"- lead 9999aaaa: probe: {PAIR}`id`\n")
    assert refused.returncode == 2 and refused.stdout == "" and "probe refused" in refused.stderr


def test_the_request_file_on_this_branch_parses():
    root = Path(__file__).resolve().parents[2]
    probe_names((root / "docs/compile/REQUEST.md").read_text(encoding="utf-8"))  # raises if its last line is refused


def test_a_name_that_matches_no_declared_test_is_named_before_the_run(tmp_path):
    (tmp_path / "LabUITests.swift").write_text(
        "final class PhoneLabUITests: XCTestCase {\n    func testLabPassesTheAccessibilityAudit() throws {}\n}\n",
        encoding="utf-8")
    (tmp_path / "PairingUITests.swift").write_text(
        "final class PairingUITests: XCTestCase {\n    func testA() {}\n}\n"
        "extension PairingUITests {\n    func testB() {}\n}\n", encoding="utf-8")
    assert declared(tmp_path) == {"PhoneLabUITests": {"testLabPassesTheAccessibilityAudit"},
                                  "PairingUITests": {"testA", "testB"}}
    # Probe 47637934285: the file's name, not the class's.
    wrong = unknown(["AmikaPhoneUITests/LabUITests/testLabPassesTheAccessibilityAudit"], tmp_path)
    assert len(wrong) == 1 and "no XCTestCase class LabUITests" in wrong[0] and "declares PhoneLabUITests" in wrong[0]
    assert unknown(["AmikaPhoneUITests/PairingUITests/testC"], tmp_path) == [
        "AmikaPhoneUITests/PairingUITests/testC: PairingUITests declares no testC"]
    assert unknown(["AmikaPhoneUITests/PhoneLabUITests/testLabPassesTheAccessibilityAudit",
                    "AmikaPhoneUITests/PairingUITests", "AmikaPhoneUITests/PairingUITests/testB"], tmp_path) == []


def test_the_command_refuses_a_name_that_would_run_nothing(tmp_path):
    refused = run(tmp_path, "- lead 1111bbbb: probe: AmikaPhoneUITests/NoSuchUITests/testNothing\n")
    assert refused.returncode == 2 and refused.stdout == "" and "NoSuchUITests" in refused.stderr


def test_every_name_the_tests_here_use_is_declared():
    assert unknown([PAIR, DT], SOURCE) == []


def test_a_named_test_that_never_started_fails_with_its_name(tmp_path):
    lab = "AmikaPhoneUITests/PhoneLabUITests/testLabPassesTheAccessibilityAudit"
    log = ("Test Case '-[AmikaPhoneUITests.PairingUITests testSettingsPairBridgeOpensTheScanner]' started.\n"
           "Test Case '-[AmikaPhoneUITests.DynamicTypeUITests testKeyTextsAtAccessibilityXXXL]' started.\n")
    assert never_started([PAIR, DT, lab], log) == [lab]
    assert never_started([PAIR, DT], log) == []
    assert never_started([DT], "") == [DT]
    request = tmp_path / "REQUEST.md"
    request.write_text(f"- lead 2222cccc: probe: {PAIR} {lab}\n", encoding="utf-8")
    probe_log = tmp_path / "probe.log"
    probe_log.write_text(log, encoding="utf-8")
    args = [sys.executable, str(SCRIPT), "--started", str(request), str(probe_log)]
    missing = subprocess.run(args, capture_output=True, text=True)
    assert missing.returncode == 1 and missing.stdout.strip() == f"probe: named but never started: {lab}"
    probe_log.write_text(log + f"Test Case '-[AmikaPhoneUITests.PhoneLabUITests testLabPassesTheAccessibilityAudit]' started.\n",
                         encoding="utf-8")
    assert subprocess.run(args, capture_output=True, text=True).returncode == 0
    request.write_text("- lead 3333dddd: compile only\n", encoding="utf-8")
    plain = subprocess.run(args, capture_output=True, text=True)
    assert plain.returncode == 0 and plain.stdout.strip() == "no probe asked"


NAMES = "AmikaPhoneTests/GivenNamesShipTests/testTheNamesListIsReadFromInsideTheApp"


def test_the_unit_tests_hosted_in_the_app_can_be_probed_too():
    assert probe_names(f"- lead 4444eeee: names ship probe: {NAMES} {PAIR}\n") == [NAMES, PAIR]
    assert unknown([NAMES, "AmikaPhoneTests/GivenNamesShipTests"], SOURCE) == []
    assert unknown(["AmikaPhoneTests/NoSuchTests"], SOURCE) == ["AmikaPhoneTests/NoSuchTests: no XCTestCase class NoSuchTests in AmikaPhoneTests"]
    # a unit test's start is told apart from a UI test's of the same class name
    log = "Test Case '-[AmikaPhoneTests.GivenNamesShipTests testTheNamesListIsReadFromInsideTheApp]' started.\n"
    assert never_started([NAMES, "AmikaPhoneUITests/GivenNamesShipTests"], log) == ["AmikaPhoneUITests/GivenNamesShipTests"]


WRIST = "AmikaWatchUITests/WristTapUITests"


def test_the_watch_apps_ui_tests_run_apart_from_the_iphones(tmp_path):
    assert unknown([WRIST, WRIST + "/testHerLineWithHerFace"], SOURCE) == []
    assert unknown(["AmikaWatchUITests/PairingUITests"], SOURCE) == [
        "AmikaWatchUITests/PairingUITests: no XCTestCase class PairingUITests in AmikaWatchUITests"]
    request = tmp_path / "REQUEST.md"
    request.write_text(f"- lead 5555ffff: probe: {PAIR} {WRIST}\n", encoding="utf-8")

    def printed(*flags: str) -> list[str]:
        out = subprocess.run([sys.executable, str(SCRIPT), *flags, str(request)], capture_output=True, text=True)
        assert out.returncode == 0
        return out.stdout.split()

    assert printed() == [f"-only-testing:{PAIR}"]  # the iPhone's step never gets a Watch name
    assert printed("--watch") == [f"-only-testing:{WRIST}"]
    request.write_text(f"- lead 5555ffff: probe: {WRIST}\n", encoding="utf-8")
    assert printed() == [] and printed("--watch") == [f"-only-testing:{WRIST}"]


def test_started_reads_both_simulators_logs(tmp_path):
    request, phone, watch = tmp_path / "REQUEST.md", tmp_path / "probe.log", tmp_path / "probe-watch.log"
    request.write_text(f"- lead 6666aaaa: probe: {PAIR} {WRIST}\n", encoding="utf-8")
    phone.write_text("Test Case '-[AmikaPhoneUITests.PairingUITests testSettingsPairBridgeOpensTheScanner]' started.\n",
                     encoding="utf-8")
    args = [sys.executable, str(SCRIPT), "--started", str(request), str(phone), str(watch)]
    missing = subprocess.run(args, capture_output=True, text=True)  # the Watch's step left no log
    assert missing.returncode == 1 and missing.stdout.strip() == f"probe: named but never started: {WRIST}"
    watch.write_text("Test Case '-[AmikaWatchUITests.WristTapUITests testHerLineWithHerFace]' started.\n", encoding="utf-8")
    assert subprocess.run(args, capture_output=True, text=True).returncode == 0
