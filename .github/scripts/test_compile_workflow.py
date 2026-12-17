"""compile.yml: the cheap macOS compile a worker branch can start before the lead's deciding run (F-build-75)."""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
COMPILE = yaml.safe_load((ROOT / ".github" / "workflows" / "compile.yml").read_text(encoding="utf-8"))
CI = yaml.safe_load((ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8"))
REQUEST = "docs/compile/REQUEST.md"


def triggers(flow: dict) -> dict:
    return flow.get("on", flow.get(True))  # PyYAML reads the key `on` as True


def test_only_the_request_file_starts_it_and_ci_yml_ignores_that_push():
    push = triggers(COMPILE)["push"]
    assert push["paths"] == [REQUEST] and push["branches"] == ["claude/**"]
    assert (ROOT / REQUEST).is_file()
    # A push that changes only the request file must not start a deciding run (R-011).
    assert "docs/**" in triggers(CI)["push"]["paths-ignore"]


def step_named(job: dict, part: str) -> dict:
    return next(step for step in job["steps"] if part in step.get("name", ""))


def test_it_compiles_both_apps_with_every_test_target_and_runs_no_test_unless_a_probe_asks():
    job = COMPILE["jobs"]["apple"]
    assert job["runs-on"] == "${{ matrix.leg.runner }}" and job["timeout-minutes"] <= 60
    builds = [step for step in job["steps"] if "build-for-testing" in step.get("run", "")]
    script = "\n".join(step["run"] for step in builds)
    for scheme, platform in (("AmikaPhone", "iOS Simulator"), ("AmikaWatch", "watchOS Simulator")):
        assert f"xcodebuild build-for-testing -scheme {scheme} -destination \"generic/platform={platform}\"" in script
    assert script.count("set -o pipefail") == 2  # a compile error fails the step through the tee
    # The Watch compiles even when the iPhone did not, so one run names both apps' errors.
    assert step_named(job, "AmikaWatch")["if"] == "success() || failure()"
    # Tests run in the probe step alone, and only the names compile_probe.py prints from the request's last line.
    everything = "\n".join(step.get("run", "") for step in job["steps"])
    assert "xcodebuild test " not in everything and everything.count("test-without-building") == 1
    probe = step_named(job, "Probe (")
    assert "test-without-building" in probe["run"]
    assert 'ONLY=$(python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md)' in probe["run"]
    assert 'if [ -z "$ONLY" ]; then echo "no probe asked"; exit 0; fi' in probe["run"]
    assert "-retry-tests-on-failure" not in probe["run"]  # evidence, run once
    assert "steps.phone.outcome == 'success'" in probe["if"] and step_named(job, "AmikaPhone")["id"] == "phone"
    assert probe["timeout-minutes"] <= 35 and "set -o pipefail" in probe["run"]
    # A long probe is stopped with SIGINT before the step's limit, so xcodebuild writes its result bundle and the
    # screenshots step has something to print (run 47531554516 was killed at the limit and left none).
    watchdog = re.search(r"\( sleep (\d+) && echo \"[^\"]*\" && pkill -INT -x xcodebuild \)", probe["run"])
    assert watchdog, "the probe step has no SIGINT stop before its limit"
    assert int(watchdog.group(1)) <= (probe["timeout-minutes"] - 3) * 60  # 3 minutes for xcodebuild to write the bundle
    assert probe["run"].index("( sleep") < probe["run"].index("xcodebuild test-without-building -scheme")
    # Not on the step's pipe (a background child holding it keeps the step open), and ended with the step.
    trap = re.search(r"\) > build/probe-stop\.log 2>&1 &\n\s*STOP=\$!\n\s*trap '([^']*)' EXIT", probe["run"])
    assert trap and "pkill -P $STOP" in trap.group(1)
    # The step's shell runs with -e: every command in the trap but the last must not end it when it fails.
    parts = [part.strip() for part in trap.group(1).split(";")]
    assert all(part.endswith("|| true") for part in parts), parts
    shots = step_named(job, "Probe screenshots")
    assert "steps.probe.outcome != 'skipped'" in shots["if"] and "SCREENSHOT-BEGIN" in shots["run"]
    # The app's crash reports after the probe (ways-in round 54), never failing the run.
    crashes = step_named(job, "Probe crash reports")
    assert crashes["if"] == "always()" and crashes["run"].rstrip().endswith("exit 0")
    assert 'crash_reports.py --since "${JOB_START:-0}" || true' in crashes["run"]  # this run's reports only
    assert "log show" in crashes["run"] and "CRASH-NONE*)" in crashes["run"]  # no report: the simulator's log
    start = step_named(job, "Job start")
    assert 'JOB_START=$(date +%s)' in start["run"] and job["steps"].index(start) < job["steps"].index(crashes)


def test_one_run_per_branch_at_a_time():
    assert COMPILE["concurrency"]["group"] == "compile-${{ github.ref }}"
    assert COMPILE["permissions"] == {"contents": "read"}


def test_the_watch_app_is_built_for_a_real_watch_too():
    # arm64_32 has a 32-bit Int: IPA run 47570501236 failed to archive on a product the 64-bit simulators accept.
    job = COMPILE["jobs"]["apple"]
    device = step_named(job, "for a real Watch")
    assert 'xcodebuild build -scheme AmikaWatch -destination "generic/platform=watchOS"' in device["run"]
    assert "CODE_SIGNING_ALLOWED=NO" in device["run"] and "set -o pipefail" in device["run"]
    assert device["if"] == "success() || failure()" and device["timeout-minutes"] <= 10
    names = [step.get("name", "") for step in job["steps"]]
    assert names.index(device["name"]) < names.index(step_named(job, "Probe (")["name"])


def test_amikacores_own_tests_run_on_macos_watched_in_compile_and_in_the_deciding_run():
    """Scheduled run 47668427792: `swift test` on macOS went silent 78 s in and ran into its step's limit, a day after
    the change that stalled it. Compile runs it on every dispatch, and both run it under the watchdog."""
    watch = ".github/scripts/swift_test_watch.sh"
    script = (ROOT / watch).read_text(encoding="utf-8")
    job = COMPILE["jobs"]["core-mac"]
    assert job["runs-on"].startswith("macos")
    step = step_named(job, "AmikaCore swift test")
    assert step["run"].strip() == watch and step["timeout-minutes"] < job["timeout-minutes"]
    ci_step = step_named(CI["jobs"]["apple"], "AmikaCore swift test")
    assert ci_step["run"].strip() == watch
    # The quiet limit must end the run well inside each step's own limit, or the sample is never printed.
    quiet = int(re.search(r'QUIET="\$\{SWIFT_TEST_QUIET_SECONDS:-(\d+)\}"', script).group(1))
    assert quiet * 2 < min(step["timeout-minutes"], ci_step["timeout-minutes"]) * 60
    for line in ("SWIFT-TEST-BUILD", "SWIFT-TEST-STALLED", "SWIFT-TEST-SAMPLE", "SWIFT-TEST-END"):
        assert line in script
    assert "sample " in script and "swift test --skip-build" in script


# ship-27: two Xcode legs, the newer one never deciding the run; an inventory of the images' Xcodes and SDKs.
def test_two_xcode_legs_and_only_todays_decides():
    import json
    import subprocess
    import sys

    inputs = triggers(COMPILE)["workflow_dispatch"]["inputs"]
    # next stays none while no image has Xcode 27: a leg cancelled unstarted fails the run (Compile run 50010422080).
    assert inputs["xcode"]["default"] == "26" and inputs["next"]["default"] == "none"
    assert inputs["inventory"]["type"] == "boolean" and inputs["inventory"]["default"] is False
    plan = COMPILE["jobs"]["plan"]
    assert plan["runs-on"].startswith("ubuntu")
    legs_step = step_named(plan, "Legs")
    # Inputs reach the shell through env only (never ${{ }} in a run line), and compile_legs.py validates them.
    assert "${{" not in legs_step["run"] and legs_step["env"] == {"XCODE": "${{ inputs.xcode }}",
                                                                   "NEXT": "${{ inputs.next }}"}
    job = COMPILE["jobs"]["apple"]
    assert job["needs"] == "plan" and job["strategy"]["fail-fast"] is False
    assert job["strategy"]["matrix"]["leg"] == "${{ fromJSON(needs.plan.outputs.legs) }}"
    assert job["continue-on-error"] == "${{ !matrix.leg.blocking }}"
    assert '.github/scripts/select_xcode.sh "${{ matrix.leg.xcode }}"' in step_named(job, "Toolchain")["run"]
    assert "matrix.leg.blocking" in step_named(job, "Probe (the")["if"]  # the probe runs once, on the deciding leg
    warnings = step_named(job, "Warnings")
    assert warnings["if"] == "success() || failure()" and warnings["run"].count("xcode_warnings.py") == 2
    core = COMPILE["jobs"]["core-mac"]
    toolchain = step_named(core, "Toolchain")
    assert "${{" not in toolchain["run"] and "select_xcode.sh \"$WANT_XCODE\"" in toolchain["run"]
    # On a push (no inputs) and a dispatch with the defaults, the deciding leg alone while no image has Xcode 27
    # (docs/BUILD.md); a dispatch that names 27, both legs.
    def legs(*args):
        out = subprocess.run([sys.executable, str(ROOT / ".github/scripts/compile_legs.py"), *args],
                             capture_output=True, text=True, check=True).stdout
        return json.loads(out.removeprefix("legs="))
    assert legs("", "") == [{"xcode": "26", "runner": "macos-15", "blocking": True}]
    assert legs(inputs["xcode"]["default"], inputs["next"]["default"]) == legs("", "")
    assert legs("26", "27") == [
        {"xcode": "26", "runner": "macos-15", "blocking": True},
        {"xcode": "27", "runner": "macos-26", "blocking": False}]


def test_the_inventory_runs_alone_on_both_images():
    inventory = COMPILE["jobs"]["inventory"]
    assert inventory["if"] == "${{ inputs.inventory && !inputs.store_check_run }}"
    assert inventory["strategy"]["matrix"]["runner"] == ["macos-15", "macos-26"]
    script = step_named(inventory, "Xcodes and SDKs")["run"]
    assert "xcodebuild -showsdks" in script and 'DEVELOPER_DIR="$x/Contents/Developer"' in script
    for name in ("plan", "core-mac"):
        assert COMPILE["jobs"][name]["if"] == "${{ !inputs.inventory && !inputs.store_check_run }}"


def test_store_check_runs_alone_on_linux_on_an_ipa_runs_artifact():
    job = COMPILE["jobs"]["store-check"]
    assert job["if"] == "${{ inputs.store_check_run }}" and job["runs-on"].startswith("ubuntu")
    assert job["permissions"] == {"contents": "read", "actions": "read"}
    which = step_named(job, "Which run")
    assert "${{" not in which["run"] and "grep -Eq '^[0-9]+$'" in which["run"]
    download = next(s for s in job["steps"] if s.get("uses", "").startswith("actions/download-artifact"))
    assert download["with"]["name"] == "Amika-unsigned-ipa" and download["with"]["run-id"] == "${{ inputs.store_check_run }}"
    assert job["steps"].index(which) < job["steps"].index(download)
    check = step_named(job, "Store pre-check")
    assert "set -o pipefail" in check["run"] and "tools/store_check.py build/ipa/Amika-unsigned.ipa" in check["run"]
