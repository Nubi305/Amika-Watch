"""appstore_check.py and macho_scan.py on made-up .ipa files (no real Apple binary, made-up names only), and the
repository's privacy manifests as the project ships them."""
import io
import plistlib
import re
import sys
import zipfile
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

import appstore_check as ac  # noqa: E402
import macho_scan as m  # noqa: E402

PHONE = "Payload/Demo.app"
WATCH = f"{PHONE}/Watch/DemoWatch.app"
WIDGETS = f"{PHONE}/PlugIns/DemoWidgets.appex"
COMPLICATION = f"{WATCH}/PlugIns/DemoComplication.appex"
FRAMEWORK = f"{PHONE}/Frameworks/demo.framework"

ALL_REASONS = {
    "UserDefaults": ["CA92.1"], "SystemBootTime": ["35F9.1"], "FileTimestamp": ["C617.1"], "DiskSpace": ["E174.1"],
}


def manifest(reasons=None, **extra) -> bytes:
    reasons = ALL_REASONS if reasons is None else reasons
    data = {"NSPrivacyTracking": False, "NSPrivacyTrackingDomains": [], "NSPrivacyCollectedDataTypes": [],
            "NSPrivacyAccessedAPITypes": [{"NSPrivacyAccessedAPIType": f"NSPrivacyAccessedAPICategory{k}",
                                           "NSPrivacyAccessedAPITypeReasons": v} for k, v in reasons.items()]}
    data.update(extra)
    return plistlib.dumps(data)


def info(identifier, executable, platform="iphoneos", **extra) -> dict:
    data = {"CFBundleIdentifier": identifier, "CFBundleExecutable": executable,
            "CFBundleShortVersionString": "1.2.0", "CFBundleVersion": "7",
            "DTSDKName": f"{platform}26.2", "DTXcode": "2620", "MinimumOSVersion": "26.0"}
    data.update(extra)
    return {k: v for k, v in data.items() if v is not None}


def good_bundles() -> dict:
    """path -> (Info.plist dict, executable bytes, manifest bytes or None)."""
    return {
        PHONE: (info("org.example.demo", "Demo", UILaunchScreen={},
                     NSLocationWhenInUseUsageDescription="Made-up reason for the weather.",
                     ITSAppUsesNonExemptEncryption=False),
                m.make_thin(undefined=("_OBJC_CLASS_$_CLLocationManager", "_stat"), text=("systemUptime",)),
                manifest()),
        WATCH: (info("org.example.demo.watchkitapp", "DemoWatch", "watchos", WKApplication=True,
                     WKCompanionAppBundleIdentifier="org.example.demo",
                     NSHealthShareUsageDescription="Made-up read reason.",
                     NSHealthUpdateUsageDescription="Made-up write reason."),
                m.make_fat(m.make_thin("arm64_32", "watchos", ("_OBJC_CLASS_$_HKHealthStore",)),
                           m.make_thin("arm64", "watchos", ("_OBJC_CLASS_$_HKHealthStore",))),
                manifest()),
        WIDGETS: (info("org.example.demo.widgets", "DemoWidgets", CFBundlePackageType="XPC!"),
                  m.make_thin(text=("NSUserDefaults",)), manifest()),
        COMPLICATION: (info("org.example.demo.watchkitapp.faces", "DemoComplication", "watchos"),
                       m.make_thin("arm64_32", "watchos"), None),
        FRAMEWORK: (info("org.example.demoframework", "demo", CFBundlePackageType="FMWK", MinimumOSVersion="16.4"),
                    m.make_thin(undefined=("_clock_gettime",)), None),
    }


def make_ipa(tmp_path, bundles=None, extra_files=None) -> str:
    bundles = good_bundles() if bundles is None else bundles
    path = tmp_path / "demo.ipa"
    with zipfile.ZipFile(path, "w") as z:
        for root, (plist, binary, privacy) in bundles.items():
            if plist is not None:
                z.writestr(f"{root}/Info.plist", plistlib.dumps(plist))
            if binary is not None:
                z.writestr(f"{root}/{(plist or {}).get('CFBundleExecutable', 'missing')}", binary)
            if privacy is not None:
                z.writestr(f"{root}/PrivacyInfo.xcprivacy", privacy)
        for name, data in (extra_files or {}).items():
            z.writestr(name, data)
    return str(path)


def change(path, **values):
    bundles = good_bundles()
    plist, binary, privacy = bundles[path]
    for key, value in values.items():
        if key == "binary":
            binary = value
        elif key == "privacy":
            privacy = value
        elif value is None:
            plist.pop(key, None)
        else:
            plist[key] = value
    bundles[path] = (plist, binary, privacy)
    return bundles


def problems(tmp_path, bundles=None, extra_files=None):
    return ac.check(make_ipa(tmp_path, bundles, extra_files))[0]


# --- macho_scan ----------------------------------------------------------------------------------------------------

def test_a_thin_file_says_its_cpu_platform_and_imports():
    data = m.make_thin("arm64", "ios", ("_stat", "_OBJC_CLASS_$_NSUserDefaults"), ("systemUptime",))
    assert m.slices(data) == [("arm64", "ios")]
    assert m.imports(data) == {"_stat", "_OBJC_CLASS_$_NSUserDefaults"}
    assert m.has_text(data, "systemUptime") and not m.has_text(data, "activeInputModes")


def test_a_fat_file_lists_every_slice_and_the_union_of_imports():
    data = m.make_fat(m.make_thin("arm64", "ios", ("_a",)), m.make_thin("x86_64", "ios-simulator", ("_b",)),
                      m.make_thin("arm64_32", "watchos", ("_c",)))
    assert m.slices(data) == [("arm64", "ios"), ("x86_64", "ios-simulator"), ("arm64_32", "watchos")]
    assert m.imports(data) == {"_a", "_b", "_c"}


def test_a_slice_without_a_build_version_has_no_platform():
    assert m.slices(m.make_thin(platform=None)) == [("arm64", None)]


@pytest.mark.parametrize("data", [b"", b"#!/bin/sh\necho made-up\n", b"\xca\xfe\xba\xbe\x00\x00\x00\x33" + b"\0" * 40])
def test_a_file_that_is_not_mach_o_is_said_so(data):
    with pytest.raises(m.NotMachO):
        m.slices(data)


# --- the whole .ipa ------------------------------------------------------------------------------------------------

def test_a_well_made_ipa_passes_and_reports_what_it_saw(tmp_path):
    found, notes, seen = ac.check(make_ipa(tmp_path))
    assert found == []
    assert notes == ["crypto: no bundle names BoringSSL or swift-crypto (a text search of 5 bundles' executables and "
                     "names)"]
    assert f"{PHONE}: FileTimestamp (_stat)" in seen
    assert f"{PHONE}: SystemBootTime (systemUptime)" in seen
    assert f"{WIDGETS}: UserDefaults (UserDefaults)" in seen


def test_main_prints_one_line_per_rule_family_and_what_needs_an_account(tmp_path, capsys):
    assert ac.main(["appstore_check.py", make_ipa(tmp_path)]) == 0
    out = capsys.readouterr().out
    assert "all offline checks passed" in out and "not measured" in out
    assert out.count("not checkable without an account:") == len(ac.NOT_CHECKABLE)


def test_main_fails_with_the_problem_lines(tmp_path, capsys):
    ipa = make_ipa(tmp_path, change(PHONE, UILaunchScreen=None))
    assert ac.main(["appstore_check.py", ipa]) == 1
    assert "problem: launch:" in capsys.readouterr().out


def test_no_ipa_argument_prints_usage():
    assert ac.main(["appstore_check.py"]) == 2


@pytest.mark.parametrize("key,value,expect", [
    ("DTSDKName", "iphoneos18.5", "uploads need the iphoneos 26 SDK"),
    ("DTSDKName", None, "SDK unknown"),
    ("DTXcode", "1640", "Xcode 26 or later"),
    ("DTXcode", None, "Xcode unknown"),
    ("MinimumOSVersion", "12.4", "iOS 13 or later"),
])
def test_the_phone_app_needs_the_current_sdk_xcode_and_target(tmp_path, key, value, expect):
    found = problems(tmp_path, change(PHONE, **{key: value}))
    assert any(p.startswith("sdk:") and expect in p for p in found), found


def test_the_watch_app_needs_the_watchos_26_sdk(tmp_path):
    found = problems(tmp_path, change(WATCH, DTSDKName="watchos11.0"))
    assert any("watchos 26 SDK" in p and WATCH in p for p in found), found


def test_an_ios_sdk_name_on_the_watch_app_is_wrong(tmp_path):
    assert any(WATCH in p for p in problems(tmp_path, change(WATCH, DTSDKName="iphoneos26.2")))


@pytest.mark.parametrize("value", ["1.2.0.1", "1.2a", "", "1234567890.123456789"])
def test_a_bad_version_string_is_refused(tmp_path, value):
    found = problems(tmp_path, change(PHONE, CFBundleShortVersionString=value))
    assert any(p.startswith(f"version: {PHONE} CFBundleShortVersionString") for p in found), found


def test_an_extension_with_another_build_number_is_refused(tmp_path):
    found = problems(tmp_path, change(WIDGETS, CFBundleVersion="8"))
    assert any(WIDGETS in p and "must match" in p for p in found), found


def test_the_watch_app_with_another_version_is_refused(tmp_path):
    found = problems(tmp_path, change(WATCH, CFBundleShortVersionString="1.3.0"))
    assert any(WATCH in p and "must match" in p for p in found), found


def test_a_storyboard_launch_screen_counts(tmp_path):
    assert problems(tmp_path, change(PHONE, UILaunchScreen=None, UILaunchStoryboardName="Launch")) == []


def test_a_framework_inside_an_extension_is_refused(tmp_path):
    bundles = good_bundles()
    bundles[f"{WIDGETS}/Frameworks/inner.framework"] = bundles[FRAMEWORK]
    found = problems(tmp_path, bundles)
    assert any("inner.framework is not directly in an app's Frameworks folder" in p for p in found), found


def test_a_framework_inside_a_framework_is_refused(tmp_path):
    bundles = good_bundles()
    bundles[f"{FRAMEWORK}/Frameworks/inner.framework"] = bundles[FRAMEWORK]
    assert any("inner.framework is not directly" in p for p in problems(tmp_path, bundles))


@pytest.mark.parametrize("key", ["MinimumOSVersion", "CFBundleShortVersionString", "CFBundleIdentifier"])
def test_a_framework_missing_a_required_key_is_refused(tmp_path, key):
    found = problems(tmp_path, change(FRAMEWORK, **{key: None}))
    assert any(p.startswith("frameworks:") and key in p for p in found), found


def test_a_loose_dylib_is_refused(tmp_path):
    found = problems(tmp_path, extra_files={f"{PHONE}/libmadeup.dylib": m.make_thin()})
    assert any("loose .dylib" in p for p in found), found


@pytest.mark.parametrize("binary,expect", [
    (m.make_fat(m.make_thin("arm64", "ios"), m.make_thin("x86_64", "ios-simulator")), "x86_64"),
    (m.make_thin("arm64", "ios-simulator"), "ios-simulator"),
    (b"not a binary", "not a Mach-O file"),
])
def test_a_framework_with_a_simulator_slice_is_refused(tmp_path, binary, expect):
    found = problems(tmp_path, change(FRAMEWORK, binary=binary))
    assert any(p.startswith("slices:") and expect in p for p in found), found


def test_a_watch_simulator_slice_is_refused(tmp_path):
    found = problems(tmp_path, change(COMPLICATION, binary=m.make_thin("arm64", "watchos-simulator")))
    assert any(COMPLICATION in p and "watchos-simulator" in p for p in found), found


def test_a_missing_executable_is_refused(tmp_path):
    found = problems(tmp_path, change(WIDGETS, binary=None))
    assert any(p.startswith(f"slices: {WIDGETS} has no executable") for p in found), found


@pytest.mark.parametrize("value", [None, "", "   ", "x" * 4000])
def test_a_protected_api_without_a_good_purpose_string_is_refused(tmp_path, value):
    found = problems(tmp_path, change(PHONE, NSLocationWhenInUseUsageDescription=value))
    assert any(p.startswith(f"purpose: {PHONE} uses CLLocationManager") for p in found), found


def test_the_watch_app_needs_its_own_health_strings(tmp_path):
    found = problems(tmp_path, change(WATCH, NSHealthUpdateUsageDescription=None))
    assert [p for p in found if p.startswith("purpose:")] == [
        f"purpose: {WATCH} uses HKHealthStore but has no NSHealthUpdateUsageDescription (not blank, under 4,000 bytes)"]


def test_a_framework_s_protected_api_needs_the_app_s_string(tmp_path):
    found = problems(tmp_path, change(FRAMEWORK, binary=m.make_thin(undefined=("_OBJC_CLASS_$_AVCaptureDevice",))))
    assert any(p.startswith(f"purpose: {PHONE} uses AVCaptureDevice") for p in found), found


def test_a_swift_only_api_counts_by_its_mangled_name(tmp_path):
    binary = m.make_thin(undefined=("_$s8AlarmKit12AlarmManagerC6sharedACvgZ",))
    found = problems(tmp_path, change(WIDGETS, binary=binary))
    assert any(WIDGETS in p and "AlarmKit" in p and "NSAlarmKitUsageDescription" in p for p in found), found


def test_a_class_name_in_a_label_is_not_a_use(tmp_path):
    binary = m.make_thin(text=("Wake word: false wakes, SFSpeechRecognizer",))
    assert problems(tmp_path, change(WIDGETS, binary=binary)) == []


def test_a_required_reason_api_without_a_manifest_is_refused(tmp_path):
    found = problems(tmp_path, change(PHONE, privacy=None))
    assert any(p.startswith(f"manifest: {PHONE} uses _stat") and "is missing" in p for p in found), found


def test_a_manifest_that_leaves_out_a_category_in_use_is_refused(tmp_path):
    reasons = {k: v for k, v in ALL_REASONS.items() if k != "SystemBootTime"}
    found = problems(tmp_path, change(PHONE, privacy=manifest(reasons)))
    assert any("systemUptime" in p and "does not declare it" in p for p in found), found


def test_a_framework_that_uses_one_needs_its_own_manifest(tmp_path):
    binary = m.make_thin(undefined=("_mach_absolute_time",))
    found = problems(tmp_path, change(FRAMEWORK, binary=binary))
    assert any(p.startswith(f"manifest: {FRAMEWORK} uses _mach_absolute_time") for p in found), found
    assert problems(tmp_path, change(FRAMEWORK, binary=binary, privacy=manifest({"SystemBootTime": ["35F9.1"]}))) == []


def test_a_bundle_that_uses_none_needs_no_manifest(tmp_path):
    assert problems(tmp_path, change(COMPLICATION, privacy=None)) == []


@pytest.mark.parametrize("privacy,expect", [
    (manifest({"DiskSpace": ["C617.1"]}), "reasons Apple doesn't list: C617.1"),
    (manifest({"MadeUp": ["CA92.1"]}), "unknown category"),
    (manifest({"UserDefaults": []}), "no reasons"),
    (manifest(Extra=True), "unknown key Extra"),
    (manifest(NSPrivacyTracking=True), "lists no NSPrivacyTrackingDomains"),
    (manifest(NSPrivacyTracking="no"), "not a boolean"),
    (b"not a plist", "not a property list"),
])
def test_a_badly_made_manifest_is_refused(tmp_path, privacy, expect):
    found = problems(tmp_path, change(WIDGETS, privacy=privacy))
    assert any(p.startswith(f"manifest: {WIDGETS}/PrivacyInfo.xcprivacy") and expect in p for p in found), found


def test_no_export_compliance_key_is_a_note_not_a_problem(tmp_path):
    found, notes, _ = ac.check(make_ipa(tmp_path, change(PHONE, ITSAppUsesNonExemptEncryption=None)))
    assert found == [] and len(notes) == 2 and "Missing Compliance" in notes[0] and notes[1].startswith("crypto: no")


def test_two_apps_at_the_top_is_a_layout_problem(tmp_path):
    bundles = good_bundles()
    bundles["Payload/Other.app"] = bundles[PHONE]
    assert problems(tmp_path, bundles) == ["layout: 2 apps at Payload/*.app, expected 1"]


# --- the repository's manifests ------------------------------------------------------------------------------------

TARGETS = ("AmikaPhone", "AmikaWatch", "AmikaWidgets", "AmikaComplication", "AmikaShare")


@pytest.mark.parametrize("target", TARGETS)
def test_each_shipped_target_has_a_well_made_manifest_that_project_yml_copies(target):
    path = ROOT / f"Config/Privacy/{target}/PrivacyInfo.xcprivacy"
    declared, bad = ac.manifest_problems(path.read_bytes(), str(path))
    assert bad == []
    data = plistlib.loads(path.read_bytes())
    assert data["NSPrivacyTracking"] is False and data["NSPrivacyCollectedDataTypes"] == []
    # what the shared code uses in every target: AmikaCore and Shared are linked into all four
    assert declared["NSPrivacyAccessedAPICategoryUserDefaults"] == {"CA92.1", "1C8F.1"}
    assert declared["NSPrivacyAccessedAPICategorySystemBootTime"] == {"35F9.1"}
    assert declared["NSPrivacyAccessedAPICategoryFileTimestamp"] == {"C617.1"}
    text = (ROOT / "project.yml").read_text(encoding="utf-8")
    block = re.search(rf"^  {target}:\n(.*?)(?=^  \S|\Z)", text, re.M | re.S).group(1)
    assert f"- path: Config/Privacy/{target}/PrivacyInfo.xcprivacy\n        buildPhase: resources" in block


def test_only_the_phone_declares_disk_space_which_only_its_setup_and_storage_check_read():
    for target in TARGETS:
        declared, _ = ac.manifest_problems((ROOT / f"Config/Privacy/{target}/PrivacyInfo.xcprivacy").read_bytes(), "")
        expected = {"E174.1", "85F4.1"} if target == "AmikaPhone" else None
        assert declared.get("NSPrivacyAccessedAPICategoryDiskSpace") == expected


def test_the_reason_table_matches_apple_s_codes():
    assert {k.removeprefix("NSPrivacyAccessedAPICategory"): v[2] for k, v in ac.REASONS.items()} == {
        "FileTimestamp": {"DDA9.1", "C617.1", "3B52.1", "0A2A.1"},
        "SystemBootTime": {"35F9.1", "8FFB.1", "3D61.1"},
        "DiskSpace": {"85F4.1", "E174.1", "7D9E.1", "B728.1"},
        "ActiveKeyboards": {"3EC4.1", "54BD.1"},
        "UserDefaults": {"CA92.1", "1C8F.1", "C56D.1", "AC6B.1"},
    }


# --- doctypes and crypto (notes only) ------------------------------------------------------------------------------

def file_type(uti="org.example.memory", conforms=("public.data",), extensions=("demomemory",)):
    return {"UTTypeIdentifier": uti, "UTTypeDescription": "Made-up memory", "UTTypeConformsTo": list(conforms),
            "UTTypeTagSpecification": {"public.filename-extension": list(extensions)}}


def document(*types, role="Viewer"):
    return {"CFBundleTypeName": "Made-up memory", "CFBundleTypeRole": role, "LSHandlerRank": "Owner",
            "LSItemContentTypes": list(types)}


def phone_info(**extra):
    return {"CFBundleIdentifier": "org.example.demo", **extra}


def test_an_exported_type_under_the_bundle_prefix_passes_the_documented_rules():
    notes = ac.doctype_notes(phone_info(UTExportedTypeDeclarations=[file_type()],
                                        CFBundleDocumentTypes=[document("org.example.memory")]), "Demo.app")
    assert notes == ["doctypes: Demo.app exports org.example.memory (.demomemory): Apple's documented identifier "
                     "rules pass"]


def test_no_file_types_no_notes():
    assert ac.doctype_notes(phone_info(), "Demo.app") == []


def test_a_type_outside_the_bundle_prefix_says_what_apple_does_not_state():
    notes = ac.doctype_notes(phone_info(UTExportedTypeDeclarations=[file_type("net.madeup.memory")]), "Demo.app")
    assert len(notes) == 1 and "not under the app's bundle ID (org.example.demo)" in notes[0]
    assert "not stated" in notes[0]


@pytest.mark.parametrize("entry,words", [
    (file_type("public.demo-memory"), "not to use public, dyn or com.apple"),
    (file_type("com.apple.demo"), "not to use public, dyn or com.apple"),
    (file_type("org.example.memory file"), "characters outside"),
    (file_type(conforms=()), "conforms to public.data or com.apple.package"),
    (file_type(conforms=("public.text",)), "conforms to public.data or com.apple.package"),
    (file_type(extensions=()), "no filename extension"),
])
def test_each_documented_rule_for_an_exported_type(entry, words):
    notes = ac.doctype_notes(phone_info(UTExportedTypeDeclarations=[entry]), "Demo.app")
    assert any(words in n for n in notes), notes


@pytest.mark.parametrize("entry,words", [
    (document("org.example.other"), "neither exports nor imports"),
    (document(), "names no LSItemContentTypes"),
    (document("org.example.memory", role="Owner"), "not one of Apple's"),
    ({"LSItemContentTypes": ["org.example.memory"]}, "no CFBundleTypeName"),
])
def test_each_document_type_rule(entry, words):
    notes = ac.doctype_notes(phone_info(UTExportedTypeDeclarations=[file_type()], CFBundleDocumentTypes=[entry]),
                             "Demo.app")
    assert any(words in n for n in notes), notes


def test_a_document_type_may_open_a_system_or_imported_type():
    notes = ac.doctype_notes(phone_info(UTImportedTypeDeclarations=[file_type("net.madeup.thing")],
                                        CFBundleDocumentTypes=[document("public.plain-text", "net.madeup.thing")]),
                             "Demo.app")
    assert notes == []


def test_the_built_phone_apps_file_types_are_read(tmp_path):
    bundles = change(PHONE, UTExportedTypeDeclarations=[file_type("org.example.demo.memory")],
                     CFBundleDocumentTypes=[document("org.example.demo.memory")])
    found, notes, _ = ac.check(make_ipa(tmp_path, bundles))
    assert found == []
    assert "doctypes: Payload/Demo.app/Info.plist exports org.example.demo.memory (.demomemory): Apple's documented " \
           "identifier rules pass" in notes


@pytest.mark.parametrize("where", ["binary", "name"])
def test_boringssl_in_a_bundle_is_named(tmp_path, where):
    bundles = good_bundles()
    if where == "binary":
        bundles = change(FRAMEWORK, binary=m.make_thin(text=("CCryptoBoringSSL_made_up",)))
    else:
        plist, binary, privacy = bundles.pop(FRAMEWORK)
        bundles[f"{PHONE}/Frameworks/CCryptoBoringSSL.framework"] = (plist, binary, privacy)
    found, notes, _ = ac.check(make_ipa(tmp_path, bundles))
    assert found == []
    assert any(n.startswith("crypto: BoringSSL or swift-crypto named in") and "Frameworks" in n for n in notes)


def test_the_repos_phone_file_types_pass_or_say_what_is_not_stated():
    info = plistlib.loads((ROOT / "AmikaPhone/Info.plist").read_bytes())
    info["CFBundleIdentifier"] = "org.example.amikawatch"
    for note in ac.doctype_notes(info, "AmikaPhone/Info.plist"):
        assert "rules pass" in note or "not stated" in note, note
