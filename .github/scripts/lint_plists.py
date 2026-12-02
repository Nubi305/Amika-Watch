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
}
root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
problems = []
for path, keys in REQUIRED.items():
    plist = plistlib.loads((root / path).read_bytes())
    for key in keys:
        value = plist.get(key)
        if value in (None, "", [], False):
            problems.append(f"{path}: missing {key}")
        elif isinstance(value, str) and key.endswith("UsageDescription") and len(value) < 15:
            problems.append(f"{path}: {key} is too short to explain why")
print("\n".join(problems) or "Info.plist permission strings: all present")
sys.exit(1 if problems else 0)
