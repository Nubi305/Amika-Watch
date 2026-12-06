#!/usr/bin/env python3
"""What App Store Connect refuses or warns on at upload, checked offline on the unsigned .ipa that ipa.yml (and
testflight.yml's rehearsal) builds, so each change is checked before any paid account exists. check_ipa.py already
checks the bundles' layout, the nesting of bundle IDs, WKCompanionAppBundleIdentifier and the icons; this script checks
the rest that can be read from the files. Each rule's source is in docs/TESTFLIGHT_RULES.md.

    python3 .github/scripts/appstore_check.py Amika.ipa          exit 1 when a rule fails; one line per rule

Rules (ids as in docs/TESTFLIGHT_RULES.md):
  sdk          each app's DTSDKName is iphoneos/watchos 26 or later and DTXcode 2600 or later (Xcode 26, from
               2026-04-28), and MinimumOSVersion is iOS 13 or later (from 2026-09-09)
  version      CFBundleShortVersionString and CFBundleVersion: one to three integers, at most 18 characters; every
               extension and the Watch app carry the iPhone app's two numbers
  launch       the iPhone app has a launch screen (UILaunchScreen or UILaunchStoryboardName)
  frameworks   frameworks only at <app>/Frameworks, none inside an extension or another framework, no loose .dylib;
               each framework's Info.plist has its identifier, executable, both version keys and MinimumOSVersion
  slices       every executable is built for the device only: no simulator, x86_64 or i386 slice
  purpose      each app and extension whose code (or its frameworks' code) names a protected API has that API's
               purpose string, not blank, under 4,000 bytes
  manifest     each app, extension and framework whose binary uses a required-reason API has a PrivacyInfo.xcprivacy
               declaring that category with one of Apple's reasons; every manifest present is well formed
  encryption   ITSAppUsesNonExemptEncryption: a note when it is absent (each build then waits for the answer in App
               Store Connect), never a failure
  doctypes     the iPhone app's own file types (UTExportedTypeDeclarations, UTImportedTypeDeclarations) and the
               document types it opens (CFBundleDocumentTypes), against Apple's documented identifier rules: notes
               only, since Apple states no upload refusal for them (testflight_preflight.py reads the same from the
               repo's Info.plist)
  crypto       a note naming any bundle whose executable or framework names BoringSSL or swift-crypto (a text search:
               the iPhone build should use only the system's CryptoKit), never a failure
What it cannot see (signing, entitlements in the provisioning profile, the app record, build numbers already used)
is listed at the end as "not checkable without an account". Standard library only.
"""
from __future__ import annotations

import plistlib
import re
import sys
import zipfile
from pathlib import PurePosixPath

sys.path.insert(0, str(PurePosixPath(__file__).parent))
import macho_scan  # noqa: E402

MIN_SDK = (26, 0)        # Xcode 26 and the iOS 26 / watchOS 26 SDK for every upload since 2026-04-28
MIN_XCODE = 2600
MIN_IOS_TARGET = (13, 0)  # iOS apps uploaded since 2026-09-09
VERSION = re.compile(r"^\d+(\.\d+){0,2}$")

# A protected API as the binary refers to it, and the purpose strings that satisfy it (any one of a tuple).
# "class:X": an Objective-C class the binary imports (the undefined symbol _OBJC_CLASS_$_X: Swift code that uses an
# Objective-C class refers to it this way too); "swift:X": an imported Swift symbol whose mangled name holds X;
# "selector:X": a selector name in the file. Never a plain word search: a string such as "SFSpeechRecognizer" in a
# label is not a use. docs/TESTFLIGHT_RULES.md, "purpose".
PURPOSE = [
    ("class:AVCaptureDevice", ("NSCameraUsageDescription",)),
    ("class:SFSpeechRecognizer", ("NSSpeechRecognitionUsageDescription",)),
    ("class:AVAudioApplication", ("NSMicrophoneUsageDescription",)),
    ("class:AVAudioRecorder", ("NSMicrophoneUsageDescription",)),
    ("selector:requestRecordPermission", ("NSMicrophoneUsageDescription",)),
    ("class:CLLocationManager", ("NSLocationWhenInUseUsageDescription", "NSLocationAlwaysAndWhenInUseUsageDescription")),
    ("class:EKEventStore", ("NSCalendarsFullAccessUsageDescription", "NSCalendarsWriteOnlyAccessUsageDescription",
                            "NSRemindersFullAccessUsageDescription")),
    ("class:HKHealthStore", ("NSHealthShareUsageDescription",)),
    ("class:HKHealthStore", ("NSHealthUpdateUsageDescription",)),
    ("class:LAContext", ("NSFaceIDUsageDescription",)),
    ("class:CNContactStore", ("NSContactsUsageDescription",)),
    ("class:PHPhotoLibrary", ("NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription")),
    ("class:CMMotionActivityManager", ("NSMotionUsageDescription",)),
    ("class:CMPedometer", ("NSMotionUsageDescription",)),
    ("class:CBCentralManager", ("NSBluetoothAlwaysUsageDescription",)),
    ("class:CBPeripheralManager", ("NSBluetoothAlwaysUsageDescription",)),
    ("class:NSNetServiceBrowser", ("NSLocalNetworkUsageDescription",)),
    ("swift:7Network9NWBrowser", ("NSLocalNetworkUsageDescription",)),
    ("class:NFCNDEFReaderSession", ("NFCReaderUsageDescription",)),
    ("class:NFCTagReaderSession", ("NFCReaderUsageDescription",)),
    ("class:INPreferences", ("NSSiriUsageDescription",)),
    ("swift:8AlarmKit", ("NSAlarmKitUsageDescription",)),
]

# Required-reason API categories: the C functions (undefined symbols), the names found as text (selectors, Foundation
# constants, Swift names), and Apple's reasons for that category. docs/TESTFLIGHT_RULES.md, "manifest".
REASONS = {
    "NSPrivacyAccessedAPICategoryFileTimestamp": (
        {"_stat", "_fstat", "_fstatat", "_lstat", "_getattrlist", "_getattrlistbulk", "_fgetattrlist",
         "_getattrlistat"},
        ("NSFileCreationDate", "NSFileModificationDate", "NSURLContentModificationDateKey", "NSURLCreationDateKey",
         "contentModificationDate", "creationDateKey"),
        {"DDA9.1", "C617.1", "3B52.1", "0A2A.1"}),
    "NSPrivacyAccessedAPICategorySystemBootTime": (
        {"_mach_absolute_time"}, ("systemUptime",), {"35F9.1", "8FFB.1", "3D61.1"}),
    "NSPrivacyAccessedAPICategoryDiskSpace": (
        {"_statfs", "_statvfs", "_fstatfs", "_fstatvfs", "_getattrlist", "_fgetattrlist", "_getattrlistat"},
        ("volumeAvailableCapacity", "VolumeAvailableCapacity", "VolumeTotalCapacity", "volumeTotalCapacity",
         "NSFileSystemFreeSize", "NSFileSystemSize"),
        {"85F4.1", "E174.1", "7D9E.1", "B728.1"}),
    "NSPrivacyAccessedAPICategoryActiveKeyboards": (set(), ("activeInputModes",), {"3EC4.1", "54BD.1"}),
    "NSPrivacyAccessedAPICategoryUserDefaults": (set(), ("UserDefaults",), {"CA92.1", "1C8F.1", "C56D.1", "AC6B.1"}),
}
MANIFEST = "PrivacyInfo.xcprivacy"
MANIFEST_KEYS = {"NSPrivacyTracking", "NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes",
                 "NSPrivacyAccessedAPITypes"}

NOT_CHECKABLE = [
    "signing: an App Store distribution certificate and profile for every bundle (the upload job signs in the cloud)",
    "entitlements: whether the paid team's profiles grant each one (docs/TESTFLIGHT_RULES.md, 'Entitlements')",
    "the app record: its bundle ID registered and matching, the agreement signed",
    "build numbers: higher than every build already uploaded for this version (testflight.yml uses the run number)",
    "App Store Connect's own processing: ITMS warnings that arrive by email after upload",
]


class Bundle:
    def __init__(self, path: str, kind: str, info: dict | None, binary: bytes | None):
        self.path, self.kind, self.info, self.binary = path, kind, info, binary


def read(archive: zipfile.ZipFile, name: str) -> bytes | None:
    try:
        return archive.read(name)
    except KeyError:
        return None


def load_bundles(archive: zipfile.ZipFile) -> list[Bundle]:
    """Every .app, .appex and .framework in the .ipa, with its Info.plist and its executable's bytes."""
    roots = set()
    for name in archive.namelist():
        parts = PurePosixPath(name).parts
        for i, part in enumerate(parts):
            if part.endswith((".app", ".appex", ".framework")) and i + 1 < len(parts):
                roots.add("/".join(parts[:i + 1]))
    out = []
    for root in sorted(roots, key=lambda r: (r.count("/"), r)):
        kind = root.rsplit(".", 1)[1]
        raw = read(archive, f"{root}/Info.plist")
        try:
            info = plistlib.loads(raw) if raw else None
        except (plistlib.InvalidFileException, ValueError):
            info = None
        executable = (info or {}).get("CFBundleExecutable")
        binary = read(archive, f"{root}/{executable}") if executable else None
        out.append(Bundle(root, kind, info if isinstance(info, dict) else None, binary))
    return out


def owner(bundles: list[Bundle], framework: Bundle) -> Bundle | None:
    """The app whose Frameworks folder holds this framework."""
    parent = framework.path.rsplit("/Frameworks/", 1)[0]
    return next((b for b in bundles if b.path == parent), None)


def sdk_version(name: str, platform: str) -> tuple[int, int] | None:
    found = re.fullmatch(rf"{platform}(\d+)\.(\d+)(\.\d+)?", name or "")
    return (int(found.group(1)), int(found.group(2))) if found else None


def os_version(text) -> tuple[int, int] | None:
    found = re.fullmatch(r"(\d+)(?:\.(\d+))?(?:\.\d+)?", str(text or ""))
    return (int(found.group(1)), int(found.group(2) or 0)) if found else None


def check_sdk(apps: list[Bundle], problems: list[str]) -> None:
    for app in apps:
        info = app.info or {}
        platform = "watchos" if "WKApplication" in info or "/Watch/" in app.path else "iphoneos"
        sdk = sdk_version(info.get("DTSDKName", ""), platform)
        if sdk is None or sdk < MIN_SDK:
            problems.append(f"sdk: {app.path} was built with SDK {info.get('DTSDKName') or 'unknown'}; "
                            f"uploads need the {platform} {MIN_SDK[0]} SDK or later")
        xcode = str(info.get("DTXcode", ""))
        if not xcode.isdigit() or int(xcode) < MIN_XCODE:
            problems.append(f"sdk: {app.path} was built with Xcode {xcode or 'unknown'} (DTXcode); uploads need "
                            f"Xcode {MIN_XCODE // 100} or later")
        if platform == "iphoneos":
            target = os_version(info.get("MinimumOSVersion"))
            if target is None or target < MIN_IOS_TARGET:
                problems.append(f"sdk: {app.path} targets iOS {info.get('MinimumOSVersion') or 'unknown'}; "
                                f"uploads need iOS {MIN_IOS_TARGET[0]} or later")


def check_versions(phone: Bundle, others: list[Bundle], problems: list[str]) -> None:
    for bundle in [phone] + others:
        for key in ("CFBundleShortVersionString", "CFBundleVersion"):
            value = str((bundle.info or {}).get(key, ""))
            if not VERSION.match(value) or len(value) > 18:
                problems.append(f"version: {bundle.path} {key} is {value or 'missing'!r}: one to three "
                                f"period-separated integers, at most 18 characters")
    for bundle in others:
        for key in ("CFBundleShortVersionString", "CFBundleVersion"):
            mine, theirs = (bundle.info or {}).get(key), (phone.info or {}).get(key)
            if mine != theirs:
                problems.append(f"version: {bundle.path} {key} is {mine!r}, the iPhone app's is {theirs!r}: "
                                f"they must match")


def check_launch(phone: Bundle, problems: list[str]) -> None:
    info = phone.info or {}
    if "UILaunchScreen" not in info and not info.get("UILaunchStoryboardName"):
        problems.append(f"launch: {phone.path} has no launch screen (UILaunchScreen or UILaunchStoryboardName)")


def check_frameworks(names: list[str], bundles: list[Bundle], problems: list[str]) -> None:
    for name in names:
        parts = PurePosixPath(name).parts
        if name.endswith(".dylib") and not any(p.endswith(".framework") for p in parts):
            problems.append(f"frameworks: {name} is a loose .dylib; only frameworks may be embedded")
    for bundle in bundles:
        if bundle.kind != "framework":
            continue
        parent = bundle.path.rsplit("/", 2)
        if len(parent) < 3 or parent[1] != "Frameworks" or not parent[0].endswith(".app"):
            problems.append(f"frameworks: {bundle.path} is not directly in an app's Frameworks folder "
                            f"(none in an extension or another framework)")
        info = bundle.info or {}
        missing = [k for k in ("CFBundleIdentifier", "CFBundleExecutable", "CFBundleShortVersionString",
                               "CFBundleVersion", "MinimumOSVersion") if not info.get(k)]
        if bundle.info is None:
            problems.append(f"frameworks: {bundle.path} has no Info.plist")
        elif missing:
            problems.append(f"frameworks: {bundle.path}/Info.plist lacks {', '.join(missing)}")
        if info.get("CFBundlePackageType", "FMWK") != "FMWK":
            problems.append(f"frameworks: {bundle.path} CFBundlePackageType is {info.get('CFBundlePackageType')!r}")


def check_slices(bundles: list[Bundle], problems: list[str]) -> None:
    for bundle in bundles:
        if bundle.binary is None:
            problems.append(f"slices: {bundle.path} has no executable named by CFBundleExecutable")
            continue
        try:
            found = macho_scan.slices(bundle.binary)
        except (macho_scan.NotMachO, Exception) as error:  # a broken file is a problem, not a crash
            problems.append(f"slices: {bundle.path}'s executable is not a Mach-O file ({error})")
            continue
        for cpu, platform in found:
            if platform in macho_scan.SIMULATORS or cpu in ("x86_64", "i386"):
                problems.append(f"slices: {bundle.path} holds a {cpu} {platform or ''} slice; uploads take device "
                                f"slices only".replace("  ", " "))


def uses(binary: bytes, symbols: set[str], words: tuple[str, ...]) -> list[str]:
    found = sorted(symbols & safe_imports(binary)) if symbols else []
    found += [w for w in words if macho_scan.has_text(binary, w)]
    return found


def refers(binary: bytes, symbols: set[str], token: str) -> bool:
    kind, name = token.split(":", 1)
    if kind == "class":
        return f"_OBJC_CLASS_$_{name}" in symbols
    if kind == "swift":
        return any(name in s for s in symbols)
    return macho_scan.has_text(binary, name)


def safe_imports(binary: bytes) -> set[str]:
    try:
        return macho_scan.imports(binary)
    except Exception:
        return set()


def check_purpose(apps: list[Bundle], bundles: list[Bundle], problems: list[str]) -> None:
    for app in apps:
        binaries = [app.binary or b""]
        if app.kind == "app":
            binaries += [f.binary or b"" for f in bundles if f.kind == "framework" and owner(bundles, f) is app]
        scanned = [(b, safe_imports(b)) for b in binaries]
        info = app.info or {}
        for token, keys in PURPOSE:
            if not any(refers(b, symbols, token) for b, symbols in scanned):
                continue
            good = [k for k in keys if isinstance(info.get(k), str) and info[k].strip()
                    and len(info[k].encode()) < 4000]
            if not good:
                problems.append(f"purpose: {app.path} uses {token.split(':', 1)[1].lstrip('0123456789')} but has no "
                                f"{' or '.join(keys)} (not blank, under 4,000 bytes)")


def manifest_problems(raw: bytes | None, where: str) -> tuple[dict, list[str]]:
    """(category -> reasons declared, problems) for one PrivacyInfo.xcprivacy."""
    if raw is None:
        return {}, []
    try:
        data = plistlib.loads(raw)
    except (plistlib.InvalidFileException, ValueError):
        return {}, [f"manifest: {where} is not a property list"]
    if not isinstance(data, dict):
        return {}, [f"manifest: {where} is not a dictionary"]
    problems = [f"manifest: {where} has an unknown key {k}" for k in sorted(set(data) - MANIFEST_KEYS)]
    if "NSPrivacyTracking" in data and not isinstance(data["NSPrivacyTracking"], bool):
        problems.append(f"manifest: {where} NSPrivacyTracking is not a boolean")
    if data.get("NSPrivacyTracking") is True and not data.get("NSPrivacyTrackingDomains"):
        problems.append(f"manifest: {where} says it tracks but lists no NSPrivacyTrackingDomains")
    for key in ("NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes", "NSPrivacyAccessedAPITypes"):
        if key in data and not isinstance(data[key], list):
            problems.append(f"manifest: {where} {key} is not an array")
    declared: dict[str, set[str]] = {}
    for entry in data.get("NSPrivacyAccessedAPITypes") or []:
        if not isinstance(entry, dict):
            problems.append(f"manifest: {where} has an NSPrivacyAccessedAPITypes entry that is not a dictionary")
            continue
        category, reasons = entry.get("NSPrivacyAccessedAPIType"), entry.get("NSPrivacyAccessedAPITypeReasons")
        if category not in REASONS:
            problems.append(f"manifest: {where} names an unknown category {category!r}")
            continue
        if not isinstance(reasons, list) or not reasons:
            problems.append(f"manifest: {where} gives {category} no reasons")
            continue
        wrong = [r for r in reasons if r not in REASONS[category][2]]
        if wrong:
            problems.append(f"manifest: {where} gives {category} reasons Apple doesn't list: {', '.join(map(str, wrong))}")
        declared.setdefault(category, set()).update(r for r in reasons if r in REASONS[category][2])
    return declared, problems


def check_manifests(archive: zipfile.ZipFile, bundles: list[Bundle], problems: list[str],
                    seen: list[str]) -> None:
    for bundle in bundles:
        where = f"{bundle.path}/{MANIFEST}"
        declared, bad = manifest_problems(read(archive, where), where)
        problems += bad
        for category, (symbols, words, _) in REASONS.items():
            found = uses(bundle.binary or b"", symbols, words)
            if not found:
                continue
            seen.append(f"{bundle.path}: {category.removeprefix('NSPrivacyAccessedAPICategory')} "
                        f"({', '.join(found[:3])})")
            if category not in declared:
                problems.append(f"manifest: {bundle.path} uses {', '.join(found[:3])} "
                                f"({category}) but {where} {'does not declare it' if read(archive, where) else 'is missing'}")


UTI_CHARACTERS = re.compile(r"[A-Za-z0-9.-]+")
RESERVED_UTI = ("public.", "dyn.", "com.apple.")
SYSTEM_UTI = ("public.", "com.apple.")
DOCUMENT_ROLES = {"Editor", "Viewer", "Shell", "None", "QLGenerator"}
CRYPTO_WORDS = ("BoringSSL", "boringssl", "swift-crypto")


def doctype_notes(info: dict, where: str) -> list[str]:
    """Apple's documented rules for an app's own UTIs and document types (docs/TESTFLIGHT_RULES.md, File types).
    Each line starts with "doctypes:"; none is an upload refusal Apple states."""
    notes = []
    declared = set()
    bundle_id = str(info.get("CFBundleIdentifier") or "")
    prefix = bundle_id.rsplit(".", 1)[0] if "." in bundle_id else bundle_id
    for key in ("UTExportedTypeDeclarations", "UTImportedTypeDeclarations"):
        exported = key == "UTExportedTypeDeclarations"
        for entry in info.get(key) or []:
            uti = str((entry or {}).get("UTTypeIdentifier") or "")
            declared.add(uti)
            kind = "exported" if exported else "imported"
            if not UTI_CHARACTERS.fullmatch(uti):
                notes.append(f"doctypes: {where} {kind} type {uti!r} uses characters outside A-Z, a-z, 0-9, '-' and "
                             f"'.' (Apple's documented set)")
            if exported and uti.startswith(RESERVED_UTI):
                notes.append(f"doctypes: {where} exports {uti}: Apple says not to use public, dyn or com.apple as "
                             f"the prefix")
            conforms = (entry or {}).get("UTTypeConformsTo") or []
            if exported and not {"public.data", "com.apple.package"} & set(conforms):
                notes.append(f"doctypes: {where} exports {uti} conforming to {conforms or 'nothing'}: Apple's "
                             f"documentation says an exported type conforms to public.data or com.apple.package")
            tags = ((entry or {}).get("UTTypeTagSpecification") or {}).get("public.filename-extension") or []
            if exported and not tags:
                notes.append(f"doctypes: {where} exports {uti} with no filename extension: Files can't tell its files")
            if exported and prefix and not (uti == bundle_id or uti.startswith(prefix + ".")):
                notes.append(f"doctypes: {where} exports {uti}, not under the app's bundle ID ({bundle_id}): Apple "
                             f"asks only for a unique reverse-DNS identifier; whether it must match the bundle ID "
                             f"or a domain the team owns: not stated")
            elif exported and UTI_CHARACTERS.fullmatch(uti) and not uti.startswith(RESERVED_UTI):
                notes.append(f"doctypes: {where} exports {uti} (.{', .'.join(tags) or '?'}): Apple's documented "
                             f"identifier rules pass")
    for entry in info.get("CFBundleDocumentTypes") or []:
        name = (entry or {}).get("CFBundleTypeName") or "?"
        if not (entry or {}).get("CFBundleTypeName"):
            notes.append(f"doctypes: {where} has a document type with no CFBundleTypeName")
        role = (entry or {}).get("CFBundleTypeRole")
        if role is not None and role not in DOCUMENT_ROLES:
            notes.append(f"doctypes: {where} document type {name!r} has the role {role!r}, not one of Apple's")
        types = (entry or {}).get("LSItemContentTypes") or []
        if not types:
            notes.append(f"doctypes: {where} document type {name!r} names no LSItemContentTypes")
        for uti in types:
            if uti not in declared and not str(uti).startswith(SYSTEM_UTI):
                notes.append(f"doctypes: {where} document type {name!r} opens {uti}, which the app neither exports "
                             f"nor imports: iOS may not know its files")
    return notes


def crypto_note(bundles: list[Bundle]) -> str:
    found = [b.path for b in bundles if any(w.lower() in b.path.lower() for w in CRYPTO_WORDS)
             or any(macho_scan.has_text(b.binary or b"", w) for w in CRYPTO_WORDS)]
    if found:
        return f"crypto: BoringSSL or swift-crypto named in {', '.join(found)} (a text search)"
    return (f"crypto: no bundle names BoringSSL or swift-crypto (a text search of {len(bundles)} bundles' executables "
            f"and names)")


def check(path: str) -> tuple[list[str], list[str], list[str]]:
    """(problems, notes, required-reason APIs seen) for one .ipa."""
    problems, notes, seen = [], [], []
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        bundles = load_bundles(archive)
        phones = [b for b in bundles if b.kind == "app" and re.fullmatch(r"Payload/[^/]+\.app", b.path)]
        if len(phones) != 1:
            return [f"layout: {len(phones)} apps at Payload/*.app, expected 1"], notes, seen
        phone = phones[0]
        apps = [b for b in bundles if b.kind in ("app", "appex")]
        check_sdk([b for b in bundles if b.kind == "app"], problems)
        check_versions(phone, [b for b in apps if b is not phone], problems)
        check_launch(phone, problems)
        check_frameworks(names, bundles, problems)
        check_slices(bundles, problems)
        check_purpose(apps, bundles, problems)
        check_manifests(archive, bundles, problems, seen)
        if "ITSAppUsesNonExemptEncryption" not in (phone.info or {}):
            notes.append("encryption: no ITSAppUsesNonExemptEncryption in the iPhone app: each build shows "
                         "'Missing Compliance' until the account holder answers in App Store Connect")
        notes += doctype_notes(phone.info or {}, phone.path + "/Info.plist")
        notes.append(crypto_note(bundles))
    return problems, notes, seen


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.split("\n\n")[1])
        return 2
    problems, notes, seen = check(argv[1])
    for line in problems:
        print(f"problem: {line}")
    for line in seen:
        print(f"required-reason API: {line}")
    for line in notes:
        print(f"note: {line}")
    for line in NOT_CHECKABLE:
        print(f"not checkable without an account: {line}")
    if not problems:
        print("App Store upload rules: all offline checks passed (sdk, version, launch, frameworks, slices, purpose, "
              "manifest); an upload itself: not measured")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
