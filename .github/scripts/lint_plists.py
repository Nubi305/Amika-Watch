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


# Spec 17.1 / D-011: the 4 targets' bundle IDs nest under the iPhone app's, and all share one App Group.
PHONE_ID = "$(AMIKA_BUNDLE_PREFIX).amikawatch"
TARGETS = {  # target -> (bundle ID, Info.plist, entitlements)
    "AmikaPhone": (PHONE_ID, "AmikaPhone/Info.plist", "Config/Entitlements/AmikaPhone.entitlements"),
    "AmikaWatch": (PHONE_ID + ".watchkitapp", "AmikaWatch/Info.plist", "Config/Entitlements/AmikaWatch.entitlements"),
    "AmikaComplication": (PHONE_ID + ".watchkitapp.faces", "AmikaComplication/Info.plist",
                          "Config/Entitlements/AmikaComplication.entitlements"),
    "AmikaWidgets": (PHONE_ID + ".widgets", "AmikaWidgets/Info.plist", "Config/Entitlements/AmikaWidgets.entitlements"),
    "AmikaShare": (PHONE_ID + ".share", "AmikaShare/Info.plist", "Config/Entitlements/AmikaShare.entitlements"),
}
APP_GROUP = "group." + PHONE_ID
HEALTH_READ_KEYS = ["NSHealthShareUsageDescription"]  # spec 16.15: the disclaimer goes in the Health permission prompt


def project_settings(root: Path) -> dict[str, dict]:
    """project.yml targets -> their settings.base (parsed with PyYAML, which the bridge job installs)."""
    import yaml
    project = yaml.safe_load((root / "project.yml").read_text())
    return {name: (t.get("settings") or {}).get("base") or {} for name, t in (project.get("targets") or {}).items()}


def cross_target(root: Path) -> list[str]:
    """Bundle IDs and the App Group agree across project.yml, the 4 Info.plists and the 4 entitlements (spec 17.1)."""
    problems = []
    settings = project_settings(root)
    for target, (bundle_id, info, entitlements) in TARGETS.items():
        base = settings.get(target)
        if base is None:
            problems.append(f"project.yml: target {target} missing")
            continue
        if base.get("PRODUCT_BUNDLE_IDENTIFIER") != bundle_id:
            problems.append(f"project.yml: {target} PRODUCT_BUNDLE_IDENTIFIER is {base.get('PRODUCT_BUNDLE_IDENTIFIER')!r}, "
                            f"expected {bundle_id!r}")
        if base.get("INFOPLIST_FILE") != info:
            problems.append(f"project.yml: {target} INFOPLIST_FILE is {base.get('INFOPLIST_FILE')!r}, expected {info!r}")
        if base.get("CODE_SIGN_ENTITLEMENTS") != entitlements:
            problems.append(f"project.yml: {target} CODE_SIGN_ENTITLEMENTS is {base.get('CODE_SIGN_ENTITLEMENTS')!r}, "
                            f"expected {entitlements!r}")
        plist = plistlib.loads((root / info).read_bytes())
        if plist.get("CFBundleIdentifier") != "$(PRODUCT_BUNDLE_IDENTIFIER)":
            problems.append(f"{info}: CFBundleIdentifier must be $(PRODUCT_BUNDLE_IDENTIFIER), is {plist.get('CFBundleIdentifier')!r}")
        if plist.get("AmikaAppGroup") != APP_GROUP:
            problems.append(f"{info}: AmikaAppGroup is {plist.get('AmikaAppGroup')!r}, expected {APP_GROUP!r}")
        ent = plistlib.loads((root / entitlements).read_bytes())
        groups = ent.get("com.apple.security.application-groups")
        if groups != [APP_GROUP]:
            problems.append(f"{entitlements}: application-groups is {groups!r}, expected [{APP_GROUP!r}]")
    watch = plistlib.loads((root / TARGETS["AmikaWatch"][1]).read_bytes())
    if watch.get("WKCompanionAppBundleIdentifier") != PHONE_ID:
        problems.append(f"AmikaWatch/Info.plist: WKCompanionAppBundleIdentifier is "
                        f"{watch.get('WKCompanionAppBundleIdentifier')!r}, expected {PHONE_ID!r}")
    return problems


def health_disclaimer(root: Path) -> list[str]:
    """Spec 16.15: 'Show disclaimer in Health permission prompt': every Health read string says 'not medical advice'."""
    problems = []
    for path in sorted(root.glob("*/Info.plist")):
        plist = plistlib.loads(path.read_bytes())
        for key in HEALTH_READ_KEYS:
            if key in plist and "not medical advice" not in str(plist[key]).lower():
                problems.append(f"{path.relative_to(root).as_posix()}: {key} must say it is not medical advice (spec 16.15)")
    return problems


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
    for entitlements in sorted((root / "Config/Entitlements").glob("*.entitlements")):
        rel = entitlements.relative_to(root).as_posix()
        problems += [f"{rel}: {key} appears twice (only the last one is used)" for key in duplicate_keys(entitlements.read_bytes())]
    return problems + cross_target(root) + health_disclaimer(root)


if __name__ == "__main__":
    problems = lint(Path(sys.argv[1] if len(sys.argv) > 1 else "."))
    print("\n".join(problems) or "Info.plists and entitlements: permission strings present, no duplicate keys, "
          "bundle IDs and App Group agree, Health disclaimer present")
    sys.exit(1 if problems else 0)
