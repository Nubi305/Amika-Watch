"""memory_entitlement.py: the signed iPhone app keeps increased-memory-limit, or the run says the exact clicks."""
from __future__ import annotations

import plistlib
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import memory_entitlement as me  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def plist(d: dict, header: bytes = b"") -> bytes:
    return header + plistlib.dumps(d)


def test_kept_at_signing_passes():
    ok, line = me.verdict(plist({me.KEY: True, "com.apple.developer.healthkit": True}))
    assert ok and "is in the signed" in line


def test_codesigns_header_line_before_the_plist_is_skipped():
    ok, _ = me.verdict(plist({me.KEY: True}, header=b"Executable=/x/Amika.app/Amika\n"))
    assert ok


def test_dropped_at_signing_names_the_clicks_and_does_not_fail_unless_strict(tmp_path, capsys):
    f = tmp_path / "ent.plist"
    f.write_bytes(plist({"com.apple.developer.healthkit": True}))
    assert me.main([str(f)]) == 0
    out = capsys.readouterr().out
    assert "NOT in the signed" in out and "Increased Memory Limit" in out and "TESTFLIGHT_DAY.md" in out
    assert me.main([str(f), "--strict"]) == 1


def test_false_or_no_plist_counts_as_missing():
    assert not me.verdict(plist({me.KEY: False}))[0]
    assert not me.verdict(b"")[0]
    assert not me.verdict(b"<plist>broken")[0]


def test_the_app_asks_for_it_and_testflight_checks_the_signed_archive():
    assert me.KEY in (ROOT / "Config/Entitlements/AmikaPhone.entitlements").read_text()
    flow = (ROOT / ".github/workflows/testflight.yml").read_text()
    assert "memory_entitlement.py" in flow and "codesign -d --entitlements" in flow
    assert "Increased Memory Limit" in (ROOT / "docs/TESTFLIGHT_DAY.md").read_text()


def test_an_unreadable_file_reports_and_never_stops_the_upload(tmp_path, capsys):
    missing = tmp_path / "none.plist"
    assert me.main([str(missing)]) == 0
    assert "not checked" in capsys.readouterr().out
    assert me.main([str(missing), "--strict"]) == 1


def test_the_upload_step_never_fails_on_the_memory_check():
    flow = (ROOT / ".github/workflows/testflight.yml").read_text()
    line = next(l for l in flow.splitlines() if "memory_entitlement.py" in l)
    assert "--strict" not in line and line.rstrip().endswith("|| true")
