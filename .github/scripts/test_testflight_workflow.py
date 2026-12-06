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
    assert jobs["upload"]["needs"] == "gate" and jobs["upload"]["if"] == "needs.gate.outputs.ready == 'true'"
    assert jobs["rehearsal"]["needs"] == "gate" and jobs["rehearsal"]["if"] == "needs.gate.outputs.ready != 'true'"
    assert set(jobs) == {"gate", "rehearsal", "upload"}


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
    assert remove and remove[0]["if"] == "always()" and steps[-1] is remove[0]
    assert "RUNNER_TEMP/AuthKey.p8" in text and "upload-artifact" not in text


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
    # Both apps have their (placeholder) icon now. The export compliance key stays unset on purpose: the account
    # holder declares it in App Store Connect (the lead's decision 2), so it is a note, never a blocker.
    assert blockers == []
    assert any("ITSAppUsesNonExemptEncryption" in n for n in notes)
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
    assert [preflight.manifest_problem(root, t) for t in preflight.SHIPPED] == [None] * 4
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
