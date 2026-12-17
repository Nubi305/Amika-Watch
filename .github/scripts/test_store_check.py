"""tools/store_check.py (ship-27) on made-up builds: .ipa files and .app folders with made-up names and binaries (no
real Apple binary), and a made-up repo's project.yml and entitlements."""
from __future__ import annotations

import plistlib
import subprocess
import sys
import zipfile
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "tools"))

import macho_scan as m  # noqa: E402
import store_check as sc  # noqa: E402

PHONE = "Payload/Demo.app"
WATCH = f"{PHONE}/Watch/Demo.app"
WIDGETS = f"{PHONE}/PlugIns/DemoWidgets.appex"
FACES = f"{WATCH}/PlugIns/DemoFaces.appex"
ID = "org.example.demo"
GROUP = f"group.{ID}"

PROJECT = """\
name: Demo
targets:
  DemoPhone:
    type: application
    platform: iOS
    settings:
      base:
        PRODUCT_NAME: Demo
        PRODUCT_BUNDLE_IDENTIFIER: $(DEMO_PREFIX).demo
        CODE_SIGN_ENTITLEMENTS: Config/Phone.entitlements  # a comment
  DemoWatch:
    type: application
    platform: watchOS
    settings:
      base:
        PRODUCT_NAME: Demo
        PRODUCT_BUNDLE_IDENTIFIER: $(DEMO_PREFIX).demo.watchkitapp
        CODE_SIGN_ENTITLEMENTS: Config/Watch.entitlements
  DemoWidgets:
    type: app-extension
    platform: iOS
    settings:
      base:
        CODE_SIGN_ENTITLEMENTS: Config/Widgets.entitlements
  DemoFaces:
    type: app-extension
    platform: watchOS
    settings:
      base:
        CODE_SIGN_ENTITLEMENTS: Config/Faces.entitlements
  DemoMac:
    type: application
    platform: macOS
    settings:
      base:
        PRODUCT_NAME: Demo
schemes:
  DemoPhone:
    build: {}
"""
GROUP_ENTITLEMENT = {"com.apple.security.application-groups": ["group.$(DEMO_PREFIX).demo"]}


def make_repo(tmp_path: Path, phone_extra: dict | None = None) -> Path:
    repo = tmp_path / "repo"
    (repo / "Config").mkdir(parents=True, exist_ok=True)
    (repo / "project.yml").write_text(PROJECT, encoding="utf-8")
    phone = {**GROUP_ENTITLEMENT, "com.apple.developer.healthkit": True, "com.apple.developer.healthkit.access": [],
             "com.apple.developer.kernel.increased-memory-limit": True, **(phone_extra or {})}
    for name, data in (("Phone", phone), ("Watch", {**GROUP_ENTITLEMENT, "com.apple.developer.healthkit": True}),
                       ("Widgets", GROUP_ENTITLEMENT), ("Faces", GROUP_ENTITLEMENT)):
        (repo / "Config" / f"{name}.entitlements").write_bytes(plistlib.dumps(data))
    return repo


def manifest() -> bytes:
    return plistlib.dumps({"NSPrivacyTracking": False, "NSPrivacyTrackingDomains": [],
                           "NSPrivacyCollectedDataTypes": [], "NSPrivacyAccessedAPITypes": [
                               {"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
                                "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]}]})


def info(identifier: str, executable: str, **extra) -> dict:
    data = {"CFBundleIdentifier": identifier, "CFBundleExecutable": executable, "CFBundleShortVersionString": "1.2.0",
            "CFBundleVersion": "7", "AmikaAppGroup": GROUP}
    data.update(extra)
    return {k: v for k, v in data.items() if v is not None}


def good() -> dict:
    """path -> (Info.plist, executable bytes, manifest bytes or None)."""
    group_use = ("AmikaAppGroup", "UserDefaults")
    return {
        PHONE: (info(ID, "Demo", ITSAppUsesNonExemptEncryption=False,
                     NSMicrophoneUsageDescription="Made-up: to hear you.",
                     NSHealthShareUsageDescription="Made-up: to read.", NSHealthUpdateUsageDescription="Made-up.",
                     NSLocalNetworkUsageDescription="Made-up: to find the Mac."),
                m.make_thin(undefined=("_OBJC_CLASS_$_AVAudioApplication", "_OBJC_CLASS_$_HKHealthStore"),
                            text=group_use), manifest()),
        WATCH: (info(f"{ID}.watchkitapp", "Demo", WKApplication=True, WKCompanionAppBundleIdentifier=ID,
                     NSHealthShareUsageDescription="Made-up: to read.", NSHealthUpdateUsageDescription="Made-up."),
                m.make_thin("arm64_32", "watchos", ("_OBJC_CLASS_$_HKHealthStore",), group_use), manifest()),
        WIDGETS: (info(f"{ID}.widgets", "DemoWidgets"), m.make_thin(text=group_use), manifest()),
        FACES: (info(f"{ID}.watchkitapp.faces", "DemoFaces"), m.make_thin("arm64_32", "watchos", text=group_use),
                manifest()),
    }


def write_ipa(path: Path, bundles: dict, extra: dict[str, bytes] | None = None) -> Path:
    with zipfile.ZipFile(path, "w") as z:
        for root, (plist, binary, privacy) in bundles.items():
            z.writestr(f"{root}/Info.plist", plistlib.dumps(plist))
            if binary is not None:
                z.writestr(f"{root}/{plist['CFBundleExecutable']}", binary)
            if privacy is not None:
                z.writestr(f"{root}/PrivacyInfo.xcprivacy", privacy)
        z.writestr(f"{PHONE}/THIRD_PARTY_NOTICES.md", "made-up notices")
        z.writestr(f"{PHONE}/persona/persona.md", "made-up persona")
        for name, data in (extra or {}).items():
            z.writestr(name, data)
    return path


def run(tmp_path: Path, bundles: dict | None = None, extra: dict | None = None, repo: Path | None = None,
        **repo_extra) -> sc.Findings:
    ipa = write_ipa(tmp_path / "Demo.ipa", good() if bundles is None else bundles, extra)
    return sc.check(str(ipa), repo or make_repo(tmp_path, repo_extra or None))


def rules(found: sc.Findings) -> list[str]:
    return [line.split(":", 1)[0] for line in found.errors]


def test_a_good_build_has_no_error_and_notes_what_it_cannot_see(tmp_path):
    found = run(tmp_path)
    assert found.errors == []
    assert any("increased-memory-limit: no API" in n for n in found.notes)
    assert any("NSLocalNetworkUsageDescription; whether its code uses it is not checkable" in n for n in found.notes)
    assert any("required-reason API used: Payload/Demo.app: UserDefaults" in n for n in found.notes)


def test_a_missing_manifest_is_an_error_even_with_no_required_reason_api(tmp_path):
    bundles = good()
    plist, binary, _ = bundles[WIDGETS]
    bundles[WIDGETS] = (plist, m.make_thin(text=("AmikaAppGroup",)), None)
    found = run(tmp_path, bundles)
    assert rules(found) == ["ERROR manifest"] and "DemoWidgets.appex has no PrivacyInfo.xcprivacy" in found.errors[0]


def test_a_required_reason_api_not_declared_is_an_error(tmp_path):
    bundles = good()
    plist, _, privacy = bundles[PHONE]
    binary = m.make_thin(undefined=("_OBJC_CLASS_$_AVAudioApplication", "_OBJC_CLASS_$_HKHealthStore", "_statfs"),
                         text=("AmikaAppGroup", "UserDefaults"))
    bundles[PHONE] = (plist, binary, privacy)
    found = run(tmp_path, bundles)
    assert rules(found) == ["ERROR manifest"] and "DiskSpace" in found.errors[0]


def test_a_used_permission_without_its_string_and_a_string_nothing_uses(tmp_path):
    bundles = good()
    plist, _, privacy = bundles[PHONE]
    plist = {**plist, "NSCameraUsageDescription": "Made-up: to scan."}
    plist.pop("NSMicrophoneUsageDescription")
    bundles[PHONE] = (plist, m.make_thin(undefined=("_OBJC_CLASS_$_AVAudioApplication", "_OBJC_CLASS_$_HKHealthStore"),
                                         text=("AmikaAppGroup", "UserDefaults")), privacy)
    found = run(tmp_path, bundles)
    assert rules(found) == ["ERROR purpose", "ERROR purpose"]
    assert "uses AVAudioApplication but has no NSMicrophoneUsageDescription" in found.errors[0]
    assert "has NSCameraUsageDescription but nothing in it uses AVCaptureDevice" in found.errors[1]


def test_an_entitlement_nothing_uses_is_an_error_and_the_signed_one_wins(tmp_path):
    found = run(tmp_path, **{"com.apple.developer.healthkit.background-delivery": True})
    assert rules(found) == ["ERROR entitlements"]
    assert "Demo.app has com.apple.developer.healthkit.background-delivery" in found.errors[0]
    assert "Config/Phone.entitlements" in found.errors[0]
    # A signed bundle's own entitlements are read instead of the repo's.
    signed = plistlib.dumps({"com.apple.security.application-groups": [GROUP], "application-identifier": "T.x"})
    found = run(tmp_path, extra={f"{PHONE}/archived-expanded-entitlements.xcent": signed},
                **{"com.apple.developer.healthkit.background-delivery": True})
    assert found.errors == []


def test_repo_only_files_in_a_bundle_are_errors_and_the_shipped_markdown_is_not(tmp_path):
    extra = {f"{PHONE}/CLAUDE.md": "x", f"{PHONE}/memory/STATE.md": "x", f"{PHONE}/docs/BUILD.md": "x",
             f"{PHONE}/.env": "x", f"{PHONE}/PrivateAssets.xcassets/a.png": "x", f"{PHONE}/notes.md": "x",
             f"{PHONE}/PhoneModels/fixtures/a.json": "x", f"{PHONE}/tool.py": "x", f"{WATCH}/AGENTS.md": "x",
             f"{PHONE}/embedded.mobileprovision": "x", f"{PHONE}/Other.mobileprovision": "x",
             f"{PHONE}/PhoneModels/phone_models.json": "{}"}
    found = run(tmp_path, extra=extra)
    flagged = sorted(e.split(": ", 2)[1].split(":")[0] for e in found.errors)
    assert all(r == "ERROR files" for r in rules(found))
    assert flagged == sorted([f"{PHONE}/CLAUDE.md", f"{PHONE}/memory/STATE.md", f"{PHONE}/docs/BUILD.md",
                              f"{PHONE}/.env", f"{PHONE}/PrivateAssets.xcassets/a.png", f"{PHONE}/notes.md",
                              f"{PHONE}/PhoneModels/fixtures/a.json", f"{PHONE}/tool.py", f"{WATCH}/AGENTS.md",
                              f"{PHONE}/Other.mobileprovision"])


def test_export_compliance_must_be_set(tmp_path):
    bundles = good()
    plist, binary, privacy = bundles[PHONE]
    bundles[PHONE] = ({k: v for k, v in plist.items() if k != "ITSAppUsesNonExemptEncryption"}, binary, privacy)
    found = run(tmp_path, bundles)
    assert rules(found) == ["ERROR encryption"] and "Missing Compliance" in found.errors[0]
    # D-1610: until the account holder answers, the workflows pass --export-answer-pending and it is a NOTE.
    pending = sc.check(str(tmp_path / "Demo.ipa"), make_repo(tmp_path), export_answer_pending=True)
    assert pending.errors == [] and any("left to the account holder (D-1610)" in n for n in pending.notes)


def test_ids_versions_and_the_app_group_must_agree(tmp_path):
    bundles = good()
    plist, binary, privacy = bundles[WATCH]
    bundles[WATCH] = ({**plist, "CFBundleIdentifier": "org.other.watch", "WKCompanionAppBundleIdentifier": "x",
                       "CFBundleVersion": "8"}, binary, privacy)
    plist, binary, privacy = bundles[WIDGETS]
    bundles[WIDGETS] = ({**plist, "AmikaAppGroup": "group.org.other"}, binary, privacy)
    found = run(tmp_path, bundles)
    text = "\n".join(found.errors)
    assert set(rules(found)) == {"ERROR ids"}
    assert "Watch/Demo.app bundle ID 'org.other.watch' does not start with its parent's (org.example.demo)" in text
    assert "DemoFaces.appex bundle ID 'org.example.demo.watchkitapp.faces' does not start with its parent's " \
           "(org.other.watch)" in text
    assert "WKCompanionAppBundleIdentifier is 'x', not org.example.demo" in text
    assert "CFBundleVersion is '8', the iPhone app's is '7'" in text
    assert "DemoWidgets.appex AmikaAppGroup is 'group.org.other', not group.org.example.demo" in text


def test_the_entitlement_app_group_resolves_the_prefix_from_the_built_id(tmp_path):
    repo = make_repo(tmp_path)
    (repo / "Config" / "Faces.entitlements").write_bytes(
        plistlib.dumps({"com.apple.security.application-groups": ["group.$(DEMO_PREFIX).other"]}))
    found = run(tmp_path, repo=repo)
    assert rules(found) == ["ERROR ids"]
    assert "DemoFaces.appex's application-groups entitlement is ['group.org.example.other']" in found.errors[0]


def test_a_third_party_analytics_or_crash_sdk_is_an_error(tmp_path):
    found = run(tmp_path, extra={f"{PHONE}/Frameworks/Sentry.framework/Info.plist": plistlib.dumps(
        {"CFBundleIdentifier": "io.sentry.Sentry", "CFBundleExecutable": "Sentry"})})
    assert "ERROR sdks: Sentry in" in "\n".join(found.errors)
    bundles = good()
    plist, _, privacy = bundles[WIDGETS]
    bundles[WIDGETS] = (plist, m.make_thin(undefined=("_OBJC_CLASS_$_FIRApp",), text=("AmikaAppGroup",)), privacy)
    found = run(tmp_path, bundles)
    assert rules(found) == ["ERROR sdks"] and "Firebase / Crashlytics" in found.errors[0]


def test_an_app_folder_is_read_like_an_ipa(tmp_path):
    ipa = write_ipa(tmp_path / "Demo.ipa", good())
    with zipfile.ZipFile(ipa) as z:
        z.extractall(tmp_path / "x")
    repo = make_repo(tmp_path)
    assert sc.check(str(tmp_path / "x" / PHONE), repo).errors == []
    assert sc.check(str(ipa), repo).errors == []


def test_with_no_repo_the_entitlements_are_a_note(tmp_path):
    ipa = write_ipa(tmp_path / "Demo.ipa", good())
    found = sc.check(str(ipa), None)
    assert found.errors == [] and any("entitlements not read (no --repo)" in n for n in found.notes)


def test_the_command_exits_1_on_an_error_and_says_how_many(tmp_path):
    bundles = good()
    plist, binary, privacy = bundles[PHONE]
    bundles[PHONE] = ({k: v for k, v in plist.items() if k != "ITSAppUsesNonExemptEncryption"}, binary, privacy)
    ipa = write_ipa(tmp_path / "Demo.ipa", bundles)
    repo = make_repo(tmp_path)
    script = str(ROOT / "tools" / "store_check.py")
    bad = subprocess.run([sys.executable, script, str(ipa), "--repo", str(repo)], capture_output=True, text=True)
    assert bad.returncode == 1 and "store_check: 1 error(s)" in bad.stdout
    good_ipa = write_ipa(tmp_path / "Good.ipa", good())
    ok = subprocess.run([sys.executable, script, str(good_ipa), "--repo", str(repo)], capture_output=True, text=True)
    assert ok.returncode == 0 and "store_check: 0 error(s)" in ok.stdout
    assert subprocess.run([sys.executable, script, str(tmp_path / "none.ipa")]).returncode == 2


def test_it_reads_this_repos_targets():
    targets = sc.project_targets(ROOT)
    assert targets["AmikaPhone"]["CODE_SIGN_ENTITLEMENTS"] == "Config/Entitlements/AmikaPhone.entitlements"
    assert targets["AmikaWatch"]["platform"] == "watchOS" and targets["AmikaWidgets"]["type"] == "app-extension"
    assert sc.variables("$(AMIKA_BUNDLE_PREFIX).amikawatch", "com.amika26698.amikawatch") == {
        "AMIKA_BUNDLE_PREFIX": "com.amika26698"}
    assert sc.variables("$(A).x", "y.z") == {}


@pytest.mark.parametrize("key", sorted(sc.USES))
def test_every_usage_rule_has_a_token_appstore_check_can_read(key):
    for token in sc.USES[key]:
        assert token.split(":", 1)[0] in ("class", "swift", "selector")


def test_the_shipping_workflows_run_it_after_the_build_and_fail_on_an_error():
    import yaml
    ipa = yaml.safe_load((ROOT / ".github/workflows/ipa.yml").read_text(encoding="utf-8"))
    steps = ipa["jobs"]["ipa"]["steps"]
    names = [s.get("name", s.get("uses", "")) for s in steps]
    at = names.index("Store pre-check (store_check.py)")
    assert at > names.index("Archive AmikaPhone (with the Watch app, widgets and complication), unsigned")
    script = steps[at]["run"]
    assert "set -o pipefail" in script and "status=$?" in script and script.rstrip().endswith("exit $status")
    assert "continue-on-error" not in steps[at]
    flight = (ROOT / ".github/workflows/testflight.yml").read_text(encoding="utf-8")
    # The rehearsal (status=1 on an error) and the upload job (set -e, before the export and upload).
    assert "python3 tools/store_check.py build/check.ipa --export-answer-pending --known tools/store_check_known.txt " \
           "| tee -a \"$GITHUB_STEP_SUMMARY\" || status=1" in flight
    assert "--known tools/store_check_known.txt" in script
    upload = flight.split("\n  upload:\n", 1)[1]
    assert upload.index("tools/store_check.py build/check.ipa") < upload.index("xcodebuild -exportArchive")


def test_known_findings_fail_nothing_and_a_stale_one_is_noted(tmp_path):
    bundles = good()
    plist, binary, privacy = bundles[PHONE]
    bundles[PHONE] = ({**plist, "NSCameraUsageDescription": "Made-up."}, binary, privacy)
    ipa = write_ipa(tmp_path / "Demo.ipa", bundles)
    known = tmp_path / "known.txt"
    known.write_text("# a comment\n\npurpose | Payload/Demo.app has NSCameraUsageDescription | waits on the lead\n"
                     "files | Payload/Demo.app/gone.md | fixed long ago\n", encoding="utf-8")
    repo = make_repo(tmp_path)
    script = str(ROOT / "tools" / "store_check.py")
    result = subprocess.run([sys.executable, script, str(ipa), "--repo", str(repo), "--known", str(known)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stdout
    assert "KNOWN purpose: Payload/Demo.app has NSCameraUsageDescription" in result.stdout
    assert "(waits on the lead)" in result.stdout
    assert "NOTE known: the known files finding 'Payload/Demo.app/gone.md' no longer occurs" in result.stdout
    assert "store_check: 0 error(s), 0 warning(s), 1 known" in result.stdout
    known.write_text("purpose | no reason given\n", encoding="utf-8")
    bad = subprocess.run([sys.executable, script, str(ipa), "--repo", str(repo), "--known", str(known)],
                         capture_output=True, text=True)
    assert bad.returncode == 2 and "want '<rule> | <text> | <why> [| pending <repo path>]'" in bad.stdout


def test_a_known_line_matches_its_own_bundle_only(tmp_path):
    found = sc.Findings()
    found.error("purpose", "Payload/Amika.app/Watch/Amika.app has NSHealthShareUsageDescription but nothing")
    found.error("purpose", "Payload/Amika.app has NSHealthShareUsageDescription but nothing")
    found.apply_known(sc.read_known(ROOT / "tools" / "store_check_known.txt"), tmp_path)
    assert found.errors == ["ERROR purpose: Payload/Amika.app/Watch/Amika.app has NSHealthShareUsageDescription but "
                            "nothing"]
    assert len(found.warnings) == 1 and found.known == []


def test_the_shipped_known_list_reads_and_every_line_has_a_reason():
    entries = sc.read_known(ROOT / "tools" / "store_check_known.txt")
    assert entries and all(rule in ("manifest", "purpose", "entitlements", "files", "encryption", "ids", "sdks")
                           and why for rule, _, why, _ in entries)


# The lead, 2026-12-17: the iPhone app keeps HealthKit for claude/v15-hands-more's Health summaries
# (AmikaPhone/Services/PhoneHealth.swift); while that branch is open its unused HealthKit is a WARNING naming the file.
PENDING_FILE = "AmikaPhone/Services/PhoneHealth.swift"


def test_the_iphone_apps_healthkit_waits_on_hands_mores_file():
    entries = sc.read_known(ROOT / "tools" / "store_check_known.txt")
    health = [e for e in entries if "Health" in e[1] or "healthkit" in e[1]]
    assert len(health) == 3 and all(pending == PENDING_FILE for _, _, _, pending in health)


def iphone_healthkit_unused() -> sc.Findings:
    found = sc.Findings()
    found.error("entitlements", "Payload/Amika.app has com.apple.developer.healthkit (project.yml target AmikaPhone) "
                                "but nothing in it uses HKHealthStore: remove it")
    return found


def test_a_pending_finding_is_a_warning_naming_the_file_and_fails_nothing(tmp_path):
    found = iphone_healthkit_unused()
    found.apply_known(sc.read_known(ROOT / "tools" / "store_check_known.txt"), tmp_path)
    assert found.errors == [] and found.known == []
    assert found.warnings == [
        "WARNING entitlements: Payload/Amika.app has com.apple.developer.healthkit (project.yml target AmikaPhone) but "
        f"nothing in it uses HKHealthStore: remove it (kept for hands-more's Health summaries (lead); {PENDING_FILE} "
        "will use it, not merged yet)"]


def test_once_the_pending_file_is_merged_the_finding_is_an_error_again(tmp_path):
    (tmp_path / PENDING_FILE).parent.mkdir(parents=True)
    (tmp_path / PENDING_FILE).write_text("// made-up", encoding="utf-8")
    found = iphone_healthkit_unused()
    found.apply_known(sc.read_known(ROOT / "tools" / "store_check_known.txt"), tmp_path)
    assert found.warnings == [] and len(found.errors) == 1
    assert f"({PENDING_FILE} is merged and this is still so" in found.errors[0]


def test_a_pending_path_must_be_a_plain_repo_path(tmp_path):
    for bad in ("pending ../outside.swift", "pending", "later AmikaPhone/x.swift"):
        known = tmp_path / "k.txt"
        known.write_text(f"purpose | x | why | {bad}\n", encoding="utf-8")
        with pytest.raises(ValueError):
            sc.read_known(known)
