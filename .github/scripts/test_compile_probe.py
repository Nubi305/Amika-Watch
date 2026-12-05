"""compile_probe.py: which iPhone UI tests a compile request's last line asks compile.yml to run."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compile_probe import MOST, Refused, probe_names  # noqa: E402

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
    "AmikaWatchUITests/DesignUITests",  # the Watch app is not built for a simulator id here
    "-skip-testing:AmikaPhoneUITests/PairingUITests",
    "AmikaPhoneUITests/PairingUITests/notATest",
    "AmikaPhoneUITests/*",
    "AmikaPhoneUITests/PairingUITests/testA/extra",
    "AmikaPhoneUITests/../AmikaPhoneTests/X",
])
def test_anything_but_an_iphone_ui_test_name_is_refused(bad):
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
