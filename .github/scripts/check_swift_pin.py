#!/usr/bin/env python3
"""The swift-crypto pin builds on every Swift these containers have (review round 15-1).

AmikaCore's AmikaSeal target uses swift-crypto on Linux only, but the dependency is the package's: a version this
Swift cannot compile stops every AmikaCore test, not only AmikaSeal's. swift-crypto 5.x uses `@nonexhaustive`, which
Swift 6.2.0 does not know ("unknown attribute 'nonexhaustive'", the reviewer's container); 6.2.4 builds it. So the
pin must be a version whose sources do not use it (4.5.2 is the newest). Prints the Swift version, the pin, and fails
with words when the pinned sources use it. Needs the checkout (`swift package resolve`, or any build, makes it).
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / "AmikaCore"
SWIFT = "/opt/swift/usr/bin/swift"


def pin(resolved: dict) -> tuple[str, str] | None:
    """swift-crypto's (version, revision) in Package.resolved, or None."""
    for p in resolved.get("pins", []):
        if p.get("identity") == "swift-crypto":
            state = p.get("state", {})
            return state.get("version", "?"), state.get("revision", "")
    return None


def problem(version: str, swift: str, uses_nonexhaustive: bool) -> str | None:
    if not uses_nonexhaustive:
        return None
    return (f"swift-crypto {version} uses @nonexhaustive, which Swift 6.2.0 cannot compile (this is {swift}; "
            "review round 15-1): pin a version without it in AmikaCore/Package.swift, 4.5.2 or older.")


def main() -> int:
    try:
        swift = subprocess.run([SWIFT, "--version"], capture_output=True, text=True).stdout.splitlines()[0]
    except (OSError, IndexError):
        swift = "Swift: not found"
    print(swift)
    found = pin(json.loads((CORE / "Package.resolved").read_text()))
    if found is None:
        print("swift-crypto: not pinned")
        return 0
    version, revision = found
    checkout = CORE / ".build" / "checkouts" / "swift-crypto"
    if not checkout.is_dir():
        print(f"swift-crypto {version}: not checked (no checkout; run swift package resolve in AmikaCore)")
        return 0
    hits = subprocess.run(["git", "-C", str(checkout), "grep", "-l", "@nonexhaustive", revision, "--", "Sources"],
                          capture_output=True, text=True)
    if hits.returncode not in (0, 1):
        print(f"swift-crypto {version}: not checked ({hits.stderr.strip() or 'git grep failed'})")
        return 0
    words = problem(version, swift, hits.returncode == 0)
    if words:
        print(words)
        return 1
    print(f"swift-crypto {version}: no @nonexhaustive (the attribute Swift 6.2.0 lacks)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
