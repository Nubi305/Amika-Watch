"""Fails if a permission string the spec requires is missing from an Info.plist (spec 17.1: 'Missing one = crash on
first permission prompt. Claude must grep Info.plist for all keys before saying done')."""
import plistlib
import sys
from pathlib import Path

REQUIRED = {
    "AmikaWatch/Info.plist": ["NSMicrophoneUsageDescription", "NSHealthShareUsageDescription",
                              "NSHealthUpdateUsageDescription", "WKApplication", "WKCompanionAppBundleIdentifier"],
    "AmikaPhone/Info.plist": ["NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSLocalNetworkUsageDescription",
                              "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSBonjourServices"],
    "AmikaMac/Info.plist": ["NSMicrophoneUsageDescription", "NSAppTransportSecurity"],
}


def duplicate_keys(xml: bytes) -> list[str]:
    """Keys that appear twice in one <dict>. plistlib keeps the last silently, so the first text is lost (audit 2.4)."""
    import xml.etree.ElementTree as ET
    found = []
    for d in ET.fromstring(xml).iter("dict"):
        seen = set()
        for child in d:
            if child.tag == "key":
                if child.text in seen:
                    found.append(child.text)
                seen.add(child.text)
    return found


def lint(root: Path) -> list[str]:
    problems = []
    for path, keys in REQUIRED.items():
        raw = (root / path).read_bytes()
        problems += [f"{path}: {key} appears twice (only the last one is used)" for key in duplicate_keys(raw)]
        plist = plistlib.loads(raw)
        for key in keys:
            value = plist.get(key)
            if value in (None, "", [], False):
                problems.append(f"{path}: missing {key}")
            elif isinstance(value, str) and key.endswith("UsageDescription") and len(value) < 15:
                problems.append(f"{path}: {key} is too short to explain why")
    for other in sorted(root.glob("*/Info.plist")):  # widgets, complication: no required keys, still no duplicates
        rel = other.relative_to(root).as_posix()
        if rel not in REQUIRED:
            problems += [f"{rel}: {key} appears twice (only the last one is used)" for key in duplicate_keys(other.read_bytes())]
    return problems


if __name__ == "__main__":
    problems = lint(Path(sys.argv[1] if len(sys.argv) > 1 else "."))
    print("\n".join(problems) or "Info.plist permission strings: all present, no duplicate keys")
    sys.exit(1 if problems else 0)
