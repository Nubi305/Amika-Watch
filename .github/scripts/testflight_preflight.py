"""What would stop TestFlight's first real upload, read from the repo before any Mac minute is spent (easy-install
item 5). testflight.yml runs it first in its upload job; it fails there with these lines instead of after an hour's
archive. Read from Apple's App Store requirements as known, not from a real upload (no paid account exists):
  - every app (the iPhone app and the Watch app) needs an app icon from an asset catalog (CFBundleIconName);
  - export compliance: without ITSAppUsesNonExemptEncryption in the iPhone app's Info.plist each build waits in
    App Store Connect for a manual answer (not a failure; reported as a note);
  - each HealthKit, camera, microphone ... entitlement or API needs its purpose string (checked for HealthKit here).

  python3 .github/scripts/testflight_preflight.py [repo root]     exit 1 when a blocker is found
"""
import plistlib
import sys
from pathlib import Path

APPS = {"AmikaPhone": "the iPhone app", "AmikaWatch": "the Watch app"}


def check(root: Path) -> tuple[list[str], list[str]]:
    blockers, notes = [], []
    for target, name in APPS.items():
        catalogs = [p for p in (root / target).rglob("*.xcassets") if (p / "AppIcon.appiconset").is_dir()]
        if not catalogs:
            blockers.append(f"{name} ({target}) has no AppIcon.appiconset in an asset catalog: App Store Connect "
                            "refuses an app without its icon")
        info = plistlib.loads((root / target / "Info.plist").read_bytes())
        entitlements = (root / f"Config/Entitlements/{target}.entitlements").read_text(encoding="utf-8")
        if "com.apple.developer.healthkit" in entitlements:
            for key in ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"):
                if not info.get(key):
                    blockers.append(f"{name} uses HealthKit but has no {key}")
    phone = plistlib.loads((root / "AmikaPhone/Info.plist").read_bytes())
    if "ITSAppUsesNonExemptEncryption" not in phone:
        notes.append("AmikaPhone/Info.plist has no ITSAppUsesNonExemptEncryption: each build waits for the export "
                     "compliance answer in App Store Connect")
    return blockers, notes


def main(argv: list[str]) -> int:
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[2]
    blockers, notes = check(root)
    for line in blockers:
        print(f"blocker: {line}")
    for line in notes:
        print(f"note: {line}")
    if not blockers:
        print("TestFlight preflight: nothing found that stops the upload (an upload itself: not measured)")
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
