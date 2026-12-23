"""check_ipa on fake .ipa files (zips built here), and ipa.yml's shape. No Xcode: the real archive runs in ipa.yml."""
import hashlib
import plistlib
import re
import zipfile
from pathlib import Path

import pytest

import check_ipa

ROOT = Path(__file__).resolve().parents[2]
APP = "Payload/Amika.app"
WATCH = f"{APP}/Watch/Amika.app"


PHONE_ID = "com.example.amikawatch"


def bundle(files, path, executable, bundle_id=PHONE_ID, **extra):
    if path.endswith(".app"):  # what the asset catalog compiler writes for an app with its icon
        extra.setdefault("CFBundleIconName", "AppIcon")
    files[f"{path}/Info.plist"] = plistlib.dumps({"CFBundleExecutable": executable,
                                                  "CFBundleIdentifier": bundle_id, **extra})
    files[f"{path}/{executable}"] = b"\xcf\xfa\xed\xfe"


def good():
    files = {}
    bundle(files, APP, "Amika")
    bundle(files, f"{APP}/PlugIns/AmikaWidgets.appex", "AmikaWidgets", f"{PHONE_ID}.widgets",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    bundle(files, WATCH, "Amika", f"{PHONE_ID}.watchkitapp", WKApplication=True, WKCompanionAppBundleIdentifier=PHONE_ID)
    bundle(files, f"{WATCH}/PlugIns/AmikaComplication.appex", "AmikaComplication", f"{PHONE_ID}.watchkitapp.faces",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    files[f"{APP}/Assets.car"] = b"car"
    files[f"{APP}/THIRD_PARTY_NOTICES.md"] = b"# Third-party notices"
    files[f"{APP}/PRIVACY.md"] = b"# Privacy"
    files[f"{WATCH}/LICENSE-silero-vad.txt"] = b"MIT License"
    return files


def ipa(tmp_path, files, name="Amika-unsigned.ipa"):
    path = tmp_path / name
    with zipfile.ZipFile(path, "w") as z:
        for entry, data in files.items():
            z.writestr(entry, data)
    return str(path)


def problems(tmp_path, files):
    return check_ipa.check_ipa(ipa(tmp_path, files))[0]


def test_a_complete_ipa_passes_and_lists_both_apps_and_extensions(tmp_path, capsys):
    path = ipa(tmp_path, good())
    assert check_ipa.main([path]) == 0
    out = capsys.readouterr().out
    assert "iPhone app  Payload/Amika.app" in out and "Watch app   Payload/Amika.app/Watch/Amika.app" in out
    assert "AmikaWidgets.appex" in out and "AmikaComplication.appex" in out and "ok" in out


def test_no_payload_app_or_no_info_plist_fails(tmp_path):
    assert any("exactly one Payload/*.app" in p for p in problems(tmp_path, {"Payload/readme.txt": b"x"}))
    files = good()
    del files[f"{APP}/Info.plist"]
    assert any("Payload/Amika.app/Info.plist is missing" in p for p in problems(tmp_path, files))


def test_two_apps_in_payload_fail(tmp_path):
    files = good()
    bundle(files, "Payload/Other.app", "Other")
    assert any("exactly one" in p for p in problems(tmp_path, files))


def test_a_missing_watch_app_fails(tmp_path):
    files = {k: v for k, v in good().items() if "/Watch/" not in k}
    assert any("no Watch app" in p for p in problems(tmp_path, files))


def test_a_watch_app_without_wkapplication_fails(tmp_path):
    files = good()
    bundle(files, WATCH, "Amika", f"{PHONE_ID}.watchkitapp", WKCompanionAppBundleIdentifier=PHONE_ID)  # no WKApplication
    assert any("WKApplication" in p for p in problems(tmp_path, files))


@pytest.mark.parametrize("which", ["/PlugIns/AmikaWidgets.appex/", "/PlugIns/AmikaComplication.appex/"])
def test_a_missing_extension_fails(tmp_path, which):
    files = {k: v for k, v in good().items() if which not in k}
    assert any("no app extension" in p for p in problems(tmp_path, files))


def test_an_extension_without_an_extension_point_fails(tmp_path):
    files = good()
    bundle(files, f"{APP}/PlugIns/AmikaWidgets.appex", "AmikaWidgets", f"{PHONE_ID}.widgets")
    assert any("NSExtensionPointIdentifier" in p for p in problems(tmp_path, files))


def test_a_missing_executable_and_an_unfilled_build_variable_fail(tmp_path):
    files = good()
    del files[f"{WATCH}/Amika"]
    files[f"{APP}/Info.plist"] = plistlib.dumps({"CFBundleExecutable": "Amika",
                                                 "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)"})
    found = problems(tmp_path, files)
    assert any("executable 'Amika'" in p and "Watch" in p for p in found)
    assert any("$(PRODUCT_BUNDLE_IDENTIFIER)" in p for p in found)


def test_bundle_ids_must_nest_and_the_watch_must_name_its_iphone_app(tmp_path):
    # The reviewer's probe: both apps with the same ID passed before.
    files = good()
    bundle(files, WATCH, "Amika", PHONE_ID, WKApplication=True, WKCompanionAppBundleIdentifier=PHONE_ID)
    assert any("does not start with its parent's 'com.example.amikawatch'" in p for p in problems(tmp_path, files))
    files = good()
    bundle(files, WATCH, "Amika", f"{PHONE_ID}.watchkitapp", WKApplication=True)
    assert any("WKCompanionAppBundleIdentifier is None" in p for p in problems(tmp_path, files))
    files = good()
    bundle(files, f"{WATCH}/PlugIns/AmikaComplication.appex", "AmikaComplication", f"{PHONE_ID}.complication",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    assert any("does not start with its parent's 'com.example.amikawatch.watchkitapp'" in p
               for p in problems(tmp_path, files))


def test_a_build_with_the_placeholder_prefix_is_refused(tmp_path):
    # IPA run 47597983703 was dispatched with no prefix and built com.yourname.amikawatch: green, the newest, and a
    # different app to the iPhone than the one installed. install-amika.sh takes the newest green run.
    files = {}
    wrong = "com.yourname.amikawatch"
    bundle(files, APP, "Amika", wrong)
    bundle(files, f"{APP}/PlugIns/AmikaWidgets.appex", "AmikaWidgets", f"{wrong}.widgets",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    bundle(files, WATCH, "Amika", f"{wrong}.watchkitapp", WKApplication=True, WKCompanionAppBundleIdentifier=wrong)
    bundle(files, f"{WATCH}/PlugIns/AmikaComplication.appex", "AmikaComplication", f"{wrong}.watchkitapp.faces",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    files[f"{APP}/THIRD_PARTY_NOTICES.md"] = b"# Third-party notices"
    files[f"{APP}/PRIVACY.md"] = b"# Privacy"
    files[f"{WATCH}/LICENSE-silero-vad.txt"] = b"MIT License"
    found = problems(tmp_path, files)
    assert len(found) == 1 and "placeholder prefix" in found[0] and "com.yourname" in found[0]
    assert problems(tmp_path, good()) == []  # any other prefix passes


def test_the_workflow_never_builds_with_the_placeholder_when_no_prefix_is_given():
    line = next(l for l in WORKFLOW.splitlines() if l.strip().startswith("PREFIX:"))
    last = line.rsplit("||", 1)[1]
    assert "com.amika26698" in last and "''" not in last  # D-402's prefix for the free builds, never empty


def test_the_summary_claims_file_names_only_not_nothing_private(tmp_path, capsys):
    assert check_ipa.main([ipa(tmp_path, good())]) == 0
    out = capsys.readouterr().out
    assert "no private file names" in out and "nothing private" not in out
    assert "names only" in check_ipa.__doc__ and "Assets.car" in check_ipa.__doc__


@pytest.mark.parametrize("private", [f"{APP}/PrivateAssets.xcassets/amika_idle.png", f"{APP}/.env",
                                     f"{APP}/embedded.mobileprovision"])
def test_nothing_private_may_ship(tmp_path, private):
    files = good()
    files[private] = b"secret"
    assert any("private file" in p for p in problems(tmp_path, files))


def test_not_a_zip_fails_and_main_exits_1(tmp_path, capsys):
    bad = tmp_path / "x.ipa"
    bad.write_bytes(b"nope")
    assert check_ipa.main([str(bad)]) == 1
    assert "not a readable .ipa" in capsys.readouterr().err
    assert check_ipa.main([]) == 2


# ---------------------------------------------------------------- the workflow that makes it

WORKFLOW = (ROOT / ".github/workflows/ipa.yml").read_text()


def test_ipa_workflow_runs_only_by_hand_and_on_main():
    # macOS runners are the bottleneck: never on a claude/** push (the lead's CI rule).
    on = WORKFLOW[WORKFLOW.index("\non:"):WORKFLOW.index("\nconcurrency:")]
    assert "workflow_dispatch:" in on and "bundle_prefix:" in on
    assert "branches: [main]" in on and "claude" not in on and "pull_request" not in on
    assert "runs-on: macos" in WORKFLOW


def test_ipa_workflow_archives_unsigned_checks_and_uploads_for_7_days():
    assert "xcodegen" in WORKFLOW
    assert "xcodebuild archive" in WORKFLOW and "-scheme AmikaPhone" in WORKFLOW
    assert "-destination 'generic/platform=iOS'" in WORKFLOW and "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
    assert "Payload" in WORKFLOW and "Amika-unsigned.ipa" in WORKFLOW and "unzip -l Amika-unsigned.ipa" in WORKFLOW
    assert WORKFLOW.index("check_ipa.py Amika-unsigned.ipa") < WORKFLOW.index("actions/upload-artifact")
    assert "retention-days: 30" in WORKFLOW and "if-no-files-found: error" in WORKFLOW
    # the prefix comes from the input, then the repository variable; it reaches the script as an env var only
    assert "inputs.bundle_prefix || vars.AMIKA_BUNDLE_PREFIX" in WORKFLOW
    assert "${{ inputs.bundle_prefix }}" not in WORKFLOW.split("env:", 1)[1]
    assert "secrets." not in WORKFLOW  # no key, no team, no signing identity in a public artifact


def test_ci_yml_is_left_alone_and_the_bridge_job_runs_these_tests():
    ci = (ROOT / ".github/workflows/ci.yml").read_text()
    assert "ipa.yml" not in ci and "check_ipa" not in ci and "Amika-unsigned" not in ci
    assert "python -m pytest .github/scripts" in ci


def test_ipa_workflow_is_valid_yaml_with_the_expected_jobs():
    # A YAML error makes GitHub fail the run with no jobs at all (it happened: a ": " in a plain `run:` scalar).
    yaml = pytest.importorskip("yaml")
    data = yaml.safe_load(WORKFLOW)
    assert set(data["jobs"]) == {"ipa", "publish"}  # publish: the public download, off by default (test_ipa_publish.py)
    on = data[True] if True in data else data["on"]  # YAML 1.1 reads the key `on` as True
    assert "workflow_dispatch" in on and "push" in on
    for step in data["jobs"]["ipa"]["steps"]:
        assert isinstance(step.get("run", ""), str)


# ---------------------------------------------------------------- size and model files (phone-ship)

MANIFEST = {"models": [
    {"id": "kokoro_ane", "delivery": "bundled", "files": [{"local": "kokoro-82m-coreml/ANE/a.bin", "size": 4,
                                                           "sha256": hashlib.sha256(b"abcd").hexdigest()}]},
    {"id": "mind", "delivery": "downloaded", "pending": True, "files": [{"local": "mind/model.gguf", "size": 0}]},
]}


def test_an_ipa_over_the_limit_fails_and_the_sizes_are_printed(tmp_path, capsys):
    path = ipa(tmp_path, good())
    assert check_ipa.main([path, "--limit-mb", "0.000001"]) == 1
    assert "over the" in capsys.readouterr().err
    assert check_ipa.main([path]) == 0
    out = capsys.readouterr().out
    assert ".ipa size" in out and "limit 200.0 MB" in out
    assert "without the Watch app:" in out and "compressed" in out and "installed" in out
    assert check_ipa.LIMIT_BYTES == 200_000_000


def test_every_bundled_model_file_must_be_inside_at_its_pinned_size(tmp_path):
    files = good()
    assert any("bundled model file missing" in p for p in check_ipa.check_ipa(ipa(tmp_path, files), MANIFEST)[0])
    files[f"{APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/a.bin"] = b"abc"
    assert any("pinned 4" in p for p in check_ipa.check_ipa(ipa(tmp_path, files, "b.ipa"), MANIFEST)[0])
    files[f"{APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/a.bin"] = b"abce"
    assert any("not the pinned bytes" in p for p in check_ipa.check_ipa(ipa(tmp_path, files, "d.ipa"), MANIFEST)[0])
    files[f"{APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/a.bin"] = b"abcd"
    assert check_ipa.check_ipa(ipa(tmp_path, files, "c.ipa"), MANIFEST)[0] == []  # the pending mind is not looked for


def test_each_part_of_the_iphone_app_is_sized(tmp_path):
    files = good()
    files[f"{APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/a.bin"] = b"v" * 3000
    files[f"{APP}/PhoneModels/voice/crisis/screen.bin"] = b"s" * 2000
    files[f"{APP}/Frameworks/llama.framework/llama"] = b"l" * 1000
    summary = "\n".join(check_ipa.check_ipa(ipa(tmp_path, files))[1])
    for label in ("bundled models but the crisis screen", "crisis screen", "llama.framework", "the rest of the iPhone app"):
        assert label in summary
    assert "bundled models but the crisis screen (the VAD, the meaning factors): " in summary
    assert "0.0 MB compressed, 0.0 MB installed" in summary
    # nothing counted twice: the screen is not in the voice line, and none is missing
    bare = "\n".join(check_ipa.check_ipa(ipa(tmp_path, good(), "bare.ipa"))[1])
    assert bare.count("not in this .ipa") == 3


def test_ipa_workflow_bundles_the_voice_and_reports_the_size_and_the_table():
    fetch = WORKFLOW.index("phone_models.py fetch PhoneModels/voice")
    assert WORKFLOW.index("phone_models.py check") < fetch < WORKFLOW.index("xcodebuild archive")
    assert "check_ipa.py Amika-unsigned.ipa --models PhoneModels/phone_models.json" in WORKFLOW
    assert "phone_models.py table Amika-unsigned.ipa" in WORKFLOW and "GITHUB_STEP_SUMMARY" in WORKFLOW


def test_project_bundles_the_phone_models_folder():
    project = (ROOT / "project.yml").read_text()
    phone = project[project.index("  AmikaPhone:\n    type: application"):project.index("  AmikaWatch:\n    type: application")]
    assert "path: PhoneModels" in phone and "type: folder" in phone
    assert (ROOT / "PhoneModels/.gitignore").read_text().strip().endswith("voice/")


SCREEN_KEY = ("crisis-screen-${{ hashFiles('amika-watch-bridge/bridge/crisis_model.py', "
              "'amika-watch-bridge/bridge/crisis_screen_adapter.npz', 'amika-watch-bridge/tools/export_crisis_screen.py', "
              "'AmikaCore/Sources/AmikaCore/CrisisScreenModel.swift') }}")


def test_ipa_workflow_builds_the_crisis_screen_and_fetches_llama_before_the_archive():
    archive = WORKFLOW.index("xcodebuild archive")
    screen = WORKFLOW.index("build_crisis_screen.sh PhoneModels/voice")
    assert SCREEN_KEY in WORKFLOW and WORKFLOW.index(SCREEN_KEY) < screen
    # built first, then fetch checks every bundled file (the screen included) before the archive
    assert screen < WORKFLOW.index("phone_models.py fetch PhoneModels/voice") < archive
    assert WORKFLOW.index("fetch_llama_xcframework.sh") < archive
    assert "!PhoneModels/voice/crisis" in WORKFLOW  # the voice cache never holds the screen


def test_ci_apple_job_bundles_the_crisis_screen_before_it_builds():
    ci = (ROOT / ".github/workflows/ci.yml").read_text()
    apple = ci[ci.index("\n  apple:"):ci.index("\n  apple-watch:")]
    assert SCREEN_KEY in apple
    assert apple.index("build_crisis_screen.sh PhoneModels/voice") < apple.index("run: xcodegen")


@pytest.mark.parametrize("which,path", [("iPhone app", APP), ("Watch app", WATCH)])
def test_an_app_without_its_icon_fails(tmp_path, which, path):
    files = good()
    info = plistlib.loads(files[f"{path}/Info.plist"])
    for key in check_ipa.ICON_KEYS:
        info.pop(key, None)
    files[f"{path}/Info.plist"] = plistlib.dumps(info)
    found = problems(tmp_path, files)
    assert len(found) == 1 and found[0].startswith(f"{which}: no app icon"), found


@pytest.mark.parametrize("key,value", [("CFBundleIconName", "AppIcon"), ("CFBundleIconFiles", ["AppIcon60x60"]),
                                       ("CFBundleIcons", {"CFBundlePrimaryIcon": {"CFBundleIconName": "AppIcon"}})])
def test_any_of_the_three_icon_keys_counts(tmp_path, key, value):
    files = good()
    info = plistlib.loads(files[f"{WATCH}/Info.plist"])
    info.pop("CFBundleIconName")
    info[key] = value
    files[f"{WATCH}/Info.plist"] = plistlib.dumps(info)
    assert problems(tmp_path, files) == []


def test_project_gives_both_apps_their_icon_set():
    import yaml
    project = yaml.safe_load((ROOT / "project.yml").read_text(encoding="utf-8"))
    for target in ("AmikaPhone", "AmikaWatch"):
        assert project["targets"][target]["settings"]["base"]["ASSETCATALOG_COMPILER_APPICON_NAME"] == "AppIcon"
        assert target in project["targets"][target]["sources"]  # the folder, so its Assets.xcassets is a resource
        assert (ROOT / target / "Assets.xcassets/AppIcon.appiconset/Contents.json").is_file()


# The lead (gap check, next 1): the IPA's size report and docs/QUICKSTART.md give the same numbers as the iPhone's
# own checks before her mind is offered (easy-setup 2e684808: MindSpace, MindMemory in SetupStatus.swift).
ROOT = Path(__file__).resolve().parents[2]


def numbers_tree(tmp_path, memory: bool) -> Path:
    """A made-up tree with the two files setup_bars reads, the Swift lines as SetupStatus.swift writes them."""
    swift = "public enum MindSpace {\n    public static let margin: Int64 = 1_000_000_000\n}\n"
    if memory:
        swift += "public enum MindMemory {\n    public static let needed: UInt64 = 3_012_100_096\n}\n"
    (tmp_path / "AmikaCore/Sources/AmikaCore").mkdir(parents=True)
    (tmp_path / "AmikaCore/Sources/AmikaCore/SetupStatus.swift").write_text(swift)
    (tmp_path / "PhoneModels").mkdir()
    (tmp_path / "PhoneModels/phone_models.json").write_text(check_ipa.json.dumps({"models": [
        {"id": "voice", "role": "voice", "files": [{"size": 5}]},
        {"id": "mind", "role": "mind", "files": [{"size": 2_489_757_856}]},
        # mind-up's opt-in second mind: downloaded only if the person picks it, so not in the bar
        {"id": "mind_new", "role": "mind", "files": [{"size": 6_975_879_296}]}]}))
    return tmp_path


def test_the_setup_numbers_are_read_from_the_apps_own_checks(tmp_path):
    bars = check_ipa.setup_bars(numbers_tree(tmp_path, memory=True))
    assert bars == {"mind": 2_489_757_856, "margin": 1_000_000_000, "memory": 3_012_100_096}
    # SetupBytes.text's own format: one decimal in GB.
    assert check_ipa.gb(bars["mind"]) == "2.5 GB"
    assert check_ipa.gb(bars["mind"] + bars["margin"]) == "3.5 GB"
    assert check_ipa.gb(bars["memory"]) == "3.0 GB"


def test_the_size_report_names_her_mind_and_what_the_iphone_asks_for(tmp_path):
    assert check_ipa.mind_lines(check_ipa.setup_bars(numbers_tree(tmp_path, memory=True))) == [
        "her mind (downloaded in the app, not in this .ipa): 2.5 GB; the iPhone asks for 3.5 GB free before the "
        "download, and warns under 3.0 GB of memory (SetupStatus.swift)"]


def test_a_build_without_the_memory_check_says_so(tmp_path):
    assert check_ipa.mind_lines(check_ipa.setup_bars(numbers_tree(tmp_path / "t", memory=False))) == [
        "her mind (downloaded in the app, not in this .ipa): 2.5 GB; the iPhone asks for 3.5 GB free before the "
        "download; no memory check in this build (SetupStatus.swift)"]


def test_this_repos_mind_and_space_numbers_are_the_ones_quickstart_gives():
    bars = check_ipa.setup_bars(ROOT)
    mind = [m for m in check_ipa.json.loads((ROOT / "PhoneModels/phone_models.json").read_text())["models"]
            if m["id"] == "mind"][0]
    assert bars["mind"] == sum(f["size"] for f in mind["files"])
    text = (ROOT / "docs/QUICKSTART.md").read_text()
    numbers = [check_ipa.gb(bars["mind"]), check_ipa.gb(bars["mind"] + bars["margin"])]
    # The memory line is easy-setup's measured bar; QUICKSTART gives it once the check is in the tree.
    numbers += [check_ipa.gb(bars["memory"])] if "memory" in bars else []
    for number in numbers:
        assert number in text, number


# The lead: the licences' notices go with the apps (MIT, Apache-2.0). The iPhone app shows THIRD_PARTY_NOTICES.md at
# Settings > About > Licenses; the Watch app, its own bundle, carries Silero VAD's licence. Missing either fails.
def test_an_iphone_app_without_the_notices_file_fails(tmp_path):
    files = good()
    del files[f"{APP}/THIRD_PARTY_NOTICES.md"]
    assert problems(tmp_path, files) == [
        "iPhone app: no THIRD_PARTY_NOTICES.md at Payload/Amika.app (Settings > About > Licenses shows it; the "
        "MIT and Apache-2.0 notices must go with the app)"]


# hig-audit finding 4 (App Review 5.1.1): the privacy policy is reachable in the app, from the first-run disclaimer.
def test_an_iphone_app_without_the_privacy_policy_fails(tmp_path):
    files = good()
    del files[f"{APP}/PRIVACY.md"]
    assert problems(tmp_path, files) == [
        "iPhone app: no PRIVACY.md at Payload/Amika.app (the first-run disclaimer shows it; App Review 5.1.1 wants "
        "the privacy policy reachable in the app)"]


def test_a_watch_app_without_silero_s_licence_fails(tmp_path):
    files = good()
    del files[f"{WATCH}/LICENSE-silero-vad.txt"]
    assert problems(tmp_path, files) == [
        "Watch app: no LICENSE-silero-vad.txt at Payload/Amika.app/Watch/Amika.app (it ships Silero VAD, MIT)"]


def signed_profiles():
    return [f"{APP}/embedded.mobileprovision", f"{APP}/PlugIns/AmikaWidgets.appex/embedded.mobileprovision",
            f"{WATCH}/embedded.mobileprovision", f"{WATCH}/PlugIns/AmikaComplication.appex/embedded.mobileprovision"]


def test_a_signed_build_may_carry_each_bundles_own_profile_and_nothing_else_private(tmp_path):
    files = good()
    for p in signed_profiles():
        files[p] = b"profile"
    path = ipa(tmp_path, files, "Amika.ipa")
    assert check_ipa.check_ipa(path, signed=True)[0] == []
    assert len([p for p in check_ipa.check_ipa(path)[0] if "private file" in p]) == 4   # unsigned: all refused
    for extra in (f"{APP}/Profiles/team.mobileprovision", f"{APP}/.env", f"{APP}/PrivateAssets.xcassets/a.png",
                  f"{APP}/PlugIns/AmikaWidgets.appex/Sub/embedded.mobileprovision"):
        more = dict(files); more[extra] = b"x"
        assert any(extra in p for p in check_ipa.check_ipa(ipa(tmp_path, more, "more.ipa"), signed=True)[0]), extra


def test_only_the_testflight_upload_checks_as_signed():
    flow = (ROOT / ".github/workflows/testflight.yml").read_text()
    lines = [l for l in flow.splitlines() if "check_ipa.py" in l and "python3" in l]
    assert len(lines) == 2 and sum("--signed" in l for l in lines) == 1
    upload = flow[flow.index("Archive, sign in the cloud"):]
    assert "check_ipa.py build/check.ipa --models PhoneModels/phone_models.json --signed" in upload
    assert "--signed" not in (ROOT / ".github/workflows/ipa.yml").read_text()


def test_each_app_lists_its_largest_files_and_its_mach_o_binaries(tmp_path):
    # ipa-room: the next size problem names its cause. A made-up .ipa: two big resources, a framework binary (64-bit
    # Mach-O), a fat binary in the Watch app, and a text file that merely starts like none of them.
    files = good()
    files[f"{APP}/PhoneModels/voice/crisis/screen.bin"] = bytes(range(256)) * 4000
    files[f"{APP}/Frameworks/VRMKit.framework/VRMKit"] = b"\xcf\xfa\xed\xfe" + bytes(range(256)) * 2000
    files[f"{APP}/notes.txt"] = b"plain text"
    files[f"{WATCH}/Frameworks/Fat.framework/Fat"] = b"\xca\xfe\xba\xbe" + bytes(range(256)) * 500
    summary = check_ipa.check_ipa(ipa(tmp_path, files))[1]
    text = "\n".join(summary)
    phone = summary.index(f"  largest files in {APP} (compressed / installed):")
    first = summary[phone + 1]
    assert first.endswith("PhoneModels/voice/crisis/screen.bin") and "1.0 MB" in first  # the biggest comes first
    assert f"  Mach-O binaries in {APP}: 3," in text  # the app, the widget and VRMKit; not notes.txt, not the Watch's
    macho = summary.index(next(line for line in summary if line.startswith(f"  Mach-O binaries in {APP}:")))
    assert summary[macho + 1].endswith("Frameworks/VRMKit.framework/VRMKit")  # largest binary first
    assert not any(line.endswith("notes.txt") for line in summary[macho:macho + 4])
    assert "Watch/Amika.app/Frameworks/Fat" not in "\n".join(summary[phone:macho + 4])  # the Watch app is listed apart
    assert f"  Mach-O binaries in {WATCH}: 3," in text and "Frameworks/Fat.framework/Fat" in text
    assert check_ipa.is_macho  # used by the listing; a one-byte file is never read as one
    tiny = ipa(tmp_path, {**good(), f"{APP}/x": b"\xcf"}, "tiny.ipa")
    with zipfile.ZipFile(tiny) as z:
        assert not check_ipa.is_macho(z, z.getinfo(f"{APP}/x"))


def test_a_downloaded_model_file_in_the_ipa_fails_with_models(tmp_path):
    # Her Kokoro voice is delivery: downloaded (ipa-room): a stale cache that put it back in the app is refused.
    manifest = {"models": [
        {"id": "silero_vad", "delivery": "bundled", "files": [{"local": "silero/a.bin", "size": 4,
                                                               "sha256": hashlib.sha256(b"abcd").hexdigest()}]},
        {"id": "kokoro_ane", "delivery": "downloaded", "files": [{"local": "kokoro-82m-coreml/ANE/v.bin", "size": 3,
                                                                  "sha256": "0" * 64}]},
    ]}
    files = good()
    files[f"{APP}/PhoneModels/voice/silero/a.bin"] = b"abcd"
    assert check_ipa.check_ipa(ipa(tmp_path, files), manifest)[0] == []
    files[f"{APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/v.bin"] = b"xyz"
    found = check_ipa.check_ipa(ipa(tmp_path, files, "stale.ipa"), manifest)[0]
    assert found == [f"downloaded model file in the .ipa: {APP}/PhoneModels/voice/kokoro-82m-coreml/ANE/v.bin "
                     "(kokoro_ane is delivery: downloaded)"]


def test_her_eyes_or_mind_as_gguf_anywhere_in_the_ipa_fail(tmp_path):
    # phone-look: her eyes (Gemma 3's projector, 851 MB) and her mind are downloaded; a GGUF in any folder is refused.
    manifest = {"models": [{"id": "eyes", "delivery": "downloaded", "files": [{"local": "mind/mmproj.gguf", "size": 3,
                                                                              "sha256": "0" * 64}]}]}
    files = good()
    assert check_ipa.check_ipa(ipa(tmp_path, files), manifest)[0] == []
    files[f"{APP}/PhoneModels/mind/mmproj.gguf"] = b"xyz"
    files[f"{APP}/Frameworks/x/Model.GGUF"] = b"xyz"
    found = check_ipa.check_ipa(ipa(tmp_path, files, "eyes.ipa"), manifest)[0]
    assert f"a GGUF model in the .ipa: {APP}/PhoneModels/mind/mmproj.gguf (her mind and her eyes are downloaded, never bundled)" in found
    assert any("Frameworks/x/Model.GGUF" in line for line in found)

