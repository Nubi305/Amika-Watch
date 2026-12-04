"""tools/device_logs.py against a fake pymobiledevice3 (task device-truth). The fake is a script on PATH that records
every call and, for `crash pull`, writes made-up reports as the iPhone's crash folder holds them (the Watch's in a
ProxiedDevice-... folder); for `syslog live`, prints made-up lines in pymobiledevice3's text format. No real device."""
from __future__ import annotations

import ast
import datetime as dt
import importlib.util
import json
import os
import stat
import subprocess
import sys
import textwrap
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / "tools" / "device_logs.py"


def load():
    spec = importlib.util.spec_from_file_location("device_logs", TOOL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def ips(bundle: str, name: str = "Amika") -> str:
    header = {"app_name": name, "timestamp": "2026-12-03 10:10:10.00 +0000", "app_version": "1.0",
              "build_version": "1", "bundleID": bundle, "name": name, "bug_type": "309"}
    return json.dumps(header) + "\n" + json.dumps({"made_up": True}) + "\n"


FAKE = textwrap.dedent('''\
    #!{python}
    import json, os, sys
    from pathlib import Path
    args = sys.argv[1:]
    with open(os.environ["FAKE_PMD_LOG"], "a") as f:
        f.write(json.dumps(args) + "\\n")
    if args[:2] == ["crash", "pull"]:
        out = Path(args[2])
        for rel, text in json.loads(os.environ["FAKE_PMD_REPORTS"]).items():
            p = out / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text)
    elif args[:2] == ["syslog", "live"]:
        sys.stdout.write(os.environ["FAKE_PMD_LINES"])
    ''')

REPORTS = {
    "Amika-2026-12-03-101010.ips": ips("com.example.amikawatch"),
    "AmikaWidgets-2026-12-03-111111.ips": ips("com.example.amikawatch.widgets", "AmikaWidgets"),
    "ProxiedDevice-Test-Watch/Amika-2026-12-02-090000.ips": ips("com.example.amikawatch.watchkitapp"),
    "ProxiedDevice-Test-Watch/AmikaComplication-2026-12-02-091500.ips":
        ips("com.example.amikawatch.watchkitapp.complication", "AmikaComplication"),
    # Not hers: another app's report, and a report named like hers from another bundle.
    "Safari-2026-12-03-101010.ips": ips("com.apple.mobilesafari", "Safari"),
    "Amika-2026-12-01-080000.ips": ips("com.someoneelse.amikawatch"),
    "JetsamEvent-2026-12-03-101010.ips": "{}\n",
}

LINES = "".join([
    "2026-12-03 10:00:00.000001 Amika{AmikaCore}[101] <NOTICE>: Talk started [com.example.amikawatch][talk]\n",
    "2026-12-03 10:00:00.000002 SpringBoard{SpringBoard}[50] <NOTICE>: nothing of hers\n",
    "\x1b[32m2026-12-03 10:00:01.000003\x1b[0m \x1b[35mAmikaWidgets\x1b[0m{AmikaWidgets}[102] <INFO>: timeline\n",
    "2026-12-03 10:00:02.000004 Amikaphone{X}[103] <INFO>: a different process\n",
    "2026-12-03 10:00:03.000005 locationd{CoreLocation}[60] <INFO>: x [com.example.amikawatch.widgets][geo]\n",
    "2026-12-03 10:00:04.000006 mediaserverd{x}[70] <INFO>: x [com.someoneelse.amikawatch][a]\n",
])


@pytest.fixture
def fake(tmp_path, monkeypatch):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    script = bin_dir / "pymobiledevice3"
    script.write_text(FAKE.format(python=sys.executable))
    script.chmod(script.stat().st_mode | stat.S_IEXEC)
    log = tmp_path / "calls.jsonl"
    monkeypatch.setenv("PATH", f"{bin_dir}{os.pathsep}{os.environ['PATH']}")
    monkeypatch.setenv("FAKE_PMD_LOG", str(log))
    monkeypatch.setenv("FAKE_PMD_REPORTS", json.dumps(REPORTS))
    monkeypatch.setenv("FAKE_PMD_LINES", LINES)
    monkeypatch.delenv("AMIKA_BUNDLE_PREFIX", raising=False)

    def calls():
        return [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []
    return calls


def test_crashes_keeps_only_hers_named_by_day_and_device(fake, tmp_path):
    tool = load()
    out = tmp_path / "AmikaLogs"
    saved = tool.pull_crashes(out, "UDID-1", "com.example")
    names = sorted(str(p.relative_to(out)) for p in saved)
    assert names == [
        "crashes/2026-12-02/watch-Amika-2026-12-02-090000.ips",
        "crashes/2026-12-02/watch-AmikaComplication-2026-12-02-091500.ips",
        "crashes/2026-12-03/iphone-Amika-2026-12-03-101010.ips",
        "crashes/2026-12-03/iphone-AmikaWidgets-2026-12-03-111111.ips",
    ]
    assert (out / names[2]).read_text() == REPORTS["Amika-2026-12-03-101010.ips"]
    calls = fake()
    assert calls[0] == ["crash", "flush", "--udid", "UDID-1"]
    assert calls[1][:2] == ["crash", "pull"] and calls[1][3:5] == ["--match", tool.REPORT_NAME.pattern]
    assert "--erase" not in calls[1], "reports are left on the iPhone unless asked"
    # A second pull saves nothing new.
    assert tool.pull_crashes(out, "UDID-1", "com.example") == []


def test_erase_only_when_asked(fake, tmp_path):
    load().pull_crashes(tmp_path / "o", None, "com.example", erase=True)
    pull = [c for c in fake() if c[:2] == ["crash", "pull"]][0]
    assert "--erase" in pull and "--udid" not in pull


def test_follow_keeps_her_lines_in_a_file_per_day(fake, tmp_path):
    tool = load()
    out = tmp_path / "AmikaLogs"
    days = iter([dt.datetime(2026, 12, 3, 23, 59), dt.datetime(2026, 12, 4, 0, 1), dt.datetime(2026, 12, 4, 0, 2)])
    echoed = []
    kept = tool.follow_lines(LINES.splitlines(keepends=True), out, tool.bundle_ids("com.example"),
                             now=lambda: next(days), echo=echoed.append)
    assert kept == 3
    assert (out / "logs" / "amika-2026-12-03.log").read_text().splitlines() == [LINES.splitlines()[0]]
    second = (out / "logs" / "amika-2026-12-04.log").read_text().splitlines()
    assert second[0] == "2026-12-03 10:00:01.000003 AmikaWidgets{AmikaWidgets}[102] <INFO>: timeline"  # no colours
    assert "locationd" in second[1]
    assert not any("SpringBoard" in line or "Amikaphone" in line or "someoneelse" in line for line in echoed)


def test_follow_runs_syslog_live_with_her_filters(fake, tmp_path):
    tool = load()
    assert tool.follow(tmp_path / "o", "UDID-2", "com.example") == 0
    call = fake()[0]
    assert call[:3] == ["syslog", "live", "--label"]
    assert call[-2:] == ["--udid", "UDID-2"]
    regexes = [call[i + 1] for i, a in enumerate(call) if a == "--regex"]
    assert r"(^|\s)Amika\{" in regexes and r"com\.example\.amikawatch" in regexes
    logs = list((tmp_path / "o" / "logs").glob("amika-*.log"))
    assert len(logs) == 1 and len(logs[0].read_text().splitlines()) == 3


def test_the_cli_end_to_end(fake, tmp_path):
    env = dict(os.environ, AMIKA_BUNDLE_PREFIX="com.example")
    result = subprocess.run([sys.executable, str(TOOL), "crashes", "--out", str(tmp_path / "o")],
                            capture_output=True, text=True, env=env)
    assert result.returncode == 0, result.stderr
    assert "4 new crash report(s)" in result.stdout


def test_prefix_from_the_xcconfig_and_refused_when_odd(monkeypatch):
    tool = load()
    monkeypatch.delenv("AMIKA_BUNDLE_PREFIX", raising=False)
    assert tool.bundle_prefix(None) == "com.yourname"  # Config/Base.xcconfig's placeholder
    assert tool.bundle_ids("com.x")[1] == "com.x.amikawatch.watchkitapp"
    with pytest.raises(SystemExit):
        tool.bundle_prefix("com.x; rm -rf /")


def test_a_failed_pull_says_what_to_check(tmp_path, monkeypatch):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    script = bin_dir / "pymobiledevice3"
    script.write_text(f"#!{sys.executable}\nimport sys\nsys.stderr.write('Failed to connect to usbmuxd socket')\n"
                      "sys.exit(1)\n")
    script.chmod(0o755)
    monkeypatch.setenv("PATH", f"{bin_dir}{os.pathsep}{os.environ['PATH']}")
    with pytest.raises(SystemExit, match="unlocked and trusting this Mac"):
        load().pull_crashes(tmp_path / "o", None, "com.example")
    assert not (tmp_path / "o").exists()


def test_never_uploads():
    """No network module, and pymobiledevice3 only through the read-only allowlist."""
    tree = ast.parse(TOOL.read_text())
    imported = {alias.name.split(".")[0] for node in ast.walk(tree) if isinstance(node, ast.Import) for alias in node.names}
    imported |= {node.module.split(".")[0] for node in ast.walk(tree) if isinstance(node, ast.ImportFrom) and node.module}
    assert not imported & {"socket", "urllib", "http", "requests", "httpx", "ftplib", "smtplib", "ssl", "asyncio"}
    tool = load()
    assert set(tool.ALLOWED) == {("crash", "flush"), ("crash", "pull"), ("syslog", "live")}
    for forbidden in (["afc", "push"], ["crash", "shell"], ["apps", "install"], ["crash", "webdav"]):
        with pytest.raises(RuntimeError):
            tool.check_allowed(forbidden)
