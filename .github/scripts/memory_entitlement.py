#!/usr/bin/env python3
"""After the TestFlight archive is signed: did the iPhone app's signature keep `increased-memory-limit`?

Her mind asks iOS for more memory (Config/Entitlements/AmikaPhone.entitlements). A key that the provisioning profile
doesn't allow is dropped at signing, so the archive is the place to look. App Store Connect's API has no capability
type for it (Apple's CapabilityType list, read 2026-12-21), so CI can't turn it on for the App ID. Automatic signing
may add it; if not, the account holder ticks Increased Memory Limit on the App ID (docs/TESTFLIGHT_DAY.md step 3).
Missing, this prints those clicks and exits 0: the build still ships, and the app's memory check warns before the
bigger mind loads (mind-up). With --strict it exits 1.

    codesign -d --entitlements :- Amika.app > ent.plist
    python3 .github/scripts/memory_entitlement.py ent.plist [--strict]
"""
from __future__ import annotations

import plistlib
import sys
from pathlib import Path

KEY = "com.apple.developer.kernel.increased-memory-limit"
CLICKS = ("developer.apple.com > Account > Certificates, IDs & Profiles > Identifiers > <prefix>.amikawatch > "
          "Capabilities: tick Increased Memory Limit > Save, then run the workflow again "
          "(docs/TESTFLIGHT_DAY.md step 3)")


def entitlements(data: bytes) -> dict:
    """codesign's XML (it may print a header line or nothing before the plist); {} when there is none."""
    start = data.find(b"<?xml")
    if start < 0:
        start = data.find(b"<plist")
    if start < 0:
        return {}
    try:
        value = plistlib.loads(data[start:])
    except Exception:
        return {}
    return value if isinstance(value, dict) else {}


def verdict(data: bytes) -> tuple[bool, str]:
    if entitlements(data).get(KEY) is True:
        return True, f"memory entitlement: {KEY} is in the signed iPhone app"
    return False, (f"memory entitlement: {KEY} is NOT in the signed iPhone app; her bigger mind may not load. "
                   f"The account holder: {CLICKS}")


def main(argv: list[str]) -> int:
    args = [a for a in argv if not a.startswith("--")]
    if len(args) != 1:
        print(__doc__)
        return 2
    try:
        data = Path(args[0]).read_bytes()
    except OSError as e:  # never the reason an upload stops: say so and go on
        print(f"memory entitlement: not checked, the signed app's entitlements weren't read ({e.strerror})")
        return 0 if "--strict" not in argv else 1
    ok, line = verdict(data)
    print(line)
    return 0 if ok or "--strict" not in argv else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
