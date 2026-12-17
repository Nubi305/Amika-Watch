#!/usr/bin/env python3
"""App Store pre-check (ship-27): what App Review or App Store Connect would refuse in a built Amika, read from the
files, offline, before anything is signed or uploaded. Read-only; standard library only.

    python3 tools/store_check.py Amika-unsigned.ipa [--repo .]
    python3 tools/store_check.py build/Amika.xcarchive/Products/Applications/Amika.app [--repo .]

Exit 1 when any ERROR line is printed, else 0. --known FILE (the workflows pass tools/store_check_known.txt) lists
findings already reviewed and waiting on a decision: each prints as "KNOWN <rule>: ... (why)" and fails nothing; a
known line that no longer matches any finding is a NOTE, so the list cannot go stale unseen. A known line with a fourth
field "pending <repo path>" names the file, on a branch not merged yet, that will use what the finding says is unused:
while that file is not in --repo the finding prints as "WARNING <rule>: ... (why; <path> will use it)"; once it is,
the finding is an ERROR again, so the first build after the merge must pass clean. One line per finding: "ERROR <rule>: ..." or "NOTE <rule>: ...", then
a summary line. The idea list is from an App Store review checklist (furkancingoz/app-store-review-skill, MIT; ideas
only, no code, R-017); appstore_check.py and check_ipa.py already hold this project's upload rules, and the rules they
cover are called from there, not written twice.

Rules:
  manifest      every app and extension bundle has a PrivacyInfo.xcprivacy, well formed, and it declares each
                required-reason API category its binary uses (UserDefaults, file timestamps, disk space, system boot
                time, active keyboards: appstore_check.check_manifests)
  purpose       every permission API the code uses has its usage-description string (appstore_check.check_purpose),
                and no usage-description string is left that nothing in that bundle uses (USES below; a string whose
                use this script cannot see is a NOTE, never an ERROR)
  entitlements  every entitlement a bundle is signed with is used by its code (ENTITLEMENT_USES); an unsigned build
                embeds none, so they are read from the repo's project.yml CODE_SIGN_ENTITLEMENTS (--repo), or from a
                signed bundle's archived-expanded-entitlements.xcent
  files         no repo-only file ships in a bundle: agent and project notes (CLAUDE.md, AGENTS.md, memory/, docs/),
                secrets (.env, keys, provisioning profiles other than embedded.mobileprovision), private art
                (PrivateAssets, D-009), sources and scripts, test fixtures, Markdown other than SHIPPED_MARKDOWN
  encryption    the iPhone app's Info.plist sets ITSAppUsesNonExemptEncryption (export compliance). D-1610 leaves the
                key unset until the account holder answers; --export-answer-pending (ipa.yml, testflight.yml, until
                then) makes its absence a NOTE
  ids           the Watch app's and every extension's bundle ID nest under the iPhone app's, the Watch app names the
                iPhone app as its companion, every bundle carries the iPhone app's two version numbers
                (appstore_check.check_versions), and every bundle's AmikaAppGroup and application-groups entitlement
                name the one App Group, group.<iPhone app's bundle ID>
  sdks          no third-party analytics or crash-reporting SDK in any bundle (D-188: diagnostics stay on the iPhone)
"""
from __future__ import annotations

import argparse
import io
import os
import plistlib
import re
import sys
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / ".github" / "scripts"))
import appstore_check as ac  # noqa: E402
import macho_scan  # noqa: E402

MANIFEST = "PrivacyInfo.xcprivacy"

# A usage-description key and what in a binary shows it is used (appstore_check's token forms: "class:X" an imported
# Objective-C class, "swift:X" an imported Swift symbol holding X, "selector:X" a selector or name in the file). Keys
# not listed here (NSLocalNetworkUsageDescription: any local connection asks, whatever the API) are never "unused".
USES: dict[str, tuple[str, ...]] = {
    "NSCameraUsageDescription": ("class:AVCaptureDevice", "class:AVCaptureSession", "swift:DataScannerViewController",
                                 "class:VNDocumentCameraViewController", "class:UIImagePickerController"),
    "NSMicrophoneUsageDescription": ("class:AVAudioApplication", "class:AVAudioRecorder",
                                     "selector:requestRecordPermission", "selector:inputNode",
                                     "swift:SpeechAnalyzer"),
    "NSSpeechRecognitionUsageDescription": ("class:SFSpeechRecognizer", "swift:SpeechAnalyzer",
                                            "swift:SpeechTranscriber"),
    "NSHealthShareUsageDescription": ("class:HKHealthStore",),
    "NSHealthUpdateUsageDescription": ("class:HKHealthStore",),
    "NSCalendarsFullAccessUsageDescription": ("class:EKEventStore",),
    "NSCalendarsWriteOnlyAccessUsageDescription": ("class:EKEventStore",),
    "NSRemindersFullAccessUsageDescription": ("class:EKEventStore",),
    "NSLocationWhenInUseUsageDescription": ("class:CLLocationManager", "swift:CLLocationUpdate",
                                            "swift:CLServiceSession"),
    "NSLocationAlwaysAndWhenInUseUsageDescription": ("class:CLLocationManager", "swift:CLLocationUpdate",
                                                     "swift:CLServiceSession"),
    "NSFaceIDUsageDescription": ("class:LAContext",),
    "NSContactsUsageDescription": ("class:CNContactStore",),
    "NSPhotoLibraryUsageDescription": ("class:PHPhotoLibrary", "class:PHPickerViewController"),
    "NSPhotoLibraryAddUsageDescription": ("class:PHPhotoLibrary", "selector:UIImageWriteToSavedPhotosAlbum"),
    "NSMotionUsageDescription": ("class:CMMotionActivityManager", "class:CMPedometer"),
    "NSBluetoothAlwaysUsageDescription": ("class:CBCentralManager", "class:CBPeripheralManager"),
    "NFCReaderUsageDescription": ("class:NFCNDEFReaderSession", "class:NFCTagReaderSession"),
    "NSSiriUsageDescription": ("class:INPreferences",),
    "NSAlarmKitUsageDescription": ("swift:8AlarmKit",),
}
USAGE_KEY = re.compile(r"^(NS\w+UsageDescription|NFCReaderUsageDescription)$")

# An entitlement and what in the bundle's binary shows it is used. None: the entitlement has no API (it is a
# capability the system reads), so it is reported as a NOTE with the reason, never an ERROR.
ENTITLEMENT_USES: dict[str, tuple[str, ...] | str] = {
    "com.apple.security.application-groups": ("selector:containerURLForSecurityApplicationGroupIdentifier",
                                              "selector:initWithSuiteName", "selector:AmikaAppGroup"),
    "com.apple.developer.healthkit": ("class:HKHealthStore",),
    "com.apple.developer.healthkit.access": "goes with com.apple.developer.healthkit (an empty list: no clinical "
                                            "records)",
    "com.apple.developer.healthkit.background-delivery": ("selector:enableBackgroundDeliveryForType",
                                                          "swift:enableBackgroundDelivery"),
    "com.apple.developer.kernel.increased-memory-limit": "no API: the system raises the app's memory limit (her "
                                                         "on-device model)",
    "aps-environment": ("selector:registerForRemoteNotifications",),
    "com.apple.developer.siri": ("class:INPreferences", "swift:AppIntent"),
    "com.apple.developer.icloud-container-identifiers": ("class:CKContainer", "selector:URLForUbiquityContainer"),
    "com.apple.developer.associated-domains": "no API: the system reads the domains",
    "keychain-access-groups": ("swift:SecItem", "selector:SecItemAdd", "selector:SecItemCopyMatching"),
}
# Present in every signed build, put there by signing, never by the project.
SIGNING_ENTITLEMENTS = {"application-identifier", "com.apple.developer.team-identifier", "get-task-allow",
                        "beta-reports-active"}

# Markdown that ships on purpose: (pattern on the path inside the .app, why).
SHIPPED_MARKDOWN = [
    (re.compile(r"(^|/)THIRD_PARTY_NOTICES\.md$"), "Settings > About > Licenses (project.yml)"),
    (re.compile(r"(^|/)persona/[^/]+\.md$"), "her persona folder as amika-brain reads it, with its MIT notice "
                                              "(project.yml)"),
]
# Repo-only names: (pattern on a path inside a bundle, what it is).
REPO_ONLY = [
    (re.compile(r"(^|/)(CLAUDE|AGENTS|GEMINI|STATE|INDEX|rules)\.md$"), "an agent or project note"),
    (re.compile(r"(^|/)(memory|docs|briefs|\.context-librarian|\.github|\.git|\.claude)(/|$)"),
     "a repo-only folder"),
    (re.compile(r"(^|/)\.env(\.[^/]*)?$"), "an environment file (secrets)"),
    (re.compile(r"\.(p8|p12|pem|key|cer|mobileprovision|xcconfig)$", re.I), "a key, certificate, profile or config"),
    (re.compile(r"(^|/)PrivateAssets[^/]*(/|$)"), "private art (D-009)"),
    (re.compile(r"\.(swift|py|pyc|sh|m|h|c|cpp|ps1|rb|js|ts|yml|yaml)$"), "a source file or script"),
    (re.compile(r"(^|/)(__pycache__|Tests?|Fixtures?|fixtures|testdata|TestData)(/|$)"), "a test folder"),
    (re.compile(r"(^|/)[^/]*(_fixture|\.fixture|_test_data)[^/]*$", re.I), "a test fixture"),
    (re.compile(r"(^|/)\.DS_Store$"), "a Finder file"),
]
# Third-party analytics or crash SDKs: (name in a framework's path, or text/class in a binary, which SDK).
SDKS = [
    (("Firebase", "FIRApp", "FirebaseAnalytics", "FirebaseCrashlytics", "Crashlytics"), "Firebase / Crashlytics"),
    (("SentrySDK", "Sentry.framework", "io.sentry"), "Sentry"),
    (("Bugsnag",), "Bugsnag"),
    (("MSACAppCenter", "AppCenterCrashes", "AppCenterAnalytics"), "App Center"),
    (("Mixpanel",), "Mixpanel"),
    (("AmplitudeSwift", "Amplitude.framework", "com.amplitude"), "Amplitude"),
    (("SEGAnalytics", "Segment.framework", "com.segment"), "Segment"),
    (("Flurry",), "Flurry"),
    (("Instabug",), "Instabug"),
    (("DatadogCore", "DatadogRUM", "DatadogCrashReporting"), "Datadog"),
    (("NewRelicAgent", "NewRelic.framework"), "New Relic"),
    (("AppsFlyerLib",), "AppsFlyer"),
    (("Adjust.framework", "ADJConfig"), "Adjust"),
    (("BranchSDK", "Branch.framework"), "Branch"),
    (("OneSignal",), "OneSignal"),
    (("PostHog",), "PostHog"),
    (("RollbarNotifier", "Rollbar.framework"), "Rollbar"),
    (("Embrace.framework", "EmbraceIO"), "Embrace"),
    (("PLCrashReporter", "KSCrash"), "a crash-reporter library"),
    (("FBSDKCoreKit", "FBSDKAppEvents"), "Facebook SDK"),
    (("GoogleAppMeasurement", "GADMobileAds"), "Google measurement / ads"),
]


class Findings:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.notes: list[str] = []
        self.known: list[str] = []
        self.warnings: list[str] = []

    def apply_known(self, entries: list[tuple[str, str, str, str]], repo: Path | None = None) -> None:
        """Each ERROR a known entry (rule, fragment, why, pending path or "") matches becomes KNOWN, or a WARNING while
        its pending file is not in the repo; with the pending file in the repo it stays an ERROR. Entries that match
        nothing are noted."""
        used = set()
        kept = []
        for line in self.errors:
            hit = next((i for i, (rule, fragment, _, _) in enumerate(entries)
                        if line.startswith(f"ERROR {rule}: ") and fragment in line), None)
            if hit is None:
                kept.append(line)
                continue
            used.add(hit)
            _, _, why, pending = entries[hit]
            body = line.removeprefix("ERROR ")
            if not pending:
                self.known.append(f"KNOWN {body} ({why})")
            elif repo is not None and (repo / pending).is_file():
                kept.append(f"{line} ({pending} is merged and this is still so: fix it, or the build is older than "
                            f"the merge)")
            else:
                self.warnings.append(f"WARNING {body} ({why}; {pending} will use it, not merged yet)")
        self.errors = kept
        for i, (rule, fragment, _, _) in enumerate(entries):
            if i not in used:
                self.note("known", f"the known {rule} finding '{fragment}' no longer occurs: remove it from the list")

    def error(self, rule: str, text: str) -> None:
        self.errors.append(f"ERROR {rule}: {text}")

    def note(self, rule: str, text: str) -> None:
        self.notes.append(f"NOTE {rule}: {text}")


# --- input ---------------------------------------------------------------------------------------------------------

def open_input(path: str) -> zipfile.ZipFile:
    """An .ipa as is; an .app folder as an in-memory .ipa with Payload/<name>.app (no file is written)."""
    p = Path(path)
    if p.is_dir():
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w", zipfile.ZIP_STORED) as out:
            for file in sorted(p.rglob("*")):
                if file.is_file() and not file.is_symlink():
                    out.write(file, f"Payload/{p.name}/{file.relative_to(p).as_posix()}")
        buffer.seek(0)
        return zipfile.ZipFile(buffer)
    return zipfile.ZipFile(path)


def scanned(bundle: ac.Bundle, bundles: list[ac.Bundle]) -> list[tuple[bytes, set[str]]]:
    """The bundle's executable and, for an app, its own frameworks' executables, with their imported symbols."""
    binaries = [bundle.binary or b""]
    if bundle.kind == "app":
        binaries += [f.binary or b"" for f in bundles if f.kind == "framework" and ac.owner(bundles, f) is bundle]
    return [(b, ac.safe_imports(b)) for b in binaries]


def any_use(scan: list[tuple[bytes, set[str]]], tokens: tuple[str, ...]) -> str | None:
    for token in tokens:
        if any(ac.refers(b, symbols, token) for b, symbols in scan):
            return token.split(":", 1)[1]
    return None


# --- the repo: project.yml's targets (no YAML library: the few keys this needs, by indentation) ------------------

def project_targets(repo: Path) -> dict[str, dict[str, str]]:
    """target name -> {type, platform, PRODUCT_NAME, PRODUCT_BUNDLE_IDENTIFIER, CODE_SIGN_ENTITLEMENTS}."""
    path = repo / "project.yml"
    if not path.is_file():
        return {}
    targets: dict[str, dict[str, str]] = {}
    current = None
    inside = False
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.split(" #", 1)[0].rstrip()
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        indent = len(line) - len(line.lstrip())
        if indent == 0:
            inside = line == "targets:"
            current = None
            continue
        if not inside:
            continue
        if indent == 2 and line.endswith(":"):
            current = line.strip()[:-1]
            targets[current] = {}
            continue
        match = re.match(r"^\s+(type|platform|PRODUCT_NAME|PRODUCT_BUNDLE_IDENTIFIER|CODE_SIGN_ENTITLEMENTS):\s*(.+)$",
                         line)
        if current and match:
            targets[current].setdefault(match.group(1), match.group(2).strip().strip("\"'"))
    return targets


def target_for(bundle: ac.Bundle, phone: ac.Bundle, targets: dict[str, dict[str, str]]) -> str | None:
    """Which project.yml target built this bundle: the iPhone app, the Watch app, or an extension by product name."""
    def product(name: str) -> str:
        return targets[name].get("PRODUCT_NAME", name)
    stem = PurePosixPath(bundle.path).stem
    if bundle is phone:
        kind, platform = "application", "iOS"
    elif bundle.kind == "app":
        kind, platform = "application", "watchOS"
    else:
        kind, platform = "app-extension", None
    found = [t for t, v in targets.items() if v.get("type") == kind and (platform is None or v.get("platform") ==
                                                                         platform) and product(t) == stem]
    return found[0] if len(found) == 1 else None


def resolve(template: str, values: dict[str, str]) -> str:
    return re.sub(r"\$\((\w+)\)", lambda m: values.get(m.group(1), m.group(0)), template)


def variables(template: str, actual: str) -> dict[str, str]:
    """The build variables a template such as $(AMIKA_BUNDLE_PREFIX).amikawatch had, given what it built."""
    names = re.findall(r"\$\((\w+)\)", template)
    pieces = re.split(r"\$\(\w+\)", template)
    regex = re.escape(pieces[0])
    for name, piece in zip(names, pieces[1:]):
        regex += f"(?P<{name}>.+?)" + re.escape(piece)
    match = re.fullmatch(regex, actual) if names else None
    return match.groupdict() if match else {}


def repo_entitlements(repo: Path, target: str | None, targets: dict, values: dict[str, str]) -> dict | None:
    if not target:
        return None
    rel = targets.get(target, {}).get("CODE_SIGN_ENTITLEMENTS")
    if not rel or not (repo / rel).is_file():
        return {}
    try:
        data = plistlib.loads((repo / rel).read_bytes())
    except (plistlib.InvalidFileException, ValueError):
        return None
    text = plistlib.dumps(data).decode()
    return plistlib.loads(resolve(text, values).encode())


# --- rules ---------------------------------------------------------------------------------------------------------

def check_manifests(archive: zipfile.ZipFile, bundles: list[ac.Bundle], out: Findings) -> list[str]:
    names = set(archive.namelist())
    for bundle in bundles:
        if bundle.kind in ("app", "appex") and f"{bundle.path}/{MANIFEST}" not in names:
            out.error("manifest", f"{bundle.path} has no {MANIFEST} (every app and extension carries its own)")
    problems: list[str] = []
    seen: list[str] = []
    ac.check_manifests(archive, bundles, problems, seen)
    for line in problems:
        out.error("manifest", line.removeprefix("manifest: "))
    return seen


def check_purpose(apps: list[ac.Bundle], bundles: list[ac.Bundle], out: Findings) -> None:
    problems: list[str] = []
    ac.check_purpose(apps, bundles, problems)
    for line in problems:
        out.error("purpose", line.removeprefix("purpose: "))
    for app in apps:
        info = app.info or {}
        scan = scanned(app, bundles)
        for key in sorted(k for k in info if USAGE_KEY.match(k)):
            tokens = USES.get(key)
            if tokens is None:
                out.note("purpose", f"{app.path} has {key}; whether its code uses it is not checkable from the binary")
            elif not any_use(scan, tokens):
                out.error("purpose", f"{app.path} has {key} but nothing in it uses "
                                     f"{' / '.join(t.split(':', 1)[1].lstrip('0123456789') for t in tokens)}: "
                                     f"remove the string, or the API it was for")


def entitlements_of(archive: zipfile.ZipFile, bundle: ac.Bundle, repo: Path | None, phone: ac.Bundle,
                    targets: dict, values: dict[str, str]) -> tuple[dict | None, str]:
    raw = ac.read(archive, f"{bundle.path}/archived-expanded-entitlements.xcent")
    if raw:
        try:
            return plistlib.loads(raw), "archived-expanded-entitlements.xcent"
        except (plistlib.InvalidFileException, ValueError):
            pass
    if repo is None:
        return None, "no --repo"
    target = target_for(bundle, phone, targets)
    rel = targets.get(target or "", {}).get("CODE_SIGN_ENTITLEMENTS", "none")
    return repo_entitlements(repo, target, targets, values), f"project.yml target {target} ({rel})"


def check_entitlements(archive, bundles, apps, phone, repo, targets, values, out: Findings) -> dict[str, dict]:
    found: dict[str, dict] = {}
    for app in apps:
        ents, source = entitlements_of(archive, app, repo, phone, targets, values)
        if ents is None:
            out.note("entitlements", f"{app.path}: entitlements not read ({source})")
            continue
        found[app.path] = ents
        scan = scanned(app, bundles)
        for key in sorted(ents):
            if key in SIGNING_ENTITLEMENTS:
                continue
            rule = ENTITLEMENT_USES.get(key)
            if rule is None:
                out.note("entitlements", f"{app.path} has {key} ({source}); its use is not checkable from the binary")
            elif isinstance(rule, str):
                out.note("entitlements", f"{app.path} has {key}: {rule}")
            elif not any_use(scan, rule):
                out.error("entitlements", f"{app.path} has {key} ({source}) but nothing in it uses "
                                          f"{' / '.join(t.split(':', 1)[1] for t in rule)}: remove it")
    return found


def check_files(archive: zipfile.ZipFile, apps: list[ac.Bundle], out: Findings) -> None:
    roots = sorted((a.path for a in apps), key=len, reverse=True)
    for name in archive.namelist():
        if name.endswith("/"):
            continue
        root = next((r for r in roots if name.startswith(r + "/")), None)
        inside = name[len(root) + 1:] if root else name
        if inside == "embedded.mobileprovision" or "/_CodeSignature/" in f"/{inside}":
            continue
        if inside.lower().endswith(".md"):
            if not any(p.search(inside) for p, _ in SHIPPED_MARKDOWN):
                out.error("files", f"{name}: a Markdown note that ships in the app (not one of SHIPPED_MARKDOWN)")
                continue
        for pattern, what in REPO_ONLY:
            if pattern.search(inside):
                out.error("files", f"{name}: {what}, repo-only")
                break


def check_encryption(phone: ac.Bundle, out: Findings, answer_pending: bool = False) -> None:
    value = (phone.info or {}).get("ITSAppUsesNonExemptEncryption")
    if value is None and answer_pending:
        out.note("encryption", f"{phone.path}/Info.plist has no ITSAppUsesNonExemptEncryption: left to the account "
                               f"holder (D-1610); each upload waits in 'Missing Compliance' until they answer")
    elif value is None:
        out.error("encryption", f"{phone.path}/Info.plist has no ITSAppUsesNonExemptEncryption: every upload waits "
                                f"in 'Missing Compliance' until the account holder answers the export question")
    elif not isinstance(value, bool):
        out.error("encryption", f"{phone.path}/Info.plist ITSAppUsesNonExemptEncryption is {value!r}, not a boolean")


def check_ids(phone: ac.Bundle, apps: list[ac.Bundle], entitlements: dict[str, dict], out: Findings) -> None:
    phone_id = str((phone.info or {}).get("CFBundleIdentifier") or "")
    if not phone_id:
        out.error("ids", f"{phone.path} has no CFBundleIdentifier")
        return
    for app in apps:
        if app is phone:
            continue
        parent = app.path.rsplit("/", 2)[0]
        parent_app = next((a for a in apps if a.path == parent), phone)
        mine = str((app.info or {}).get("CFBundleIdentifier") or "")
        theirs = str((parent_app.info or {}).get("CFBundleIdentifier") or "")
        if not mine.startswith(theirs + "."):
            out.error("ids", f"{app.path} bundle ID {mine or 'missing'!r} does not start with its parent's "
                             f"({theirs}) and a dot")
        if app.kind == "app" and (app.info or {}).get("WKCompanionAppBundleIdentifier") != phone_id:
            out.error("ids", f"{app.path} WKCompanionAppBundleIdentifier is "
                             f"{(app.info or {}).get('WKCompanionAppBundleIdentifier')!r}, not {phone_id}")
    problems: list[str] = []
    ac.check_versions(phone, [a for a in apps if a is not phone], problems)
    for line in problems:
        out.error("ids", line)
    group = f"group.{phone_id}"
    for app in apps:
        built = (app.info or {}).get("AmikaAppGroup")
        if built is None:
            out.error("ids", f"{app.path} has no AmikaAppGroup in its Info.plist (the App Group it opens)")
        elif built != group:
            out.error("ids", f"{app.path} AmikaAppGroup is {built!r}, not {group}")
        groups = (entitlements.get(app.path) or {}).get("com.apple.security.application-groups")
        if app.path in entitlements:
            if not isinstance(groups, list) or group not in groups:
                out.error("ids", f"{app.path}'s application-groups entitlement is {groups!r}, without {group}")
            elif len(groups) > 1:
                out.note("ids", f"{app.path} is in more than one App Group: {', '.join(map(str, groups))}")


def check_sdks(bundles: list[ac.Bundle], names: list[str], out: Findings) -> None:
    for words, sdk in SDKS:
        where = sorted({n for n in names if any(w in n for w in words if w.endswith(".framework"))})
        for bundle in bundles:
            hit = next((w for w in words if macho_scan.has_text(bundle.binary or b"", w)), None)
            if hit:
                where.append(f"{bundle.path} (names {hit})")
        for bundle in bundles:
            if bundle.kind == "framework" and any(w.lower() in PurePosixPath(bundle.path).name.lower()
                                                  for w in words):
                where.append(bundle.path)
        if where:
            out.error("sdks", f"{sdk} in {', '.join(sorted(set(where))[:3])}: no third-party analytics or crash SDK "
                              f"(D-188)")


def read_known(path: Path) -> list[tuple[str, str, str, str]]:
    """Lines "<rule> | <text the ERROR line holds> | <why it is accepted for now> [| pending <repo path>]"; # starts
    a comment. Returns (rule, text, why, pending path or "")."""
    entries = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = [part.strip() for part in line.split("|")]
        pending = ""
        if len(parts) == 4 and re.fullmatch(r"pending [\w./-]+", parts[3]) and ".." not in parts[3]:
            pending = parts.pop().removeprefix("pending ")
        if len(parts) != 3 or not all(parts):
            raise ValueError(f"{path}:{number}: want '<rule> | <text> | <why> [| pending <repo path>]', got {raw!r}")
        entries.append((parts[0], parts[1], parts[2], pending))
    return entries


# --- the run -------------------------------------------------------------------------------------------------------

def check(path: str, repo: Path | None, export_answer_pending: bool = False) -> Findings:
    out = Findings()
    with open_input(path) as archive:
        names = archive.namelist()
        bundles = ac.load_bundles(archive)
        phones = [b for b in bundles if b.kind == "app" and re.fullmatch(r"Payload/[^/]+\.app", b.path)]
        if len(phones) != 1:
            out.error("layout", f"{len(phones)} apps at Payload/*.app, expected 1")
            return out
        phone = phones[0]
        apps = [b for b in bundles if b.kind in ("app", "appex")]
        targets = project_targets(repo) if repo else {}
        phone_target = target_for(phone, phone, targets)
        values = variables(targets.get(phone_target or "", {}).get("PRODUCT_BUNDLE_IDENTIFIER", ""),
                           str((phone.info or {}).get("CFBundleIdentifier") or ""))
        seen = check_manifests(archive, bundles, out)
        for line in seen:
            out.note("manifest", f"required-reason API used: {line}")
        check_purpose(apps, bundles, out)
        entitlements = check_entitlements(archive, bundles, apps, phone, repo, targets, values, out)
        check_files(archive, apps, out)
        check_encryption(phone, out, export_answer_pending)
        check_ids(phone, apps, entitlements, out)
        check_sdks(bundles, names, out)
    return out


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="App Store pre-check of a built Amika (.ipa or .app), read-only.")
    parser.add_argument("build", help="an .ipa, or a built .app folder")
    parser.add_argument("--repo", default=str(ROOT), help="the repo (project.yml, the entitlements); default: this one")
    parser.add_argument("--no-repo", action="store_true", help="read nothing from a repo")
    parser.add_argument("--export-answer-pending", action="store_true",
                        help="no ITSAppUsesNonExemptEncryption is a NOTE, not an ERROR (D-1610: the account holder "
                             "answers)")
    parser.add_argument("--known", help="reviewed findings that fail nothing (tools/store_check_known.txt)")
    args = parser.parse_args(argv)
    if not os.path.exists(args.build):
        print(f"store_check: {args.build} does not exist")
        return 2
    out = check(args.build, None if args.no_repo else Path(args.repo), args.export_answer_pending)
    if args.known:
        try:
            out.apply_known(read_known(Path(args.known)), None if args.no_repo else Path(args.repo))
        except (OSError, ValueError) as error:
            print(f"store_check: {error}")
            return 2
    for line in out.errors + out.warnings + out.known + out.notes:
        print(line)
    print(f"store_check: {len(out.errors)} error(s), {len(out.warnings)} warning(s), {len(out.known)} known, "
          f"{len(out.notes)} note(s) "
          f"(manifest, purpose, entitlements, files, encryption, ids, sdks)")
    return 1 if out.errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
