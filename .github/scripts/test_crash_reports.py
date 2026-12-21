"""crash_reports.py: the app's crash reports after a probe, a few lines each. The reports below are made up."""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from crash_reports import main, parse_ips, reports, summary  # noqa: E402

HEADER = {"app_name": "AmikaPhone", "timestamp": "2026-12-12 22:05:12.00 +0000"}
BODY = {
    "procName": "AmikaPhone",
    "exception": {"type": "EXC_CRASH", "signal": "SIGABRT", "codes": "0x0, 0x0"},
    "termination": {"indicator": "Abort trap: 6", "reasons": ["made-up reason"]},
    "asi": {"UIKitCore": ["made-up assertion words"]},
    "usedImages": [{"name": "AmikaPhone.debug.dylib"}, {"name": "UIKitCore"}],
    "lastExceptionBacktrace": [{"imageIndex": 1, "symbol": "-[UIWindow madeUp]"}],
    "faultingThread": 1,
    "threads": [
        {"frames": [{"imageIndex": 1, "symbol": "idle"}]},
        {"frames": [{"imageIndex": 0, "symbol": "CrisisCardCover.reconcile()"}, {"imageIndex": 9, "imageOffset": 42}]},
    ],
}


def ips(header=HEADER, body=BODY) -> str:
    return json.dumps(header) + "\n" + json.dumps(body, indent=2)


def test_an_ips_report_gives_the_exception_the_reason_and_the_crashed_thread():
    lines = summary(ips())
    text = "\n".join(lines)
    assert "app=AmikaPhone" in lines[0] and "2026-12-12" in lines[0]
    assert "exception=EXC_CRASH signal=SIGABRT" in text
    assert "termination=Abort trap: 6 made-up reason" in text
    assert "info UIKitCore: made-up assertion words" in text
    assert "exception backtrace:" in text and "UIKitCore -[UIWindow madeUp]" in text
    assert "thread 1 (crashed):" in text
    assert "AmikaPhone.debug.dylib CrisisCardCover.reconcile()" in text
    assert "? +42" in text  # an image index out of range, and a frame with no symbol
    assert "idle" not in text  # only the thread that crashed


def test_frames_are_cut_at_the_limit():
    body = dict(BODY, threads=[{}, {"frames": [{"imageIndex": 0, "symbol": f"f{i}"} for i in range(40)]}])
    lines = summary(ips(body=body), frames=5)
    assert sum(1 for line in lines if line.startswith("  ") and " f" in line) == 5


def test_an_unreadable_report_says_so_and_does_not_fail():
    assert parse_ips("not json\nnot json either") == ({}, {})
    assert summary("plain text crash log\nline two")[0].startswith("unreadable")
    assert summary("") == ["empty"]


def test_the_newest_reports_of_the_app_only(tmp_path, capsys):
    for i, name in enumerate(["AmikaPhone-1.ips", "AmikaPhone-2.ips", "Other-1.ips", "AmikaPhone-3.txt"]):
        path = tmp_path / name
        path.write_text(ips())
        os.utime(path, (1_000 + i, 1_000 + i))
    assert [p.name for p in reports(tmp_path, "AmikaPhone", 3)] == ["AmikaPhone-2.ips", "AmikaPhone-1.ips"]
    assert main(["--dir", str(tmp_path), "--app", "AmikaPhone", "--newest", "1"]) == 0
    out = capsys.readouterr().out.splitlines()
    assert out[0] == "CRASH-REPORT AmikaPhone-2.ips"
    assert all(line.startswith("CRASH-") for line in out)
    # Only this run's: a report older than the job's start is not read as this run's.
    assert [p.name for p in reports(tmp_path, "AmikaPhone", 3, since=1_000.5)] == ["AmikaPhone-2.ips"]
    assert main(["--dir", str(tmp_path), "--app", "AmikaPhone", "--since", "2000"]) == 0
    assert capsys.readouterr().out.startswith("CRASH-NONE no AmikaPhone report")


def test_no_report_is_said(tmp_path, capsys):
    assert main(["--dir", str(tmp_path / "missing")]) == 0
    assert capsys.readouterr().out.startswith("CRASH-NONE no Amika report")


def test_the_phone_apps_own_executable_name(tmp_path, capsys):
    # crash-hunt: the iPhone app's executable is "Amika" (project.yml PRODUCT_NAME), so its reports are "Amika-*.ips";
    # the default looked for "AmikaPhone" and printed CRASH-NONE for probe 50685594947, where the app died twice.
    for i, name in enumerate(["Amika-2026-12-20-222651.ips", "AmikaPhoneUITests-Runner-2026-12-20.ips"]):
        path = tmp_path / name
        path.write_text(ips())
        os.utime(path, (1_000 + i, 1_000 + i))
    assert main(["--dir", str(tmp_path)]) == 0
    out = capsys.readouterr().out.splitlines()
    assert out[0] == "CRASH-REPORT Amika-2026-12-20-222651.ips"
    assert not any("Runner" in line for line in out)
