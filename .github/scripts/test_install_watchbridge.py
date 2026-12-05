"""docs/INSTALL.md "Free Apple ID with your Mac: WatchBridge" (phone-ship round 4, D-402): the steps the user's own
setup needs are there, each still marked as not measured on iOS 27, and the Mac Bridge stays optional."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOC = (ROOT / "docs/INSTALL.md").read_text(encoding="utf-8")


def section() -> str:
    start = DOC.index("## Free Apple ID with your Mac: WatchBridge")
    return DOC[start:DOC.index("\n## ", start + 4)]


def test_the_watchbridge_section_has_every_step_of_the_users_setup():
    text = section()
    for part in ("-22411", "WatchBridge-0.1.8-x86_64.dmg", "Open Anyway", "Developer Mode", "Amika-unsigned-ipa",
                 "VPN & Device Management", "Her mind on this iPhone", "Wi-Fi", "7 days", "com.amika26698",
                 "The one-hour checklist (Mac + WatchBridge)", "- [ ]"):
        assert part in text, part


def test_it_claims_nothing_measured_on_ios_27_and_keeps_the_bridge_optional():
    text = section()
    assert 'Every step below is "not measured on iOS 27"' in text
    assert "The Mac Bridge stays optional" in text and "Pairing a Mac Bridge is\n   not needed" in text
    # what a free team leaves out is said, with what was only read
    assert "increased memory limit" in text and "App Group is renamed" in text and "read in its\ncode" in text
    assert "#free-apple-id-with-your-mac-watchbridge" in DOC  # linked from the top
