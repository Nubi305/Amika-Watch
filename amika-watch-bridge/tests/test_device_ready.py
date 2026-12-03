"""tools/device_ready.py: the verdict resideload.sh --check and setup-mac.sh --check print. The devicectl text below is
what Apple's forums show (threads 812754, Jan 2026, and 847600, Sep 2026); the user's own devices: not measured."""
import json
import subprocess
import sys
from pathlib import Path

import pytest

TOOL = Path(__file__).resolve().parents[2] / "tools" / "device_ready.py"
UDID = "00008150-000A1B2C3D4E5F60"


def phone(version="27.2.1", ddi=None):
    props = {"name": "Somebody's iPhone", "osVersionNumber": version}
    if ddi is not None:
        props["ddiServicesAvailable"] = ddi
    return {"hardwareProperties": {"platform": "iOS", "deviceType": "iPhone", "udid": UDID,
                                   "marketingName": "iPhone 17 Pro Max"},
            "connectionProperties": {"pairingState": "paired"}, "deviceProperties": props}


def ask(tmp_path, devices, *, status=None, said="", preferred=None, preferred_text="", device=""):
    (tmp_path / "devices.json").write_text(devices if isinstance(devices, str) else json.dumps({"result": {"devices": devices}}))
    (tmp_path / "ddi.txt").write_text(said)
    (tmp_path / "preferred.txt").write_text(preferred_text)
    (tmp_path / "preferred.json").write_text(json.dumps(preferred) if preferred is not None else "")
    args = [sys.executable, "-I", str(TOOL), "--xcode", "26.3", "--devices", str(tmp_path / "devices.json"),
            "--ddi-stderr", str(tmp_path / "ddi.txt"), "--ddi-services", str(tmp_path / "missing.json"),
            "--preferred-ddi", str(tmp_path / "preferred.json"), "--preferred-text", str(tmp_path / "preferred.txt")]
    if status is not None:
        args += ["--ddi-status", str(status)]
    if device:
        args += ["--device", device]
    result = subprocess.run(args, capture_output=True, text=True, timeout=30)
    assert result.returncode == 0 and not result.stderr, result.stderr
    rows = [line.split("\t") for line in result.stdout.splitlines()]
    return rows, next(r for r in rows if r[0] == "verdict")


@pytest.mark.parametrize("text", [
    "WARNING: No usable DDI found for the iOS platform (The DDI's CoreDevice content is too old.).",
    "WARNING: No DDI was found for the iOS platform.",
    "The developer disk image could not be mounted on this device.\nDomain: com.apple.dt.CoreDeviceError\nCode: 12040",
    "Unable to find a valid DDI for the iOS platform.",
])
def test_each_no_ddi_message_means_no_developer_services(tmp_path, text):
    _, verdict = ask(tmp_path, [phone()], status=1, said=text)
    assert verdict[1] == "no-services"
    assert verdict[2] == "this Xcode has no developer services for this iOS (Xcode 26.3, iPhone on iOS 27.2.1)"


def test_the_no_ddi_message_wins_even_when_the_services_call_exits_zero(tmp_path):
    _, verdict = ask(tmp_path, [phone()], status=0, preferred_text="WARNING: No usable DDI found for the iOS platform")
    assert verdict[1] == "no-services"


def test_unusable_ios_disk_image_in_json(tmp_path):
    preferred = {"result": {"x": [{"ddiMetadata": {"platform": "watchOS", "isUsable": True}},
                                  {"ddiMetadata": {"platform": "iOS", "isUsable": False, "contentIsCompatible": False}}]}}
    assert ask(tmp_path, [phone()], status=1, preferred=preferred)[1][1] == "no-services"


def test_services_answered_means_way_1_should_work(tmp_path):
    _, verdict = ask(tmp_path, [phone()], status=0)
    assert verdict[1] == "works" and verdict[2].startswith("way 1 should work (Xcode 26.3, iPhone on iOS 27.2.1")


def test_the_device_list_flag_counts_both_ways(tmp_path):
    assert ask(tmp_path, [phone(ddi=True)])[1][1] == "works"
    assert ask(tmp_path, [phone(ddi=False)])[1][1] == "no-services"


def test_a_failure_with_unknown_words_is_never_a_verdict(tmp_path):
    _, verdict = ask(tmp_path, [phone()], status=2, said="The operation couldn't be completed.")
    assert verdict[1] == "unknown" and "not read whether" in verdict[2]


def test_the_watch_is_listed_with_its_version_and_no_name(tmp_path):
    watch = {"hardwareProperties": {"platform": "watchOS", "udid": "W1", "marketingName": "Apple Watch Series 11"},
             "deviceProperties": {"name": "Somebody's Watch", "osVersionNumber": "27.1"}}
    rows, _ = ask(tmp_path, [phone(), watch], status=0)
    assert ["watch", "W1", "Apple Watch Series 11", "27.1"] in rows
    assert ["iphone", UDID, "iPhone 17 Pro Max", "27.2.1"] in rows
    assert "Somebody" not in json.dumps(rows)


def test_no_iphone_or_two_iphones(tmp_path):
    assert ask(tmp_path, [])[1][1] == "unknown"
    other = phone()
    other["hardwareProperties"]["udid"] = "OTHER"
    assert "more than one iPhone" in ask(tmp_path, [phone(), other])[1][2]
    assert ask(tmp_path, [phone(), other], device=UDID, status=0)[1][1] == "works"


@pytest.mark.parametrize("odd", ["", "not json", "[]", '{"result": 3}', '{"result": {"devices": [3, null, {"hardwareProperties": []}]}}'])
def test_odd_device_lists_never_raise(tmp_path, odd):
    _, verdict = ask(tmp_path, odd)
    assert verdict[1] == "unknown"


def test_an_iphone_xcode_lists_as_unsupported_has_no_developer_services(tmp_path):
    # devicectl's pairingState when this Xcode cannot serve the iPhone's iOS (docs/briefs/install-week.md).
    unsupported = phone()
    unsupported["connectionProperties"] = {"pairingState": "unsupported", "tunnelState": "unavailable"}
    rows, verdict = ask(tmp_path, [unsupported])
    assert ["iphone", UDID, "iPhone 17 Pro Max", "27.2.1"] in rows
    assert verdict[1] == "no-services" and "unsupported" in verdict[2] and "iOS 27.2.1" in verdict[2]
