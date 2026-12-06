"""Way 3 (TestFlight) is an option for a paid account that does not exist: without its secrets the workflow must do
nothing. Its gate job's own script is run here with no secrets and with all of them."""
import os
import subprocess
from pathlib import Path

import yaml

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
    assert set(jobs) == {"gate", "upload"}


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
    assert names.index("TestFlight preflight (app icons, HealthKit purpose strings, export compliance)") == 1
    # Without `shell:`, GitHub runs `bash -e {0}` (no pipefail): set it, or the tee hides the preflight's exit 1.
    assert steps[1]["run"].startswith("set -o pipefail; python3 .github/scripts/testflight_preflight.py")


def test_the_preflight_names_todays_blockers_in_the_repo(capsys):
    import importlib.util
    spec = importlib.util.spec_from_file_location("preflight", ROOT / ".github/scripts/testflight_preflight.py")
    preflight = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preflight)
    blockers, notes = preflight.check(ROOT)
    # Read 2026-12-06: no asset catalogs at all. When the app gets its icons this list shrinks: update it.
    assert [b.split(" (")[0] for b in blockers] == ["the iPhone app", "the Watch app"]
    assert any("ITSAppUsesNonExemptEncryption" in n for n in notes)
    assert preflight.main(["x", str(ROOT)]) == 1


def test_the_preflight_passes_a_tree_that_has_what_it_needs(tmp_path):
    import importlib.util
    import plistlib
    spec = importlib.util.spec_from_file_location("preflight", ROOT / ".github/scripts/testflight_preflight.py")
    preflight = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preflight)
    (tmp_path / "Config/Entitlements").mkdir(parents=True)
    for target in ("AmikaPhone", "AmikaWatch"):
        (tmp_path / target / "Assets.xcassets/AppIcon.appiconset").mkdir(parents=True)
        (tmp_path / target / "Info.plist").write_bytes(plistlib.dumps({
            "NSHealthShareUsageDescription": "made up", "NSHealthUpdateUsageDescription": "made up",
            "ITSAppUsesNonExemptEncryption": False}))
        (tmp_path / f"Config/Entitlements/{target}.entitlements").write_text("<key>com.apple.developer.healthkit</key>")
    assert preflight.check(tmp_path) == ([], [])
    (tmp_path / "AmikaWatch/Info.plist").write_bytes(plistlib.dumps({}))
    assert preflight.check(tmp_path)[0] == ["the Watch app uses HealthKit but has no NSHealthShareUsageDescription",
                                           "the Watch app uses HealthKit but has no NSHealthUpdateUsageDescription"]
