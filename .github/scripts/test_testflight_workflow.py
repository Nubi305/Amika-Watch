"""Way 3 (TestFlight) is an option for a paid account that does not exist: without its secrets the workflow must do
nothing. Its gate job's own script is run here with no secrets and with all of them."""
import os
import shutil
import subprocess
from pathlib import Path

import yaml

import app_icon_placeholder

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/testflight.yml"
SECRETS = ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_P8_BASE64", "AMIKA_TEAM_ID", "AMIKA_BUNDLE_PREFIX")


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def gate(tmp_path, **values):
    step = load()["jobs"]["gate"]["steps"][0]
    out, summary = tmp_path / "out", tmp_path / "summary"
    out.unlink(missing_ok=True)
    env = {k: v for k, v in os.environ.items() if k not in SECRETS}
    env.update(values, GITHUB_OUTPUT=str(out), GITHUB_STEP_SUMMARY=str(summary))
    result = subprocess.run(["bash", "-e", "-c", step["run"]], env=env, capture_output=True, text=True, timeout=30)
    assert result.returncode == 0, result.stderr
    return out.read_text(), result.stdout


def test_only_by_hand_never_on_a_push_or_schedule():
    assert set(load()["on"]) == {"workflow_dispatch"}


def test_without_its_secrets_it_does_nothing(tmp_path):
    output, said = gate(tmp_path)
    assert output.strip() == "ready=false"
    assert "nothing was built or uploaded" in said and "ASC_KEY_ID" in said


def test_one_missing_secret_is_enough_to_stop(tmp_path):
    values = {name: "x" for name in SECRETS}
    for name in SECRETS:
        output, said = gate(tmp_path, **{k: v for k, v in values.items() if k != name})
        assert output.strip() == "ready=false" and name in said


def test_with_every_secret_it_would_go_on(tmp_path):
    output, _ = gate(tmp_path, **{name: "x" for name in SECRETS})
    assert output.strip() == "ready=true"


def test_the_mac_job_waits_on_the_gate_and_the_gate_runs_on_linux():
    jobs = load()["jobs"]
    assert jobs["gate"]["runs-on"].startswith("ubuntu")
    assert jobs["upload"]["needs"] == ["gate", "release-check"]
    assert jobs["upload"]["if"] == ("needs.gate.outputs.ready == 'true' && inputs.mode == 'upload' "
                                    "&& needs.release-check.outputs.sha != ''")
    assert jobs["release-check"]["if"] == "inputs.mode == 'upload' || inputs.mode == 'check'"
    assert jobs["release-check"]["runs-on"].startswith("ubuntu")
    assert jobs["rehearsal"]["needs"] == "gate"
    assert jobs["rehearsal"]["if"] == "needs.gate.outputs.ready != 'true' && inputs.mode != 'crashes' && inputs.mode != 'check'"
    assert jobs["testers"]["needs"] == "gate"
    assert jobs["testers"]["if"] == "needs.gate.outputs.ready == 'true' && inputs.mode == 'testers'"
    assert jobs["crashes"]["needs"] == "gate" and jobs["crashes"]["runs-on"].startswith("ubuntu")
    assert jobs["crashes"]["if"] == "needs.gate.outputs.ready == 'true' && inputs.mode == 'crashes'"
    assert set(jobs) == {"gate", "rehearsal", "release-check", "upload", "testers", "crashes"}


def test_the_crash_reader_removes_the_key_and_uploads_nothing():
    job = load()["jobs"]["crashes"]
    text = yaml.safe_dump(job)
    assert "upload-artifact" not in text and "crash_watch.py" in text and "--issues dry-run" in text
    assert job["permissions"] == {"contents": "read", "actions": "read", "issues": "read"}
    last = job["steps"][-1]
    assert last["if"] == "always()" and last["run"].strip() == 'rm -f "$RUNNER_TEMP/AuthKey.p8"'
    assert "crashes" in load()["on"]["workflow_dispatch"]["inputs"]["mode"]["options"]


def test_the_rehearsal_needs_no_secret_and_signs_nothing():
    job = load()["jobs"]["rehearsal"]
    text = yaml.safe_dump(job)
    assert "secrets." not in text and "AuthKey" not in text and "allowProvisioningUpdates" not in text
    assert "exportArchive" not in text and "upload-artifact" not in text
    archive = next(s["run"] for s in job["steps"] if s.get("name") == "Archive as for the App Store, signing off")
    assert "CODE_SIGNING_ALLOWED=NO" in archive and "CODE_SIGNING_REQUIRED=NO" in archive


def test_the_rehearsal_archives_as_the_upload_does_and_runs_every_check():
    jobs = load()["jobs"]
    def archive(job):
        run = next(s["run"] for s in jobs[job]["steps"] if "xcodebuild archive" in s.get("run", ""))
        return run[run.index("xcodebuild archive"):]
    for flag in ("-scheme AmikaPhone", "-configuration Release", "-destination 'generic/platform=iOS'",
                 'AMIKA_BUNDLE_PREFIX="$PREFIX"', 'CURRENT_PROJECT_VERSION="${GITHUB_RUN_NUMBER}"'):
        assert flag in archive("rehearsal") and flag in archive("upload"), flag
    steps = jobs["rehearsal"]["steps"]
    assert steps[1]["run"].startswith("set -o pipefail; python3 .github/scripts/testflight_preflight.py")
    checks = next(s["run"] for s in steps if s.get("name", "").startswith("The upload rules, offline"))
    assert "check_ipa.py build/check.ipa" in checks and "appstore_check.py build/check.ipa" in checks
    assert "exit $status" in checks
    upload = WORKFLOW.read_text(encoding="utf-8")
    assert upload.index("appstore_check.py build/check.ipa | tee") < upload.index("xcodebuild -exportArchive")


def test_ipa_yml_reports_the_upload_rules_on_every_build_without_failing_it():
    data = yaml.safe_load((ROOT / ".github/workflows/ipa.yml").read_text(encoding="utf-8"))
    steps = data["jobs"]["ipa"]["steps"]
    step = next(s for s in steps if s.get("name") == "App Store upload rules (report only)")
    assert step["continue-on-error"] is True and "appstore_check.py Amika-unsigned.ipa" in step["run"]
    names = [s.get("name", s.get("uses", "")) for s in steps]
    assert names.index("App Store upload rules (report only)") < names.index("actions/upload-artifact@v4")


def test_the_key_never_reaches_the_log_or_the_repo():
    text = WORKFLOW.read_text(encoding="utf-8")
    steps = load()["jobs"]["upload"]["steps"]
    assert "echo \"$ASC_KEY_P8_BASE64" not in text and "set -x" not in text
    remove = [s for s in steps if s.get("name") == "Remove the API key"]
    assert remove and remove[0]["if"] == "always()"
    assert "RUNNER_TEMP/AuthKey.p8" in text
    # crash-hunt: one artifact, the archive's dSYMs, and only after the key is removed; nothing else is kept.
    after = steps[steps.index(remove[0]) + 1:]
    assert all("upload-artifact" in s.get("uses", "") and s["with"]["path"] == "build/Amika.xcarchive/dSYMs"
               for s in after)
    assert text.count("upload-artifact") == len(after) == 1
    assert "AuthKey" not in after[0]["with"]["path"] and "RUNNER_TEMP" not in after[0]["with"]["path"]


def test_testflight_bundles_the_same_model_files_and_checks_them_before_upload():
    text = WORKFLOW.read_text(encoding="utf-8")
    archive = text.index("xcodebuild archive")
    for step in ("build_crisis_screen.sh PhoneModels/voice", "phone_models.py fetch PhoneModels/voice",
                 "fetch_llama_xcframework.sh"):
        assert text.index(step) < archive, step
    check = text.index("check_ipa.py build/check.ipa --models PhoneModels/phone_models.json")
    assert archive < check < text.index("xcodebuild -exportArchive")


# --- the preflight (easy-install item 5) ----------------------------------------------------------------------------

def test_the_upload_job_runs_the_preflight_before_the_toolchain():
    steps = load()["jobs"]["upload"]["steps"]
    names = [s.get("name", s.get("uses", "")) for s in steps]
    assert names.index("TestFlight preflight (app icons, privacy manifests, purpose strings, export compliance)") == 1
    # Without `shell:`, GitHub runs `bash -e {0}` (no pipefail): set it, or the tee hides the preflight's exit 1.
    assert steps[1]["run"].startswith("set -o pipefail; python3 .github/scripts/testflight_preflight.py")


def test_the_preflight_names_todays_blockers_in_the_repo(capsys):
    import importlib.util
    spec = importlib.util.spec_from_file_location("preflight", ROOT / ".github/scripts/testflight_preflight.py")
    preflight = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preflight)
    blockers, notes = preflight.check(ROOT)
    # Both apps have their (placeholder) icon now. The account holder gave the export compliance answer to the lead
    # on 2026-12-19 (D-64800: Apple's own encryption only), so the iPhone app declares it and no note is left.
    assert blockers == []
    assert not any("ITSAppUsesNonExemptEncryption" in n for n in notes)
    assert preflight.main(["x", str(ROOT)]) == 0


def test_the_preflight_passes_a_tree_that_has_what_it_needs(tmp_path):
    import importlib.util
    import plistlib
    spec = importlib.util.spec_from_file_location("preflight", ROOT / ".github/scripts/testflight_preflight.py")
    preflight = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preflight)
    (tmp_path / "Config/Entitlements").mkdir(parents=True)
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    shutil.copytree(ROOT / "Config/Privacy", tmp_path / "Config/Privacy")
    assert app_icon_placeholder.main(["--root", str(tmp_path)]) == 0
    for target in ("AmikaPhone", "AmikaWatch"):
        (tmp_path / target / "Info.plist").write_bytes(plistlib.dumps({
            "NSHealthShareUsageDescription": "made up", "NSHealthUpdateUsageDescription": "made up",
            "ITSAppUsesNonExemptEncryption": False}))
        (tmp_path / f"Config/Entitlements/{target}.entitlements").write_text("<key>com.apple.developer.healthkit</key>")
    assert preflight.check(tmp_path) == ([], [])
    phone = plistlib.loads((tmp_path / "AmikaPhone/Info.plist").read_bytes())
    phone["UTExportedTypeDeclarations"] = [{"UTTypeIdentifier": "net.madeup.memory", "UTTypeConformsTo": ["public.data"],
                                            "UTTypeTagSpecification": {"public.filename-extension": ["madeup"]}}]
    (tmp_path / "AmikaPhone/Info.plist").write_bytes(plistlib.dumps(phone))
    blockers, notes = preflight.check(tmp_path)
    assert blockers == [] and len(notes) == 1
    assert notes[0].startswith("doctypes: AmikaPhone/Info.plist exports net.madeup.memory, not under the app's "
                               "bundle ID ($(AMIKA_BUNDLE_PREFIX).amikawatch)")
    (tmp_path / "AmikaWatch/Info.plist").write_bytes(plistlib.dumps({}))
    assert preflight.check(tmp_path)[0] == ["the Watch app uses HealthKit but has no NSHealthShareUsageDescription",
                                           "the Watch app uses HealthKit but has no NSHealthUpdateUsageDescription"]


def load_preflight():
    import importlib.util
    spec = importlib.util.spec_from_file_location("preflight", ROOT / ".github/scripts/testflight_preflight.py")
    preflight = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preflight)
    return preflight


def icon_tree(tmp_path):
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    assert app_icon_placeholder.main(["--root", str(tmp_path)]) == 0
    return tmp_path / "AmikaWatch/Assets.xcassets/AppIcon.appiconset"


def manifest_tree(tmp_path):
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    shutil.copytree(ROOT / "Config/Privacy", tmp_path / "Config/Privacy")
    return tmp_path


def test_the_preflight_finds_each_way_a_privacy_manifest_can_be_missing(tmp_path):
    preflight = load_preflight()
    root = manifest_tree(tmp_path)
    assert [preflight.manifest_problem(root, t) for t in preflight.SHIPPED] == [None] * 5
    widgets = root / "Config/Privacy/AmikaWidgets/PrivacyInfo.xcprivacy"
    widgets.write_bytes(b"not a plist")
    assert "is not a property list" in preflight.manifest_problem(root, "AmikaWidgets")
    import plistlib
    widgets.write_bytes(plistlib.dumps({"NSPrivacyTracking": False, "NSPrivacyAccessedAPITypes": []}))
    assert "declares no required-reason API" in preflight.manifest_problem(root, "AmikaWidgets")
    widgets.unlink()
    assert preflight.manifest_problem(root, "AmikaWidgets") == "has no Config/Privacy/AmikaWidgets/PrivacyInfo.xcprivacy"
    text = (root / "project.yml").read_text(encoding="utf-8")
    (root / "project.yml").write_text(text.replace("- path: Config/Privacy/AmikaWatch/PrivacyInfo.xcprivacy",
                                                   "- path: Config/Privacy/AmikaWatch/Other.xcprivacy"))
    assert "is not given Config/Privacy/AmikaWatch/PrivacyInfo.xcprivacy in project.yml" in \
        preflight.manifest_problem(root, "AmikaWatch")


def test_the_preflight_finds_each_way_an_icon_can_be_missing(tmp_path):
    preflight = load_preflight()
    iconset = icon_tree(tmp_path)
    assert preflight.icon_problem(tmp_path, "AmikaPhone") is None
    assert preflight.icon_problem(tmp_path, "AmikaWatch") is None
    (iconset / "AppIcon-1024.png").write_bytes(app_icon_placeholder.png(512))
    assert "512x512" in preflight.icon_problem(tmp_path, "AmikaWatch")
    rgba = bytearray(app_icon_placeholder.png())
    rgba[25] = 6  # colour type RGBA in the header
    (iconset / "AppIcon-1024.png").write_bytes(bytes(rgba))
    assert "alpha" in preflight.icon_problem(tmp_path, "AmikaWatch")
    import test_app_icon_placeholder
    (iconset / "AppIcon-1024.png").write_bytes(test_app_icon_placeholder.with_trns(app_icon_placeholder.png()))
    assert "transparency" in preflight.icon_problem(tmp_path, "AmikaWatch")
    (iconset / "AppIcon-1024.png").write_bytes(app_icon_placeholder.png(colour=(1, 2, 3)))
    assert preflight.icon_problem(tmp_path, "AmikaWatch") is None  # any opaque 1024 PNG, not only the placeholder
    (iconset / "AppIcon-1024.png").unlink()
    assert "missing or not a PNG" in preflight.icon_problem(tmp_path, "AmikaWatch")
    (iconset / "Contents.json").write_text('{"images": []}')
    assert "no 1024x1024 image" in preflight.icon_problem(tmp_path, "AmikaWatch")
    shutil.rmtree(iconset.parent)
    assert "no Assets.xcassets" in preflight.icon_problem(tmp_path, "AmikaWatch")


def test_the_preflight_wants_project_yml_to_name_the_icon_for_each_app(tmp_path):
    preflight = load_preflight()
    icon_tree(tmp_path)
    text = (ROOT / "project.yml").read_text()
    assert preflight.project_icon_name(tmp_path, "AmikaPhone") == "AppIcon"
    assert preflight.project_icon_name(tmp_path, "AmikaWatch") == "AppIcon"
    # Only the target's own block counts: the Watch app's line does not stand in for the iPhone app's.
    first = text.index("ASSETCATALOG_COMPILER_APPICON_NAME")
    (tmp_path / "project.yml").write_text(text[:first] + text[first:].replace(
        "ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon\n", "", 1))
    assert preflight.project_icon_name(tmp_path, "AmikaPhone") is None
    assert "project.yml" in preflight.icon_problem(tmp_path, "AmikaPhone")
    assert preflight.icon_problem(tmp_path, "AmikaWatch") is None


def test_a_private_catalog_does_not_count_as_the_icon(tmp_path):
    preflight = load_preflight()
    icon_tree(tmp_path)
    shutil.rmtree(tmp_path / "AmikaPhone/Assets.xcassets")
    (tmp_path / "AmikaPhone/PrivateAssets.xcassets/AppIcon.appiconset").mkdir(parents=True)
    assert "no Assets.xcassets" in preflight.icon_problem(tmp_path, "AmikaPhone")


# --- the paid team's own checks before the archive (TESTFLIGHT_DAY.md step 8) -----------------------------------

def upload_step(name):
    return next(s for s in load()["jobs"]["upload"]["steps"] if s.get("name") == name)


def run_key_step(tmp_path, secret):
    env = {k: v for k, v in os.environ.items() if k not in SECRETS}
    env.update(ASC_KEY_P8_BASE64=secret, RUNNER_TEMP=str(tmp_path))
    step = upload_step("API key (written to the runner's temp folder, removed at the end)")
    return subprocess.run(["bash", "-e", "-c", step["run"]], env=env, capture_output=True, text=True, timeout=60)


def made_up_key(tmp_path) -> str:
    path = tmp_path / "made_up.p8"
    subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out",
                    str(path)], check=True, capture_output=True, timeout=60)
    return path.read_text()


def test_the_key_secret_takes_the_p8_text_or_its_base64(tmp_path):
    import base64
    pem = made_up_key(tmp_path)
    for secret in (pem, pem.strip(), base64.b64encode(pem.encode()).decode()):
        result = run_key_step(tmp_path, secret)
        assert result.returncode == 0, result.stderr + result.stdout
        assert (tmp_path / "AuthKey.p8").read_text().strip() == pem.strip()
        assert oct((tmp_path / "AuthKey.p8").stat().st_mode & 0o777) == "0o600"
        assert pem.strip().splitlines()[1] not in result.stdout + result.stderr


def test_a_key_secret_that_is_no_key_stops_with_words(tmp_path):
    result = run_key_step(tmp_path, "made-up words, not a key")
    assert result.returncode != 0 and "ASC_KEY_P8_BASE64" in result.stdout


def test_the_bundle_id_is_asked_about_before_any_mac_minute_goes_to_the_archive():
    steps = load()["jobs"]["upload"]["steps"]
    names = [s.get("name", s.get("uses", "")) for s in steps]
    key = names.index("API key (written to the runner's temp folder, removed at the end)")
    ask = names.index("Does this team hold the bundle ID and the app record?")
    assert names.index("TestFlight preflight (app icons, privacy manifests, purpose strings, export compliance)") \
        < key < ask < names.index("Toolchain (the newest Xcode 26, unless one is named)")
    run = steps[ask]["run"]
    assert 'asc_check.py "$PREFIX.amikawatch" "$ASC_KEY_ID" "$ASC_ISSUER_ID" "$RUNNER_TEMP/AuthKey.p8"' in run
    assert run.startswith("set -o pipefail")


def test_an_id_held_by_another_team_at_archive_time_says_to_pick_a_new_prefix():
    run = upload_step("Archive, sign in the cloud, upload to App Store Connect")["run"]
    assert "is not available" in run and "set AMIKA_BUNDLE_PREFIX to a new prefix" in run
    assert run.index("ARCHIVE SUCCEEDED") < run.index("xcodebuild -exportArchive")


def test_the_extensions_app_group_can_be_left_off_for_a_build_and_only_theirs():
    text = WORKFLOW.read_text()
    flow = yaml.safe_load(text)
    on = flow.get("on", flow.get(True))
    choice = on["workflow_dispatch"]["inputs"]["extension_app_group"]
    assert choice["default"] == "on" and choice["options"] == ["on", "off"]
    step = [s for j in flow["jobs"].values() for s in j.get("steps", []) if "Archive, sign in the cloud" in s.get("name", "")][0]["run"]
    block = step[step.index('inputs.extension_app_group'):step.index("xcodegen generate")]
    # Every extension's entitlements file, found by glob (widgets, watch face, share sheet and any added later);
    # the iPhone and Watch apps keep the group and are skipped by name.
    assert "Config/Entitlements/*.entitlements" in block
    skip = block[block.index("case "):block.index("esac")]
    assert "AmikaPhone.entitlements" in skip and "AmikaWatch.entitlements" in skip and "continue" in skip
    assert "AmikaShare" not in skip and "AmikaWidgets" not in skip and "AmikaComplication" not in skip


def test_every_extension_with_the_app_group_is_stripped_when_off_and_the_apps_are_not():
    """Runs the off block's loop (PlistBuddy stood in by a script) over the repo's entitlements files."""
    import shutil, subprocess, tempfile, plistlib
    flow = yaml.safe_load(WORKFLOW.read_text())
    step = [s for j in flow["jobs"].values() for s in j.get("steps", []) if "Archive, sign in the cloud" in s.get("name", "")][0]["run"]
    block = step[step.index("for f in Config/Entitlements"):step.index("done", step.index("for f in Config/Entitlements")) + 4]
    root = Path(__file__).resolve().parents[2]
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        shutil.copytree(root / "Config/Entitlements", tmp / "Config/Entitlements")
        fake = tmp / "PlistBuddy"
        fake.write_text("""#!/usr/bin/env python3
import plistlib, sys
cmd, path = sys.argv[2], sys.argv[3]
with open(path, "rb") as f: d = plistlib.load(f)
key = "com.apple.security.application-groups"
if cmd.startswith("Print"): sys.exit(0 if key in d else 1)
d.pop(key, None)
with open(path, "wb") as f: plistlib.dump(d, f)
""")
        fake.chmod(0o755)
        script = block.replace("/usr/libexec/PlistBuddy", str(fake)).replace('"$GITHUB_STEP_SUMMARY"', "/dev/null")
        subprocess.run(["bash", "-c", script], cwd=tmp, check=True, capture_output=True)
        has = {}
        for f in sorted((tmp / "Config/Entitlements").glob("*.entitlements")):
            with open(f, "rb") as fh:
                has[f.stem] = "com.apple.security.application-groups" in plistlib.load(fh)
    assert has["AmikaPhone"] and has["AmikaWatch"]
    assert not has["AmikaShare"] and not has["AmikaWidgets"] and not has["AmikaComplication"]
    assert block.index("PlistBuddy") < len(block) and step.index("PlistBuddy") < step.index("xcodegen generate")


def test_a_build_without_the_extensions_group_tells_the_app():
    """one-look: the app keeps the group when only the extensions lose it, so the build stamps the app's Info.plist."""
    import subprocess, plistlib
    flow = yaml.safe_load(WORKFLOW.read_text())
    step = [s for j in flow["jobs"].values() for s in j.get("steps", []) if "Archive, sign in the cloud" in s.get("name", "")][0]["run"]
    start = step.index("EXTENSION_GROUP=YES")
    block = step[start:step.index("for f in Config/Entitlements", start)] + "fi"
    for switch, want in (("on", "YES"), ("off", "NO")):
        script = block.replace("${{ inputs.extension_app_group }}", switch) + '\necho "$EXTENSION_GROUP"'
        out = subprocess.run(["bash", "-c", "\n".join(l for l in script.splitlines())], check=True, capture_output=True, text=True).stdout
        assert out.strip() == want
    archive = step[step.index("xcodebuild archive"):step.index("tee build/archive.log")]
    assert 'AMIKA_EXTENSION_GROUP="$EXTENSION_GROUP"' in archive
    root = Path(__file__).resolve().parents[2]
    with open(root / "AmikaPhone/Info.plist", "rb") as f:
        assert plistlib.load(f)["AmikaExtensionAppGroup"] == "$(AMIKA_EXTENSION_GROUP)"
    phone = yaml.safe_load((root / "project.yml").read_text())["targets"]["AmikaPhone"]
    assert phone["settings"]["base"]["AMIKA_EXTENSION_GROUP"] == "YES"
    assert '"AmikaExtensionAppGroup"' in (root / "Shared/ArtPackDisplay.swift").read_text()


def test_homekit_is_off_by_default_and_added_only_when_on():
    """smart-home: the `homekit` switch adds the entitlement and the app's flag only when on (docs/briefs/smart-home.md)."""
    import shutil, subprocess, tempfile, plistlib
    flow = yaml.safe_load(WORKFLOW.read_text())
    on = flow.get("on", flow.get(True))
    choice = on["workflow_dispatch"]["inputs"]["homekit"]
    assert choice["default"] == "off" and choice["options"] == ["off", "on"]
    step = [s for j in flow["jobs"].values() for s in j.get("steps", []) if "Archive, sign in the cloud" in s.get("name", "")][0]["run"]
    start = step.index("HOMEKIT=NO")
    block = step[start:step.index("xcodegen generate", start)]
    assert 'AMIKA_HOMEKIT="$HOMEKIT"' in step and step.index("HOMEKIT=NO") < step.index("xcodebuild archive")
    root = Path(__file__).resolve().parents[2]
    for switch, want in (("off", False), ("on", True)):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            shutil.copytree(root / "Config/Entitlements", tmp / "Config/Entitlements")
            fake = tmp / "PlistBuddy"
            fake.write_text("""#!/usr/bin/env python3
import plistlib, sys
cmd, path = sys.argv[2], sys.argv[3]
with open(path, "rb") as f: d = plistlib.load(f)
assert cmd == "Add :com.apple.developer.homekit bool true", cmd
d["com.apple.developer.homekit"] = True
with open(path, "wb") as f: plistlib.dump(d, f)
""")
            fake.chmod(0o755)
            script = (block.replace("/usr/libexec/PlistBuddy", str(fake)).replace('"$GITHUB_STEP_SUMMARY"', "/dev/null")
                      .replace("${{ inputs.homekit }}", switch) + '\necho "$HOMEKIT"')
            out = subprocess.run(["bash", "-c", script], cwd=tmp, check=True, capture_output=True, text=True).stdout
            assert out.strip().splitlines()[-1] == ("YES" if want else "NO")
            for f in sorted((tmp / "Config/Entitlements").glob("*.entitlements")):
                with open(f, "rb") as fh:
                    has = "com.apple.developer.homekit" in plistlib.load(fh)
                assert has == (want and f.stem == "AmikaPhone"), f.stem


def test_the_crash_reader_writes_the_key_as_the_testers_job_does():
    jobs = load()["jobs"]
    key = "API key (written to the runner's temp folder, removed at the end)"
    step = lambda job: next(s for s in jobs[job]["steps"] if s.get("name") == key)
    assert step("crashes")["run"] == step("testers")["run"]
