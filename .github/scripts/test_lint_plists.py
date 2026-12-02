"""lint_plists: duplicate keys are caught (plistlib alone keeps the last one silently)."""
from pathlib import Path

import lint_plists

ROOT = Path(__file__).resolve().parents[2]
PLIST = b"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>NSSpeechRecognitionUsageDescription</key><string>first text, lost</string>
<key>Nested</key><dict><key>a</key><true/><key>b</key><true/></dict>
<key>NSSpeechRecognitionUsageDescription</key><string>second text, kept</string>
</dict></plist>"""


def test_a_key_twice_in_one_dict_is_reported_once():
    assert lint_plists.duplicate_keys(PLIST) == ["NSSpeechRecognitionUsageDescription"]


def test_the_same_key_in_different_dicts_is_fine():
    two = PLIST.replace(b"<key>NSSpeechRecognitionUsageDescription</key><string>second text, kept</string>\n", b"")
    two = two.replace(b"<key>b</key>", b"<key>NSSpeechRecognitionUsageDescription</key>")
    assert lint_plists.duplicate_keys(two) == []


def test_the_repository_plists_pass():
    assert lint_plists.lint(ROOT) == []
