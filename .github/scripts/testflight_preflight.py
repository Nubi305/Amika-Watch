"""What would stop TestFlight's first real upload, read from the repo before any Mac minute is spent (easy-install
item 5). testflight.yml runs it first in its upload job; it fails there with these lines instead of after an hour's
archive. Read from Apple's App Store requirements as known, not from a real upload (no paid account exists):
  - every app (the iPhone app and the Watch app) needs an app icon from an asset catalog (CFBundleIconName): here,
    <target>/Assets.xcassets/AppIcon.appiconset naming a 1024 x 1024 PNG with no alpha channel that is there, and
    project.yml's ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon for that target (check_ipa.py checks the built app);
  - export compliance: without ITSAppUsesNonExemptEncryption in the iPhone app's Info.plist each build waits in
    App Store Connect for a manual answer (not a failure; reported as a note);
  - each HealthKit, camera, microphone ... entitlement or API needs its purpose string (checked for HealthKit here;
    appstore_check.py checks every protected API the built binaries name);
  - each bundle that uses a required-reason API needs a privacy manifest: here, Config/Privacy/<target>/
    PrivacyInfo.xcprivacy for the four shipped targets, well formed, and project.yml copying it into that target
    (appstore_check.py checks the built bundles' binaries against them). docs/TESTFLIGHT_RULES.md.

  python3 .github/scripts/testflight_preflight.py [repo root]     exit 1 when a blocker is found
"""
import json
import plistlib
import re
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from appstore_check import doctype_notes  # noqa: E402

APPS = {"AmikaPhone": "the iPhone app", "AmikaWatch": "the Watch app"}
SHIPPED = ("AmikaPhone", "AmikaWatch", "AmikaWidgets", "AmikaComplication", "AmikaShare")


def png_size(path: Path) -> tuple[int, int, bool] | None:
    """(width, height, has alpha) from a PNG's header, or None if it is not a PNG."""
    try:
        head = path.read_bytes()[:26]
    except OSError:
        return None
    if len(head) < 26 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        return None
    width, height = struct.unpack(">II", head[16:24])
    return width, height, head[25] in (4, 6)


def png_chunks(path: Path) -> list[str]:
    """The chunk types of a PNG, in order (a walk over the chunks, not a byte search: IDAT data can hold any bytes)."""
    data, pos, kinds = path.read_bytes(), 8, []
    while pos + 8 <= len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kinds.append(data[pos + 4:pos + 8].decode("latin-1"))
        pos += 12 + length
    return kinds


def project_icon_name(root: Path, target: str) -> str | None:
    """ASSETCATALOG_COMPILER_APPICON_NAME in project.yml's block for this target (read as text: no YAML module)."""
    try:
        text = (root / "project.yml").read_text(encoding="utf-8")
    except OSError:
        return None
    block = re.search(rf"^  {target}:\n(.*?)(?=^  \S|\Z)", text, re.M | re.S)
    found = block and re.search(r"^\s+ASSETCATALOG_COMPILER_APPICON_NAME:\s*(\S+)", block.group(1), re.M)
    return found.group(1) if found else None


def icon_problem(root: Path, target: str) -> str | None:
    """Why this app would ship without its icon, or None. PrivateAssets catalogs (git-ignored, D-009) don't count."""
    iconset = root / target / "Assets.xcassets/AppIcon.appiconset"
    try:
        images = json.loads((iconset / "Contents.json").read_text(encoding="utf-8")).get("images", [])
    except (OSError, ValueError):
        return "has no Assets.xcassets/AppIcon.appiconset/Contents.json"
    sources = [i.get("filename") for i in images if i.get("size") == "1024x1024" and i.get("filename")]
    if not sources:
        return "has no 1024x1024 image in its AppIcon set"
    header = png_size(iconset / sources[0])
    if header is None:
        return f"names {sources[0]} in its AppIcon set, which is missing or not a PNG"
    if header[:2] != (1024, 1024):
        return f"has an icon of {header[0]}x{header[1]}, not 1024x1024"
    if header[2]:
        return "has an icon with an alpha channel"
    if "tRNS" in png_chunks(iconset / sources[0]):
        return "has an icon with transparency (tRNS)"
    if project_icon_name(root, target) != "AppIcon":
        return "is not given its icon in project.yml (ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon)"
    return None


def manifest_problem(root: Path, target: str) -> str | None:
    """Why this target would ship without a well-made privacy manifest, or None."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import appstore_check
    relative = f"Config/Privacy/{target}/PrivacyInfo.xcprivacy"
    try:
        raw = (root / relative).read_bytes()
    except OSError:
        return f"has no {relative}"
    declared, bad = appstore_check.manifest_problems(raw, relative)
    if bad:
        return "; ".join(bad)
    if not declared:
        return f"{relative} declares no required-reason API, though AmikaCore and Shared use some in every target"
    try:
        text = (root / "project.yml").read_text(encoding="utf-8")
    except OSError:
        text = ""
    block = re.search(rf"^  {target}:\n(.*?)(?=^  \S|\Z)", text, re.M | re.S)
    if not block or f"- path: {relative}\n        buildPhase: resources" not in block.group(1):
        return f"is not given {relative} in project.yml (a resources source of the target)"
    return None


def check(root: Path) -> tuple[list[str], list[str]]:
    blockers, notes = [], []
    for target, name in APPS.items():
        problem = icon_problem(root, target)
        if problem:
            blockers.append(f"{name} ({target}) {problem}: App Store Connect refuses an app without its icon")
        info = plistlib.loads((root / target / "Info.plist").read_bytes())
        entitlements = (root / f"Config/Entitlements/{target}.entitlements").read_text(encoding="utf-8")
        if "com.apple.developer.healthkit" in entitlements:
            for key in ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"):
                if not info.get(key):
                    blockers.append(f"{name} uses HealthKit but has no {key}")
    for target in SHIPPED:
        problem = manifest_problem(root, target)
        if problem:
            blockers.append(f"{target} {problem}: App Store Connect refuses a required-reason API without its reason")
    phone = plistlib.loads((root / "AmikaPhone/Info.plist").read_bytes())
    if "ITSAppUsesNonExemptEncryption" not in phone:
        notes.append("AmikaPhone/Info.plist has no ITSAppUsesNonExemptEncryption: each build waits for the export "
                     "compliance answer in App Store Connect, which the account holder gives "
                     "(docs/TESTFLIGHT_DAY.md, step 9; D-64800 set it to NO)")
    elif phone["ITSAppUsesNonExemptEncryption"] is not False:
        notes.append("AmikaPhone/Info.plist declares non-exempt encryption: App Store Connect then asks for export "
                     "documents; D-64800 declared Apple's own encryption only (NO)")
    phone["CFBundleIdentifier"] = "$(AMIKA_BUNDLE_PREFIX).amikawatch"  # project.yml's PRODUCT_BUNDLE_IDENTIFIER
    notes += doctype_notes(phone, "AmikaPhone/Info.plist")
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
